<#
.SYNOPSIS
  Windows-native equivalent of 03-fetch-drivers.sh. Downloads and extracts
  the OEM driver pack for the Samsung Galaxy Book Go Snapdragon 7c Gen 2
  (NP340XLA), archived at:
    https://archive.org/details/samsung-galaxy-book-go-snapdragon-7c-gen-2-np340xla-drivers
  Not committed to this repo -- third-party redistribution, fetched fresh.
#>
[CmdletBinding()]
param()

$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "lib.ps1")

New-Item -ItemType Directory -Force -Path $DriversDir | Out-Null
$zipPath = Join-Path $DriversDir $DriverZipName

Write-Host "Downloading driver pack from archive.org..."
curl.exe -L $DriverArchiveUrl -o $zipPath

$extractedDir = Join-Path $DriversDir "extracted"
if (Test-Path $extractedDir) { Remove-Item -Recurse -Force $extractedDir }
Expand-Archive -Path $zipPath -DestinationPath $extractedDir -Force

$driverRoot = Get-ChildItem -Path $extractedDir -Directory | Select-Object -First 1
$infCount = (Get-ChildItem -Path $driverRoot.FullName -Filter "*.inf" -Recurse -File).Count
Write-Host "Extracted $infCount driver packages to:"
Write-Host "  $($driverRoot.FullName)"
Write-Host "Next: .\04-extract-wims.ps1"
