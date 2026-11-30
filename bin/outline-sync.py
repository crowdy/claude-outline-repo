#!/usr/bin/env python3
"""outline-sync: push a local folder of Markdown files to an Outline collection.

Local layout (the folder is the collection):
  <root>/.collection.json     {"id": "<collection id>", "name": "..."}
                              (no "id" -> the collection is created by "name")
  <root>/01-foo.md            a document; first line must be "# Title"
  <root>/01-foo/02-bar.md     a child of 01-foo.md
  <root>/.outline-map.json    managed by this script (file -> document id)

Sync is one-way: local -> Outline. Order in Outline follows the file names.
If a document was edited in Outline after the last sync, it is skipped
(pass --force to overwrite it). Local files that were deleted are only
reported; nothing is deleted in Outline.

Usage:
  outline-sync <root> [--dry-run] [--force]

Config (first match wins):
  Outline URL : $OUTLINE_URL, or the file ~/.config/outline/url
  API key     : the file $OUTLINE_API_KEY_FILE, or ~/.config/outline/api-key

Works on Linux, macOS and Windows (Python 3.8+, standard library only).
"""
import argparse
import hashlib
import json
import os
import sys
import urllib.error
import urllib.request
from pathlib import Path

CONF_DIR = Path.home() / ".config" / "outline"


def outline_url():
    url = os.environ.get("OUTLINE_URL")
    if not url and (CONF_DIR / "url").exists():
        url = (CONF_DIR / "url").read_text(encoding="utf-8-sig").strip()
    if not url:
        sys.exit("Outline URL is not set. Put it in ~/.config/outline/url "
                 "(e.g. https://docs.example.com) or set OUTLINE_URL.")
    return url.rstrip("/")


def api_key():
    key_file = Path(os.environ.get("OUTLINE_API_KEY_FILE", CONF_DIR / "api-key"))
    if not key_file.exists():
        sys.exit(f"API key file not found: {key_file}")
    return key_file.read_text(encoding="utf-8-sig").strip()


def make_api():
    base, key = outline_url(), api_key()

    def api(method, payload):
        req = urllib.request.Request(
            f"{base}/api/{method}",
            data=json.dumps(payload).encode("utf-8"),
            headers={
                "Authorization": "Bearer " + key,
                "Content-Type": "application/json",
                "Accept": "application/json",
            },
            method="POST",
        )
        try:
            with urllib.request.urlopen(req, timeout=30) as r:
                return json.load(r).get("data")
        except urllib.error.HTTPError as e:
            body = e.read().decode("utf-8", errors="replace")[:300]
            sys.exit(f"API {method} failed: HTTP {e.code} {body}")

    return api


def parse(md):
    lines = md.read_text(encoding="utf-8-sig").splitlines()
    if not lines or not lines[0].startswith("# "):
        sys.exit(f"{md}: the first line must be '# Title'")
    title = lines[0][2:].strip()
    body = "\n".join(lines[1:]).strip("\n") + "\n"
    if body.lstrip().startswith("# "):
        sys.exit(f"{md}: the body must not start with another H1")
    return title, body


def main():
    # Japanese/Korean titles must not crash a non-UTF-8 console (e.g. Windows cp932).
    for stream in (sys.stdout, sys.stderr):
        try:
            stream.reconfigure(encoding="utf-8", errors="replace")
        except (AttributeError, ValueError):
            pass

    ap = argparse.ArgumentParser(description="Push a local folder to an Outline collection.")
    ap.add_argument("root", help="local collection folder")
    ap.add_argument("--dry-run", action="store_true", help="show what would happen, call no API")
    ap.add_argument("--force", action="store_true", help="overwrite documents edited in Outline")
    a = ap.parse_args()

    root = Path(a.root).resolve()
    meta_file = root / ".collection.json"
    map_file = root / ".outline-map.json"
    if not meta_file.exists():
        sys.exit(f"{meta_file} not found. Create it with {{\"name\": \"<collection name>\"}}.")
    meta = json.loads(meta_file.read_text(encoding="utf-8-sig"))
    mp = json.loads(map_file.read_text(encoding="utf-8-sig")) if map_file.exists() else {}
    api = None if a.dry_run else make_api()

    def save_map():
        if not a.dry_run:
            map_file.write_text(json.dumps(mp, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    coll = meta.get("id")
    if not coll:
        print(f"[create collection] {meta['name']}")
        if a.dry_run:
            coll = "DRY-RUN"
        else:
            coll = api("collections.create", {"name": meta["name"]})["id"]
            meta["id"] = coll
            meta_file.write_text(json.dumps(meta, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    stats = {"created": 0, "updated": 0, "unchanged": 0, "skipped": 0, "moved": 0}
    seen = set()

    def sync(folder, parent_id):
        level = []  # (md, rel, doc_id) in file order
        for md in sorted(folder.glob("*.md")):
            # "/" separators so the map is the same on Windows and Linux
            rel = md.relative_to(root).as_posix()
            seen.add(rel)
            title, body = parse(md)
            digest = hashlib.sha256((title + "\0" + body).encode("utf-8")).hexdigest()
            ent = mp.get(rel)

            if ent is None:
                print(f"[create]    {rel}")
                stats["created"] += 1
                if a.dry_run:
                    doc_id = "DRY-RUN"
                else:
                    p = {"title": title, "text": body, "collectionId": coll, "publish": True}
                    if parent_id:
                        p["parentDocumentId"] = parent_id
                    d = api("documents.create", p)
                    doc_id = d["id"]
                    mp[rel] = {"id": doc_id, "hash": digest, "updatedAt": d["updatedAt"]}
                    save_map()
            else:
                doc_id = ent["id"]
                if ent.get("hash") == digest and not a.force:
                    stats["unchanged"] += 1
                else:
                    edited = False
                    if not a.dry_run and not a.force and ent.get("updatedAt"):
                        cur = api("documents.info", {"id": doc_id})
                        edited = cur["updatedAt"] != ent["updatedAt"]
                    if edited:
                        print(f"[skip]      {rel}  (edited in Outline since last sync; use --force)")
                        stats["skipped"] += 1
                    else:
                        print(f"[update]    {rel}")
                        stats["updated"] += 1
                        if not a.dry_run:
                            d = api("documents.update", {"id": doc_id, "title": title, "text": body})
                            ent.update(hash=digest, updatedAt=d["updatedAt"])
                            save_map()

            level.append((md, rel, doc_id))

        # Keep the Outline order the same as the file order. A move without an
        # index appends to the end, so when anything at this level is out of
        # place, append every document again in file order.
        if not a.dry_run:
            order = [rel for _, rel, _ in level]
            if any(mp[rel].get("parent") != parent_id or mp[rel].get("order") != order
                   for rel in order):
                for _, rel, doc_id in level:
                    p = {"id": doc_id, "collectionId": coll}
                    if parent_id:
                        p["parentDocumentId"] = parent_id
                    api("documents.move", p)
                    mp[rel].update(parent=parent_id, order=order,
                                   updatedAt=api("documents.info", {"id": doc_id})["updatedAt"])
                    save_map()
                    stats["moved"] += 1

        for md, _, doc_id in level:
            sub = md.with_suffix("")
            if sub.is_dir():
                sync(sub, doc_id)

    sync(root, None)

    for rel in sorted(set(mp) - seen):
        print(f"[orphan]    {rel}  (no local file; left as is in Outline)")

    print("done:", ", ".join(f"{k} {v}" for k, v in stats.items()),
          "(dry run, nothing sent)" if a.dry_run else "")


if __name__ == "__main__":
    main()
