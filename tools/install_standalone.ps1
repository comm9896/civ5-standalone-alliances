# Mechanism 3 installer: fully standalone Alliances DLC (no Tournament Mod dependency).
param(
    [string]$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path,
    [string]$PackSource = (Join-Path $RepoRoot 'release\StandaloneAlliances'),
    [string]$DllPath = '',
    [string]$DlcRoot = '',
    [switch]$Restore
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'common_paths.ps1')
if (-not $DlcRoot) { $DlcRoot = $Civ5DlcRoot }
$PackDir = Join-Path $DlcRoot 'StandaloneAlliances'
$BackupFile = Join-Path $Civ5Temp 'StandaloneAlliances_disabled_dlls.json'
if (-not $DllPath) {
    # Full release bundles the DLL inside the pack; fall back to local CI artifact in a git checkout.
    $DllPath = Join-Path $PackSource 'CvGameCore_Expansion2.dll'
    if (-not (Test-Path -LiteralPath $DllPath)) { $DllPath = Join-Path $RepoRoot 'artifacts\CvGameCore_Expansion2.dll' }
}

function Enable-DisabledDlls {
    if (-not (Test-Path -LiteralPath $BackupFile)) { return }
    $map = Get-Content -LiteralPath $BackupFile -Raw | ConvertFrom-Json
    foreach ($prop in $map.PSObject.Properties) {
        if (Test-Path -LiteralPath $prop.Name) { Move-Item -LiteralPath $prop.Name -Destination $prop.Value -Force }
    }
    Remove-Item -LiteralPath $BackupFile -Force
}

if ($Restore) {
    if (Test-Path -LiteralPath $PackDir) { Remove-Item -LiteralPath $PackDir -Recurse -Force }
    Enable-DisabledDlls
    Write-Output 'Standalone Alliances removed; original DLLs restored.'
    exit 0
}

if (-not (Test-Path -LiteralPath $PackSource)) { throw "Pack source not found: $PackSource" }
if (-not (Test-Path -LiteralPath $DllPath)) { throw "DLL not found: $DllPath" }
New-Item -ItemType Directory -Path $PackDir -Force | Out-Null
foreach ($f in (Get-ChildItem -LiteralPath $PackSource -Force | Where-Object { $_.Extension -ne '.orig' })) {
    Copy-Item -LiteralPath $f.FullName -Destination (Join-Path $PackDir $f.Name) -Recurse -Force
}
Get-ChildItem -LiteralPath $PackDir -Recurse -File -Filter '*.orig' | Remove-Item -Force
Copy-Item -LiteralPath $DllPath -Destination (Join-Path $PackDir 'CvGameCore_Expansion2.dll') -Force

# Disable other custom mod DLLs; keep base Expansion/Expansion2 DLLs intact.
$map = @{}
foreach ($d in (Get-ChildItem -LiteralPath $DlcRoot -Directory -ErrorAction SilentlyContinue)) {
    if ($d.Name -eq 'StandaloneAlliances' -or $d.Name -like 'Expansion*' -or $d.Name -like 'DLC_*') { continue }
    $dll = Join-Path $d.FullName 'CvGameCore_Expansion2.dll'
    if (Test-Path -LiteralPath $dll) {
        $disabled = "$dll.disabled"
        if (Test-Path -LiteralPath $disabled) { Remove-Item -LiteralPath $disabled -Force }
        Move-Item -LiteralPath $dll -Destination $disabled -Force
        $map[$disabled] = $dll
        Write-Output "  Disabled DLL: $($d.Name)"
    }
}
$map | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $BackupFile -Encoding UTF8

Write-Output "Installed Standalone Alliances into $PackDir"
Write-Output 'Restart Civilization V to load the DLL.'
