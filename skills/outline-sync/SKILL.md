---
name: outline-sync
description: Push a local folder of Markdown files to an Outline collection with the outline-sync command (no tokens used). Use when the user asks to upload, sync, or reflect local manuscripts to Outline, e.g. "Outlineにアップして", "原稿を同期して", "Outline에 올려 줘".
---

# outline-sync

The local Markdown folder is the source of truth. Outline is for reading, sharing and comments.

## Rules

- Do not write long documents to Outline with the MCP tools. Write or edit the local `.md` files, then run `outline-sync`.
- Use the Outline MCP tools only for small reads: comments, a spot check of one document, the collection tree.
- Always run a dry run first and show the user what will change.

## Folder layout

```
<folder>/
├── .collection.json        {"name": "<collection name>"}  (the id is added after the first sync)
├── 01-intro.md             first line "# Title"; the rest is the body
├── 01-intro/               children of 01-intro.md
│   └── 01-detail.md
└── 02-next.md
```

- File-name order is the order in Outline. Use `01-`, `02-` prefixes.
- Do not rename synced files: the script tracks documents by file path (`.outline-map.json`), so a renamed file becomes a new document. Add new files with a later number instead.
- The body must not start with another `# ` heading.

## Commands

```sh
outline-sync <folder> --dry-run   # preview, sends nothing
outline-sync <folder>             # create / update / reorder
outline-sync <folder> --force     # also overwrite documents edited in Outline
```

Output lines: `[create]`, `[update]`, `[skip]` (edited in Outline since the last sync), `[orphan]` (local file deleted; the Outline document is kept).

## Writing Markdown that renders well in Outline

- Bold that ends with a quote or bracket and is followed directly by text breaks: write `"**text**"は`, not `**"text"**は`.
- A line break inside a list item needs a trailing backslash (`\`) on the line before.
