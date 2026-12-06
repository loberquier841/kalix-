<#
.SYNOPSIS
  Construit TENΛ Budget pour Windows et prépare les artefacts de diffusion.

.DESCRIPTION
  À exécuter sur Windows 10/11 x64 avec Flutter, Visual Studio 2022
  (charge de travail « Développement Desktop en C++ ») et le SDK Windows.
  Inno Setup 6 et MakeAppx sont facultatifs : s'ils sont absents, l'étape
  correspondante est ignorée avec un message explicite.

  Produit dans release\windows :
    - un dossier portable (copie du build Release) ;
    - TENA-Budget-<version>-x64-portable.zip ;
    - TENA-Budget-<version>-x64-setup.exe (si Inno Setup est disponible) ;
    - TENA-Budget-<version>-x64.msix (si MakeAppx est disponible) ;
    - SHA256SUMS.txt.

  Aucun certificat n'est appliqué : les binaires ne sont pas signés.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File installer\windows\build_windows.ps1
#>

[CmdletBinding()]
param(
  [switch]$SkipInstaller,
  [switch]$SkipMsix,
  [switch]$SkipPortable
)

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$AppDir = Join-Path $RepoRoot 'tena_app'
$Pubspec = Join-Path $AppDir 'pubspec.yaml'
$ReleaseRoot = Join-Path $RepoRoot 'release\windows'

if (-not (Test-Path $Pubspec)) {
  throw "pubspec.yaml introuvable : $Pubspec"
}

# ── Version ────────────────────────────────────────────────────────────────
$versionLine = Select-String -Path $Pubspec -Pattern '^version:\s*(.+)$' |
  Select-Object -First 1
if (-not $versionLine) {
  throw 'Version absente du pubspec.yaml.'
}
$rawVersion = $versionLine.Matches[0].Groups[1].Value.Trim()
$parts = $rawVersion.Split('+')
$appVersion = $parts[0]
$buildNumber = if ($parts.Length -gt 1 -and $parts[1]) { $parts[1] } else { '1' }

Write-Host "TENΛ Budget $appVersion+$buildNumber — build Windows x64" -ForegroundColor Cyan

# ── Outils ─────────────────────────────────────────────────────────────────
$flutter = Get-Command flutter -ErrorAction SilentlyContinue
if (-not $flutter) {
  throw 'Flutter est introuvable dans le PATH. Installez Flutter stable puis relancez.'
}

Push-Location $AppDir
try {
  & flutter pub get
  if ($LASTEXITCODE -ne 0) { throw 'flutter pub get a échoué.' }

  & flutter build windows --release --build-name=$appVersion --build-number=$buildNumber
  if ($LASTEXITCODE -ne 0) { throw 'flutter build windows a échoué.' }
} finally {
  Pop-Location
}

$releaseCandidates = @(
  (Join-Path $AppDir 'build\windows\x64\runner\Release'),
  (Join-Path $AppDir 'build\windows\runner\Release')
)
$releaseDir = $releaseCandidates | Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $releaseDir) {
  throw "Build Release introuvable. Chemins testés : $($releaseCandidates -join ', ')"
}
$exePath = Join-Path $releaseDir 'tena_budget.exe'
if (-not (Test-Path $exePath)) {
  throw "tena_budget.exe introuvable dans $releaseDir"
}

New-Item -ItemType Directory -Force -Path $ReleaseRoot | Out-Null
$baseName = "TENA-Budget-$appVersion-x64"

# ── Dossier portable + ZIP ─────────────────────────────────────────────────
if (-not $SkipPortable) {
  $portableDir = Join-Path $ReleaseRoot "$baseName-portable"
  if (Test-Path $portableDir) { Remove-Item -Recurse -Force $portableDir }
  Copy-Item -Recurse -Path $releaseDir -Destination $portableDir

  $portableZip = Join-Path $ReleaseRoot "$baseName-portable.zip"
  if (Test-Path $portableZip) { Remove-Item -Force $portableZip }
  Compress-Archive -Path (Join-Path $portableDir '*') -DestinationPath $portableZip
  Write-Host "Portable : $portableZip" -ForegroundColor Green
}

# ── Installeur Inno Setup ──────────────────────────────────────────────────
if (-not $SkipInstaller) {
  $isccCandidates = @(
    (Join-Path ${env:ProgramFiles(x86)} 'Inno Setup 6\ISCC.exe'),
    (Join-Path $env:ProgramFiles 'Inno Setup 6\ISCC.exe'),
    (Join-Path $env:LOCALAPPDATA 'Programs\Inno Setup 6\ISCC.exe')
  )
  $iscc = $isccCandidates | Where-Object { $_ -and (Test-Path $_) } | Select-Object -First 1

  if ($iscc) {
    & $iscc "/DBuildReleaseDir=$releaseDir" (Join-Path $PSScriptRoot 'tena_budget.iss')
    if ($LASTEXITCODE -ne 0) { throw 'La compilation Inno Setup a échoué.' }
    Write-Host 'Installeur : release\windows' -ForegroundColor Green
  } else {
    Write-Warning 'Inno Setup 6 (ISCC.exe) introuvable : installeur non généré.'
  }
}

# ── MSIX ───────────────────────────────────────────────────────────────────
if (-not $SkipMsix) {
  $makeAppxCandidates = @(
    (Join-Path ${env:ProgramFiles(x86)} 'Windows Kits\10\bin\x64\makeappx.exe')
  )
  $sdkBin = Join-Path ${env:ProgramFiles(x86)} 'Windows Kits\10\bin'
  if (Test-Path $sdkBin) {
    $sdkMakeAppx = Get-ChildItem -Path $sdkBin -Directory |
      Sort-Object Name -Descending |
      ForEach-Object { Join-Path $_.FullName 'x64\makeappx.exe' } |
      Where-Object { Test-Path $_ } |
      Select-Object -First 1
    if ($sdkMakeAppx) { $makeAppxCandidates = @($sdkMakeAppx) + $makeAppxCandidates }
  }
  $makeAppx = $makeAppxCandidates | Where-Object { $_ -and (Test-Path $_) } | Select-Object -First 1

  if ($makeAppx) {
    $stage = Join-Path $AppDir 'build\windows\msix-stage'
    if (Test-Path $stage) { Remove-Item -Recurse -Force $stage }
    New-Item -ItemType Directory -Force -Path $stage | Out-Null
    Copy-Item -Recurse -Path (Join-Path $releaseDir '*') -Destination $stage
    Copy-Item -Path (Join-Path $PSScriptRoot 'msix\AppxManifest.xml') -Destination $stage
    Copy-Item -Recurse -Path (Join-Path $PSScriptRoot 'msix\Assets') -Destination $stage

    $msixPath = Join-Path $ReleaseRoot "$baseName.msix"
    if (Test-Path $msixPath) { Remove-Item -Force $msixPath }
    & $makeAppx pack /d $stage /p $msixPath /o
    if ($LASTEXITCODE -ne 0) { throw 'makeappx pack a échoué.' }
    Write-Host "MSIX (non signé) : $msixPath" -ForegroundColor Green
    Write-Warning 'Le MSIX n''est pas signé : voir docs/WINDOWS_BUILD.md avant installation.'
  } else {
    Write-Warning 'MakeAppx (SDK Windows) introuvable : MSIX non généré.'
  }
}

# ── Empreintes ─────────────────────────────────────────────────────────────
$artifacts = Get-ChildItem -Path $ReleaseRoot -File |
  Where-Object { $_.Name -match '\.(exe|msix|zip)$' }
if ($artifacts) {
  $checksums = $artifacts | ForEach-Object {
    $hash = (Get-FileHash -Algorithm SHA256 -Path $_.FullName).Hash.ToLowerInvariant()
    "$hash  $($_.Name)"
  }
  $checksums | Set-Content -Encoding utf8 (Join-Path $ReleaseRoot 'SHA256SUMS.txt')
  Write-Host 'Empreintes : release\windows\SHA256SUMS.txt' -ForegroundColor Green
}

Write-Host ''
Write-Host 'Terminé. Aucun binaire n''est signé numériquement.' -ForegroundColor Yellow
Write-Host 'Vérifiez les artefacts sur une machine Windows avant diffusion.'
