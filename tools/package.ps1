param(
  [string]$Configuration = 'Release',
  [string]$Version = '1.0'
)
$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent $PSScriptRoot
$source = Join-Path $root "build\windows\x64\runner\$Configuration"
$templates = Join-Path $PSScriptRoot 'templates'
$dist = Join-Path $root 'dist'
$appName = 'AI Timekeeper'
$appDir = Join-Path $dist $appName
$zipPath = Join-Path $dist ('ai_timekeeper_v' + $Version + '_win64.zip')

if (-not (Test-Path $source)) { throw "missing build output: $source (run flutter build windows --release first)" }
if (-not (Test-Path $templates)) { throw "missing templates: $templates" }

# Rebuild from scratch every time so repeated runs leave nothing behind.
if (Test-Path $appDir) { Remove-Item $appDir -Recurse -Force }
if (Test-Path $zipPath) { Remove-Item $zipPath -Force }
New-Item -ItemType Directory -Path $appDir -Force | Out-Null

# Copy runtime files only, skipping pdb and intermediate artifacts.
Get-ChildItem $source -Recurse -File |
  Where-Object { $_.Extension -ne '.pdb' } |
  ForEach-Object {
    $rel = $_.FullName.Substring($source.Length).TrimStart('\')
    $target = Join-Path $appDir $rel
    $dir = Split-Path -Parent $target
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    Copy-Item $_.FullName -Destination $target -Force
  }

Copy-Item (Join-Path $templates '*') -Destination $appDir -Force

Add-Type -AssemblyName System.IO.Compression.FileSystem
[System.IO.Compression.ZipFile]::CreateFromDirectory(
  $appDir, $zipPath,
  [System.IO.Compression.CompressionLevel]::Optimal, $false)

$files = Get-ChildItem $appDir -Recurse -File
$zip = Get-Item $zipPath
Write-Host ('dist dir : ' + $appDir + '  (' + $files.Count + ' files)')
Write-Host ('zip file : ' + $zip.FullName + '  (' + $zip.Length + ' bytes)')
