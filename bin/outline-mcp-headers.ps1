<#
.SYNOPSIS
  outline-mcp-headers (PowerShell version): print the HTTP headers for Claude Code's MCP headersHelper.

.DESCRIPTION
  Reads the Outline API key from $env:OUTLINE_API_KEY_FILE or ~\.config\outline\api-key
  and prints {"Authorization":"Bearer <key>"} as JSON. No Python needed.
#>
$ErrorActionPreference = 'Stop'
$f = $env:OUTLINE_API_KEY_FILE
if (-not $f) { $f = Join-Path (Join-Path (Join-Path $HOME '.config') 'outline') 'api-key' }
if (-not (Test-Path -LiteralPath $f)) { [Console]::Error.WriteLine("API key file not found: $f"); exit 1 }
$key = ([IO.File]::ReadAllText($f, [Text.Encoding]::UTF8)).Trim()
Write-Output (@{ Authorization = "Bearer $key" } | ConvertTo-Json -Compress)
