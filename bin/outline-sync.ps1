<#
.SYNOPSIS
  outline-sync (PowerShell version): push a local folder of Markdown files to an Outline collection.

.DESCRIPTION
  Same behavior and the same .outline-map.json format as outline-sync.py, so one
  folder can be synced from both Windows and Linux/macOS.
  Works on Windows PowerShell 5.1 and PowerShell 7. No Python needed.

  Local layout (the folder is the collection):
    <root>\.collection.json     {"id": "<collection id>", "name": "..."}
    <root>\01-foo.md            a document; first line must be "# Title"
    <root>\01-foo\02-bar.md     a child of 01-foo.md
    <root>\.outline-map.json    managed by this script

  Config:
    Outline URL : $env:OUTLINE_URL, or the file ~\.config\outline\url
    API key     : the file $env:OUTLINE_API_KEY_FILE, or ~\.config\outline\api-key

.EXAMPLE
  outline-sync my-book --dry-run
  outline-sync my-book
  outline-sync my-book --force
#>

$ErrorActionPreference = 'Stop'
$Utf8NoBom = New-Object System.Text.UTF8Encoding($false)
try { [Console]::OutputEncoding = $Utf8NoBom } catch { }
# Windows PowerShell 5.1 may not enable TLS 1.2 by default
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

function Fail([string]$msg) { [Console]::Error.WriteLine($msg); exit 1 }

# ---- arguments (same spelling as the Python version) ----
$Root = $null; $DryRun = $false; $Force = $false
foreach ($a in $args) {
  switch -Regex ($a) {
    '^(--dry-run|-DryRun)$' { $DryRun = $true; continue }
    '^(--force|-Force)$'    { $Force = $true; continue }
    '^(-h|--help|-\?)$'     { Write-Output 'usage: outline-sync <folder> [--dry-run] [--force]'; exit 0 }
    '^-'                    { Fail "unknown option: $a" }
    default                 { if ($Root) { Fail "unexpected argument: $a" }; $Root = $a }
  }
}
if (-not $Root) { Fail 'usage: outline-sync <folder> [--dry-run] [--force]' }

# ---- helpers ----
function Read-Utf8([string]$path) { [IO.File]::ReadAllText($path, [Text.Encoding]::UTF8) }  # strips a BOM
function Write-Utf8([string]$path, [string]$text) { [IO.File]::WriteAllText($path, $text, $Utf8NoBom) }

# PowerShell 7 turns ISO date strings into [datetime]; keep Outline's exact string form.
function ConvertTo-Iso($v) {
  if ($v -is [datetime]) {
    return $v.ToUniversalTime().ToString("yyyy-MM-dd'T'HH:mm:ss.fff'Z'", [Globalization.CultureInfo]::InvariantCulture)
  }
  return $v
}

# ConvertFrom-Json gives PSCustomObject; Windows PowerShell 5.1 has no -AsHashtable.
function ConvertTo-Plain($obj) {
  if ($null -eq $obj) { return $null }
  if ($obj -is [System.Management.Automation.PSCustomObject]) {
    $h = [ordered]@{}
    foreach ($p in $obj.PSObject.Properties) { $h[$p.Name] = ConvertTo-Plain $p.Value }
    return $h
  }
  if (($obj -is [System.Collections.IList]) -and -not ($obj -is [string])) {
    $list = New-Object System.Collections.ArrayList
    foreach ($x in $obj) { [void]$list.Add((ConvertTo-Plain $x)) }
    return , $list.ToArray()
  }
  return (ConvertTo-Iso $obj)
}

function Read-JsonFile([string]$path) { ConvertTo-Plain ((Read-Utf8 $path) | ConvertFrom-Json) }
function Write-JsonFile([string]$path, $obj) { Write-Utf8 $path (($obj | ConvertTo-Json -Depth 10) + "`n") }

$Sha = [Security.Cryptography.SHA256]::Create()
function Get-Digest([string]$title, [string]$body) {
  $bytes = [Text.Encoding]::UTF8.GetBytes($title + [char]0 + $body)
  ($Sha.ComputeHash($bytes) | ForEach-Object { $_.ToString('x2') }) -join ''
}

# Same rules as the Python version, so both compute the same digest.
function Read-Doc([string]$path) {
  $lines = (Read-Utf8 $path) -split "\r?\n"
  if ($lines.Count -eq 0 -or -not $lines[0].StartsWith('# ')) { Fail "${path}: the first line must be '# Title'" }
  $title = $lines[0].Substring(2).Trim()
  $rest = ''
  if ($lines.Count -gt 1) { $rest = $lines[1..($lines.Count - 1)] -join "`n" }
  $body = $rest.Trim("`n") + "`n"
  if ($body.TrimStart().StartsWith('# ')) { Fail "${path}: the body must not start with another H1" }
  return @{ Title = $title; Body = $body }
}

# ---- config ----
$ConfDir = Join-Path (Join-Path $HOME '.config') 'outline'
function Get-OutlineUrl {
  $url = $env:OUTLINE_URL
  $f = Join-Path $ConfDir 'url'
  if (-not $url -and (Test-Path -LiteralPath $f)) { $url = (Read-Utf8 $f).Trim() }
  if (-not $url) { Fail 'Outline URL is not set. Put it in ~\.config\outline\url (e.g. https://docs.example.com) or set OUTLINE_URL.' }
  return $url.TrimEnd('/')
}
function Get-ApiKey {
  $f = $env:OUTLINE_API_KEY_FILE
  if (-not $f) { $f = Join-Path $ConfDir 'api-key' }
  if (-not (Test-Path -LiteralPath $f)) { Fail "API key file not found: $f" }
  return (Read-Utf8 $f).Trim()
}

$script:Base = $null; $script:Key = $null
function Invoke-Outline([string]$method, $payload) {
  $json = $payload | ConvertTo-Json -Depth 10 -Compress
  $bytes = [Text.Encoding]::UTF8.GetBytes($json)  # send UTF-8 bytes; 5.1 mangles non-ASCII strings
  try {
    $r = Invoke-RestMethod -Method Post -Uri "$script:Base/api/$method" -TimeoutSec 30 `
      -Headers @{ Authorization = "Bearer $script:Key"; Accept = 'application/json' } `
      -ContentType 'application/json; charset=utf-8' -Body $bytes
  } catch {
    $detail = $_.ErrorDetails.Message
    if (-not $detail) { $detail = $_.Exception.Message }
    Fail "API $method failed: $detail"
  }
  return ConvertTo-Plain $r.data
}

# ---- main ----
$rootFull = (Resolve-Path -LiteralPath $Root).ProviderPath.TrimEnd('\', '/')
$metaFile = Join-Path $rootFull '.collection.json'
$mapFile = Join-Path $rootFull '.outline-map.json'
if (-not (Test-Path -LiteralPath $metaFile)) { Fail "$metaFile not found. Create it with {`"name`": `"<collection name>`"}." }
$meta = Read-JsonFile $metaFile
$script:mp = [ordered]@{}
if (Test-Path -LiteralPath $mapFile) { $loaded = Read-JsonFile $mapFile; if ($loaded) { $script:mp = $loaded } }
if (-not $DryRun) { $script:Base = Get-OutlineUrl; $script:Key = Get-ApiKey }

function Save-Map { if (-not $DryRun) { Write-JsonFile $mapFile $script:mp } }

$coll = $meta['id']
if (-not $coll) {
  Write-Output "[create collection] $($meta['name'])"
  if ($DryRun) { $coll = 'DRY-RUN' }
  else {
    $coll = (Invoke-Outline 'collections.create' @{ name = $meta['name'] })['id']
    $meta['id'] = $coll
    Write-JsonFile $metaFile $meta
  }
}

$script:stats = [ordered]@{ created = 0; updated = 0; unchanged = 0; skipped = 0; moved = 0 }
$script:seen = @{}

function Sync-Level([string]$folder, $parentId) {
  $names = @(Get-ChildItem -LiteralPath $folder -File | Where-Object { $_.Extension -eq '.md' } | ForEach-Object { $_.Name })
  [Array]::Sort($names, [StringComparer]::Ordinal)  # same order as the Python version
  $level = @()

  foreach ($name in $names) {
    $full = Join-Path $folder $name
    $rel = $full.Substring($rootFull.Length).TrimStart('\', '/') -replace '\\', '/'
    $script:seen[$rel] = $true
    $doc = Read-Doc $full
    $digest = Get-Digest $doc.Title $doc.Body
    $ent = $script:mp[$rel]

    if ($null -eq $ent) {
      Write-Output "[create]    $rel"
      $script:stats.created++
      if ($DryRun) { $docId = 'DRY-RUN' }
      else {
        $p = @{ title = $doc.Title; text = $doc.Body; collectionId = $coll; publish = $true }
        if ($parentId) { $p.parentDocumentId = $parentId }
        $d = Invoke-Outline 'documents.create' $p
        $docId = $d['id']
        $script:mp[$rel] = [ordered]@{ id = $docId; hash = $digest; updatedAt = $d['updatedAt'] }
        Save-Map
      }
    } else {
      $docId = $ent['id']
      if ($ent['hash'] -eq $digest -and -not $Force) { $script:stats.unchanged++ }
      else {
        $edited = $false
        if (-not $DryRun -and -not $Force -and $ent['updatedAt']) {
          $cur = Invoke-Outline 'documents.info' @{ id = $docId }
          $edited = ($cur['updatedAt'] -ne $ent['updatedAt'])
        }
        if ($edited) {
          Write-Output "[skip]      $rel  (edited in Outline since last sync; use --force)"
          $script:stats.skipped++
        } else {
          Write-Output "[update]    $rel"
          $script:stats.updated++
          if (-not $DryRun) {
            $d = Invoke-Outline 'documents.update' @{ id = $docId; title = $doc.Title; text = $doc.Body }
            $ent['hash'] = $digest; $ent['updatedAt'] = $d['updatedAt']
            Save-Map
          }
        }
      }
    }
    $level += , @{ Name = $name; Rel = $rel; Id = $docId }
  }

  # Keep the Outline order the same as the file order. A move without an index
  # appends to the end, so when anything is out of place, append all in order.
  if (-not $DryRun -and $level.Count -gt 0) {
    $order = @($level | ForEach-Object { $_.Rel })
    $key = $order -join "`n"
    $outOfPlace = $false
    foreach ($item in $level) {
      $e = $script:mp[$item.Rel]
      if ($e['parent'] -ne $parentId -or ((@($e['order']) -join "`n") -cne $key)) { $outOfPlace = $true }
    }
    if ($outOfPlace) {
      foreach ($item in $level) {
        $p = @{ id = $item.Id; collectionId = $coll }
        if ($parentId) { $p.parentDocumentId = $parentId }
        [void](Invoke-Outline 'documents.move' $p)
        $e = $script:mp[$item.Rel]
        $e['parent'] = $parentId
        $e['order'] = $order
        $e['updatedAt'] = (Invoke-Outline 'documents.info' @{ id = $item.Id })['updatedAt']
        Save-Map
        $script:stats.moved++
      }
    }
  }

  foreach ($item in $level) {
    $sub = Join-Path $folder ([IO.Path]::GetFileNameWithoutExtension($item.Name))
    if (Test-Path -LiteralPath $sub -PathType Container) { Sync-Level $sub $item.Id }
  }
}

Sync-Level $rootFull $null

foreach ($rel in @($script:mp.Keys | Sort-Object)) {
  if (-not $script:seen.ContainsKey($rel)) { Write-Output "[orphan]    $rel  (no local file; left as is in Outline)" }
}

$summary = ($script:stats.GetEnumerator() | ForEach-Object { "$($_.Key) $($_.Value)" }) -join ', '
if ($DryRun) { Write-Output "done: $summary (dry run, nothing sent)" } else { Write-Output "done: $summary" }
