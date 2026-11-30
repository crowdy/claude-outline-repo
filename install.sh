#!/bin/sh
# Install the Outline tools for Claude Code on Linux / macOS.
#   - copies bin/*.py to ~/.local/bin (without the .py extension)
#   - saves the Outline URL and API key under ~/.config/outline
#   - copies the outline-sync skill to ~/.claude/skills/outline-sync
#   - with --register-mcp, registers the Outline MCP server in Claude Code
#
# Usage: ./install.sh [--url https://docs.example.com] [--register-mcp] [--skip-skill]
set -eu

REPO=$(cd "$(dirname "$0")" && pwd)
BIN="$HOME/.local/bin"
CONF="$HOME/.config/outline"
SKILL_DST="$HOME/.claude/skills/outline-sync"
URL=""
REGISTER=0
SKIP_SKILL=0

while [ $# -gt 0 ]; do
  case "$1" in
    --url) URL="$2"; shift 2 ;;
    --register-mcp) REGISTER=1; shift ;;
    --skip-skill) SKIP_SKILL=1; shift ;;
    *) echo "unknown option: $1" >&2; exit 1 ;;
  esac
done

step() { printf '==> %s\n' "$*"; }

command -v python3 >/dev/null || { echo "python3 not found" >&2; exit 1; }

step "Copying tools to $BIN"
mkdir -p "$BIN"
for f in "$REPO"/bin/*.py; do
  name=$(basename "$f" .py)
  install -m 755 "$f" "$BIN/$name"
  echo "    $name"
done
case ":$PATH:" in
  *":$BIN:"*) ;;
  *) echo "    NOTE: $BIN is not in PATH. Add this to your shell profile:"
     echo "      export PATH=\"\$HOME/.local/bin:\$PATH\"" ;;
esac

mkdir -p "$CONF"
if [ -n "$URL" ]; then
  printf '%s' "${URL%/}" > "$CONF/url"
elif [ ! -f "$CONF/url" ]; then
  printf 'Outline URL (e.g. https://docs.example.com): '
  read -r URL
  printf '%s' "${URL%/}" > "$CONF/url"
fi
URL=$(cat "$CONF/url")
step "Outline URL: $URL"

if [ ! -f "$CONF/api-key" ]; then
  step "Saving the Outline API key (Settings > API & Apps; leave Scopes empty)"
  printf 'API key: '
  stty -echo 2>/dev/null || true
  read -r KEY
  stty echo 2>/dev/null || true
  echo
  (umask 077 && printf '%s' "$KEY" > "$CONF/api-key")
else
  step "API key file already exists: $CONF/api-key"
fi
chmod 600 "$CONF/api-key"

if [ "$SKIP_SKILL" -eq 0 ]; then
  step "Copying the outline-sync skill to $SKILL_DST"
  mkdir -p "$SKILL_DST"
  cp -R "$REPO/skills/outline-sync/." "$SKILL_DST/"
fi

JSON=$(printf '{"type":"http","url":"%s/mcp","headersHelper":"%s/outline-mcp-headers"}' "$URL" "$BIN")
if [ "$REGISTER" -eq 1 ]; then
  command -v claude >/dev/null || { echo "claude command not found" >&2; exit 1; }
  step "Registering the Outline MCP server in Claude Code (user scope)"
  claude mcp add-json --scope user outline "$JSON"
  claude mcp get outline
else
  step "To register the Outline MCP server in Claude Code, run:"
  echo "    claude mcp add-json --scope user outline '$JSON'"
fi

step "Done. Try:  outline-sync <folder> --dry-run"
