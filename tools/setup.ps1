<#
.SYNOPSIS
    Installs the tools the checks need and that npm does not provide.

.DESCRIPTION
    Downloads luacheck, the Lua linter, as a standalone program into tools\bin, which git ignores. It needs no Lua
    interpreter. The version is pinned and the file is refused unless its SHA-256 is the expected one.

    Run it once after cloning, and again when the pinned version changes.

.EXAMPLE
    ./tools/setup.ps1
#>
$ErrorActionPreference = "Stop"

$luacheckVersion = "1.2.0"
# SHA-256 of luacheck.exe as published in that release. Update it together with the version.
$luacheckSha256 = "0F1C69C4D09F1EBB4D8DF14C215E4553E2E639BD4CB7BF3C639B0DAA6198317B"
$luacheckUrl = "https://github.com/lunarmodules/luacheck/releases/download/v$luacheckVersion/luacheck.exe"

$binDir = Join-Path $PSScriptRoot "bin"
$luacheckPath = Join-Path $binDir "luacheck.exe"

function Test-Sha256([string]$Path, [string]$Expected) {
    (Test-Path $Path) -and ((Get-FileHash $Path -Algorithm SHA256).Hash -eq $Expected)
}

if (Test-Sha256 $luacheckPath $luacheckSha256) {
    Write-Host "luacheck $luacheckVersion is already installed."
    exit 0
}

New-Item -ItemType Directory -Force $binDir | Out-Null
$download = "$luacheckPath.download"
Invoke-WebRequest -Uri $luacheckUrl -OutFile $download

if (-not (Test-Sha256 $download $luacheckSha256)) {
    $actual = (Get-FileHash $download -Algorithm SHA256).Hash
    Remove-Item $download
    throw "luacheck.exe has SHA-256 $actual, expected $luacheckSha256. Nothing was installed."
}

Move-Item -Force $download $luacheckPath
Write-Host "Installed luacheck $luacheckVersion in $luacheckPath"
