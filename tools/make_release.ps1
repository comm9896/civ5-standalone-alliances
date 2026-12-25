# Builds a self-contained full release archive for Standalone Alliances (Mechanism 3).
# Contains DLC with bundled DLL, installer script and README - no git/CI/Tournament Mod needed.
param(
    [string]$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path,
    [string]$Version = '1.0',
    [string]$OutDir = (Join-Path $RepoRoot 'artifacts')
)

$ErrorActionPreference = 'Stop'
$packSource = Join-Path $RepoRoot 'release\StandaloneAlliances'
$dll = Join-Path $OutDir 'CvGameCore_Expansion2.dll'
$staging = Join-Path $OutDir ('StandaloneAlliances_' + $Version + '_Full')
$zip = Join-Path $OutDir ('StandaloneAlliances_' + $Version + '_Full.zip')

if (-not (Test-Path -LiteralPath $dll)) { throw "DLL artifact not found: $dll" }
if (-not (Test-Path -LiteralPath $packSource)) { throw "Pack source not found: $packSource" }
if (Test-Path -LiteralPath $staging) { Remove-Item -LiteralPath $staging -Recurse -Force }
New-Item -ItemType Directory -Path $staging -Force | Out-Null

# DLC folder with bundled DLL
$dlcDest = Join-Path $staging 'release\StandaloneAlliances'
Copy-Item -LiteralPath $packSource -Destination $dlcDest -Recurse -Force
Get-ChildItem -LiteralPath $dlcDest -Recurse -File -Filter '*.orig' | Remove-Item -Force
Copy-Item -LiteralPath $dll -Destination (Join-Path $dlcDest 'CvGameCore_Expansion2.dll') -Force

# Installer tools and README
New-Item -ItemType Directory -Path (Join-Path $staging 'tools') -Force | Out-Null
foreach ($tool in @('install_standalone.ps1','common_paths.ps1')) {
    Copy-Item -LiteralPath (Join-Path $RepoRoot "tools\$tool") -Destination (Join-Path $staging "tools\$tool") -Force
}
Copy-Item -LiteralPath (Join-Path $RepoRoot 'README.md') -Destination (Join-Path $staging 'README.md') -Force
Copy-Item -LiteralPath (Join-Path $RepoRoot 'Install_StandaloneAlliances.bat') -Destination (Join-Path $staging 'Install_StandaloneAlliances.bat') -Force

# Windows PowerShell 5.1 reads UTF-8 without BOM as ANSI; normalize staged .ps1 to UTF-8 BOM.
$utf8Bom = [System.Text.UTF8Encoding]::new($true)
Get-ChildItem -LiteralPath $staging -Recurse -File -Filter '*.ps1' | ForEach-Object {
    $text = [System.IO.File]::ReadAllText($_.FullName, [System.Text.UTF8Encoding]::new($false))
    [System.IO.File]::WriteAllText($_.FullName, $text, $utf8Bom)
}

# ASCII-only entry names; hashes of bundled DLC files
$hashes = @{}
Get-ChildItem -LiteralPath $staging -Recurse -File | ForEach-Object {
    $rel = $_.FullName.Substring($staging.Length + 1)
    if ($rel -match '[^\x20-\x7E]') { throw "Non-ASCII filename in release archive: $rel" }
}
Get-ChildItem -LiteralPath $dlcDest -Recurse -File | Where-Object { $_.Name -ne 'version.txt' } | ForEach-Object {
    $rel = $_.FullName.Substring($dlcDest.Length + 1)
    $hashes[$rel.Replace('\', '/')] = (Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash
}
$lines = @(
    "PackVersion=$Version",
    "BaseDllSha256=$((Get-FileHash -LiteralPath $dll -Algorithm SHA256).Hash)",
    "BuiltUtc=$([DateTime]::UtcNow.ToString('o'))",
    '--- HASHES ---'
)
$hashes.GetEnumerator() | Sort-Object Name | ForEach-Object { $lines += "$($_.Key)=$($_.Value)" }
[System.IO.File]::WriteAllText((Join-Path $dlcDest 'version.txt'), (($lines -join "`r`n") + "`r`n"), $utf8Bom)

if (Test-Path -LiteralPath $zip) { Remove-Item -LiteralPath $zip -Force }
Compress-Archive -Path (Join-Path $staging '*') -DestinationPath $zip -CompressionLevel Optimal
Write-Output "Release: $zip"
Write-Output "Size: $((Get-Item -LiteralPath $zip).Length)"
Write-Output "SHA256: $((Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash)"
