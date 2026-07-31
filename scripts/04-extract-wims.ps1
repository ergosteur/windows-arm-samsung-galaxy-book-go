<#
.SYNOPSIS
  Windows-native equivalent of 04-extract-wims.sh. Extracts boot.wim and
  install.wim from the clean ISO and stages them together with the driver
  pack into build\wim-work\handoff\, ready for 05-inject-drivers.ps1 --
  which can run right here (same machine), no cross-machine copy needed.
#>
[CmdletBinding()]
param()

$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "lib.ps1")

$iso = Get-CleanIso

$driverRoot = Get-ChildItem -Path (Join-Path $DriversDir "extracted") -Directory -ErrorAction SilentlyContinue | Select-Object -First 1
if (-not $driverRoot) {
  throw "Run .\03-fetch-drivers.ps1 first (no extracted drivers found)."
}

$handoff = Join-Path $WimWorkDir "handoff"
if (Test-Path $handoff) { Remove-Item -Recurse -Force $handoff }
New-Item -ItemType Directory -Force -Path $handoff | Out-Null

Write-Host "Mounting ISO and copying sources\boot.wim and sources\install.wim..."
$mount = Mount-DiskImage -ImagePath $iso -PassThru
try {
  $drive = "$((( $mount | Get-Volume ).DriveLetter)):"
  Copy-Item (Join-Path $drive "sources\boot.wim") (Join-Path $handoff "boot.wim")
  Copy-Item (Join-Path $drive "sources\install.wim") (Join-Path $handoff "install.wim")

  # Files copied off a mounted (read-only) ISO inherit the ReadOnly attribute,
  # which makes DISM refuse to mount them for write access later (error
  # 0xc1510111 "You do not have permissions to mount and modify this image").
  Set-ItemProperty (Join-Path $handoff "boot.wim") -Name IsReadOnly -Value $false
  Set-ItemProperty (Join-Path $handoff "install.wim") -Name IsReadOnly -Value $false
}
finally {
  Dismount-DiskImage -ImagePath $iso | Out-Null
}

Write-Host ""
Write-Host "Editions found in install.wim (these are exactly what will carry through"
Write-Host "to the final ISO -- nothing here is added, dropped, or renamed):"
$editions = Get-WindowsImage -ImagePath (Join-Path $handoff "install.wim")
$editionLines = $editions | ForEach-Object { "Index: {0}`tName: {1}" -f $_.ImageIndex, $_.ImageName }
$editionLines | ForEach-Object { Write-Host $_ }
$editionLines | Set-Content -Path (Join-Path $WimWorkDir "source-editions.txt")

Write-Host ""
Write-Host "Copying driver pack..."
Copy-Item -Recurse -Force $driverRoot.FullName (Join-Path $handoff "drivers")

Write-Host "Copying scripts\05-inject-drivers.ps1..."
Copy-Item -Force (Join-Path $PSScriptRoot "05-inject-drivers.ps1") $handoff

Write-Host @"

Handoff folder ready: $handoff

Run it right here (elevated PowerShell):
  cd '$handoff'
  Set-ExecutionPolicy -Scope Process Bypass
  .\05-inject-drivers.ps1

When it finishes, boot.wim and install.wim inside $handoff will be updated
in place. Copy them into: $WimWorkDir\injected\
Then run: .\06-rebuild-iso.ps1
"@
