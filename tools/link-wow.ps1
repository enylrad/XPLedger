<#
.SYNOPSIS
    Links this repository into the AddOns folder of every installed WoW flavor.

.DESCRIPTION
    Creates two directory junctions inside <WowRoot>\<flavor>\Interface\AddOns: Levelkin, and XPLedger, which only
    has what was saved with the old name. It does so for each flavor folder found (_retail_, _classic_,
    _classic_era_, _anniversary_, _classic_beta_, _ptr_, ...). Junctions do not require administrator rights and let
    the game load the working copy directly, so a /reload picks up code changes.

.PARAMETER WowRoot
    World of Warcraft installation folder.

.PARAMETER Flavors
    Optional list of flavor folders to link. Defaults to every "_name_" folder found.

.PARAMETER Remove
    Removes the junctions instead of creating them.

.EXAMPLE
    ./tools/link-wow.ps1
    ./tools/link-wow.ps1 -WowRoot "D:\Games\World of Warcraft" -Flavors _retail_
#>
param(
    [string]$WowRoot = "C:\Program Files (x86)\World of Warcraft",
    [string[]]$Flavors,
    [switch]$Remove
)

$ErrorActionPreference = "Stop"
$repository = Split-Path -Parent $PSScriptRoot
# The folder of each addon and what it links to. The second one only has what was saved with the old name.
$links = [ordered]@{
    "Levelkin" = $repository
    "XPLedger" = Join-Path $repository "Legacy"
}

if (-not (Test-Path $WowRoot)) {
    throw "WoW folder not found: $WowRoot"
}

if (-not $Flavors) {
    $Flavors = Get-ChildItem $WowRoot -Directory |
        Where-Object { $_.Name -match '^_.+_$' } |
        ForEach-Object { $_.Name }
}

foreach ($flavor in $Flavors) {
    $addons = Join-Path $WowRoot "$flavor\Interface\AddOns"

    foreach ($addonName in $links.Keys) {
        $target = Join-Path $addons $addonName
        $source = $links[$addonName]
        $item = Get-Item $target -ErrorAction SilentlyContinue

        if ($item -and $item.LinkType -ne "Junction") {
            Write-Warning "Skipping $target`: a real folder already exists there."
            continue
        }
        if ($item -and -not $Remove -and (@($item.Target)[0].TrimEnd("\") -eq $source)) {
            Write-Host "Already linked: $target"
            continue
        }
        if ($item) {
            # Removing a junction only deletes the link, never the repository.
            $item.Delete()
            Write-Host "Removed $target"
        }
        if (-not $Remove) {
            New-Item -ItemType Directory -Force $addons | Out-Null
            New-Item -ItemType Junction -Path $target -Target $source | Out-Null
            Write-Host "Linked $target -> $source"
        }
    }
}
