#!/usr/bin/env python3
"""outline-mcp-headers: print the HTTP headers for Claude Code's MCP headersHelper.

Reads the Outline API key from $OUTLINE_API_KEY_FILE or ~/.config/outline/api-key
and prints {"Authorization": "Bearer <key>"} as JSON. Use it as the
"headersHelper" of the Outline MCP server so the key never appears in the
Claude Code config.

Works on Linux, macOS and Windows (Python 3.8+, standard library only).
"""
import json
import os
import sys
from pathlib import Path

key_file = Path(os.environ.get("OUTLINE_API_KEY_FILE",
                               Path.home() / ".config" / "outline" / "api-key"))
if not key_file.exists():
    sys.exit(f"API key file not found: {key_file}")
key = key_file.read_text(encoding="utf-8-sig").strip()
print(json.dumps({"Authorization": "Bearer " + key}))
