<#
.SYNOPSIS
  Install the Outline tools for Claude Code on Windows.

.DESCRIPTION
  - Copies bin\* to %USERPROFILE%\.local\bin and adds that folder to the user PATH
  - Saves the Outline URL and API key under %USERPROFILE%\.config\outline
  - Copies the outline-sync skill to %USERPROFILE%\.claude\skills\outline-sync
  - With -RegisterMcp, registers the Outline MCP server in Claude Code

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File .\install.ps1 -OutlineUrl https://docs.example.com -RegisterMcp
#>
param(
  [string]$OutlineUrl,
  [switch]$RegisterMcp,
  [switch]$SkipSkill
)

$ErrorActionPreference = 'Stop'
$Repo     = $PSScriptRoot
$Bin      = Join-Path $HOME '.local\bin'
$Conf     = Join-Path $HOME '.config\outline'
$SkillDst = Join-Path $HOME '.claude\skills\outline-sync'

function Step($msg) { Write-Host "==> $msg" -ForegroundColor Cyan }

# 1. Python 3 (the "py" launcher or a real python.exe, not the Store alias)
Step 'Checking Python 3'
$python = $null
foreach ($cand in @('py', 'python')) {
  if (Get-Command $cand -ErrorAction SilentlyContinue) {
    try {
      $args3 = @(); if ($cand -eq 'py') { $args3 = @('-3') }
      $ver = & $cand @args3 --version 2>&1
      if ("$ver" -match 'Python 3\.') { $python = $cand; Write-Host "    found: $ver ($cand)"; break }
    } catch { }
  }
}
if (-not $python) {
  throw 'Python 3 was not found. Install it from https://www.python.org/ (check "Add python.exe to PATH") and run this script again.'
}

# 2. Copy the tools
Step "Copying tools to $Bin"
New-Item -ItemType Directory -Force -Path $Bin | Out-Null
Copy-Item -Force (Join-Path $Repo 'bin\*') $Bin
Get-ChildItem (Join-Path $Repo 'bin') | ForEach-Object { Write-Host "    $($_.Name)" }

# 3. Add to the user PATH (takes effect in new terminals)
$userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
if (-not $userPath) { $userPath = '' }
$parts = $userPath -split ';' | Where-Object { $_ -ne '' }
if ($parts -notcontains $Bin) {
  Step "Adding $Bin to the user PATH"
  [Environment]::SetEnvironmentVariable('Path', (($parts + $Bin) -join ';'), 'User')
  $env:Path = "$env:Path;$Bin"
  Write-Host '    Open a new terminal for the PATH change to take effect.'
} else {
  Step "$Bin is already in the user PATH"
}

# 4. Outline URL and API key
New-Item -ItemType Directory -Force -Path $Conf | Out-Null
$urlFile = Join-Path $Conf 'url'
$keyFile = Join-Path $Conf 'api-key'

if ($OutlineUrl) {
  Set-Content -Path $urlFile -Value $OutlineUrl.TrimEnd('/') -NoNewline -Encoding ASCII
} elseif (-not (Test-Path $urlFile)) {
  $OutlineUrl = Read-Host 'Outline URL (e.g. https://docs.example.com)'
  Set-Content -Path $urlFile -Value $OutlineUrl.TrimEnd('/') -NoNewline -Encoding ASCII
}
$OutlineUrl = (Get-Content $urlFile -Raw).Trim()
Step "Outline URL: $OutlineUrl"

if (-not (Test-Path $keyFile)) {
  Step 'Saving the Outline API key (Settings > API & Apps; leave Scopes empty)'
  $secure = Read-Host 'API key' -AsSecureString
  $plain = [Runtime.InteropServices.Marshal]::PtrToStringAuto(
    [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure))
  Set-Content -Path $keyFile -Value $plain.Trim() -NoNewline -Encoding ASCII
  # Only the current user can read the key file
  icacls $keyFile /inheritance:r /grant:r "$($env:USERNAME):(R,W)" | Out-Null
} else {
  Step "API key file already exists: $keyFile"
}

# 5. Claude Code skill
if (-not $SkipSkill) {
  Step "Copying the outline-sync skill to $SkillDst"
  New-Item -ItemType Directory -Force -Path $SkillDst | Out-Null
  Copy-Item -Force -Recurse (Join-Path $Repo 'skills\outline-sync\*') $SkillDst
}

# 6. MCP registration
$helper = Join-Path $Bin 'outline-mcp-headers.cmd'
$json = @{ type = 'http'; url = "$OutlineUrl/mcp"; headersHelper = $helper } | ConvertTo-Json -Compress
if ($RegisterMcp) {
  if (-not (Get-Command claude -ErrorAction SilentlyContinue)) {
    throw 'The claude command was not found. Install Claude Code first, or run without -RegisterMcp.'
  }
  Step 'Registering the Outline MCP server in Claude Code (user scope)'
  # Windows PowerShell 5.1 and PowerShell < 7.3 drop inner quotes of native arguments
  $arg = $json
  if ($PSVersionTable.PSVersion -lt [version]'7.3') { $arg = $json -replace '"', '\"' }
  & claude mcp add-json --scope user outline $arg
  & claude mcp get outline
} else {
  Step 'To register the Outline MCP server in Claude Code, run:'
  Write-Host "    claude mcp add-json --scope user outline '$json'"
  Write-Host '    (or run this script again with -RegisterMcp)'
}

Step 'Done. Try:  outline-sync <folder> --dry-run'
