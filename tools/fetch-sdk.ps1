<#
.SYNOPSIS
Downloads the Windows SDK zip that sdk-release.txt pins, and refuses any other file.

.DESCRIPTION
Reads tag= and sha256= from the pin file. Unless the zip is already in -OutDir,
downloads contactci-core_<version>_windows_x64.zip from that release of
host-runtime with the gh CLI, which needs a login with read access to it. Then
checks the zip's SHA-256: a file that does not match is deleted and the script
stops. Writes the zip's path to the output.

.EXAMPLE
.\tools\fetch-sdk.ps1
#>
param(
    # Two-argument Join-Path, so that Windows PowerShell 5.1 runs it too.
    [string]$PinFile = (Join-Path (Join-Path $PSScriptRoot '..') 'sdk-release.txt'),
    [string]$OutDir = (Join-Path (Join-Path $PSScriptRoot '..') 'artifacts')
)

$ErrorActionPreference = 'Stop'

$pin = @{}
foreach ($line in Get-Content $PinFile) {
    if ($line -match '^(\w+)=(\S+)$') { $pin[$Matches[1]] = $Matches[2] }
}
$tag = $pin['tag']
$sha256 = $pin['sha256']
if ($tag -notmatch '^v\d+\.\d+\.\d+(-rc\.\d+)?$') {
    throw "$PinFile needs a tag= such as v3.1.0 or v3.1.0-rc.1; found '$tag'"
}
if ($sha256 -notmatch '^[0-9a-fA-F]{64}$') {
    throw "$PinFile needs a sha256= of 64 hex digits; found '$sha256'"
}

$name = "contactci-core_$($tag.Substring(1))_windows_x64.zip"
$zip = Join-Path $OutDir $name

if (-not (Test-Path $zip)) {
    New-Item -ItemType Directory -Force $OutDir | Out-Null
    gh release download $tag --repo Contact-Control-Interfaces/host-runtime --pattern $name --dir $OutDir
    if ($LASTEXITCODE -ne 0) { throw "gh release download $tag failed with exit code $LASTEXITCODE" }
}

$found = (Get-FileHash -Algorithm SHA256 $zip).Hash.ToLowerInvariant()
if ($found -ne $sha256) {
    Remove-Item $zip
    throw "$name doesn't match $(Split-Path -Leaf $PinFile): pinned $sha256, found $found"
}

(Resolve-Path $zip).Path
