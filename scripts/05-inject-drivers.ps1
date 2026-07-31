<#
.SYNOPSIS
  Injects the driver pack into every image index of boot.wim and install.wim
  using DISM, so Windows Setup (WinPE) and the installed OS both get working
  keyboard/USB/touchpad on this hardware.

.DESCRIPTION
  Run from an elevated PowerShell prompt, from inside the folder produced by
  04-extract-wims.sh (containing boot.wim, install.wim, and a drivers\ folder).

  DISM's /Add-Driver does more than copy files: it parses each .inf, stages
  it into the offline image's driver store, and writes matching PnP registry
  entries -- that's why this step needs real Windows/DISM rather than a
  Linux-only file copy.

.PARAMETER Root
  Folder containing boot.wim, install.wim, and drivers\. Defaults to the
  script's own folder.
#>
[CmdletBinding()]
param(
  [string]$Root = $PSScriptRoot
)

$ErrorActionPreference = "Stop"

function Assert-Admin {
  $id = [Security.Principal.WindowsIdentity]::GetCurrent()
  $p = New-Object Security.Principal.WindowsPrincipal($id)
  if (-not $p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw "Run this from an elevated (Administrator) PowerShell prompt."
  }
}

function Inject-AllIndices {
  param([string]$WimPath, [string]$DriversPath, [string]$MountDir)

  $info = Dism /Get-WimInfo /WimFile:$WimPath
  $indices = ($info | Select-String '^Index : (\d+)').Matches | ForEach-Object { $_.Groups[1].Value }

  foreach ($i in $indices) {
    Write-Host "== $(Split-Path $WimPath -Leaf) index $i ==" -ForegroundColor Cyan
    Dism /Cleanup-Wim | Out-Null
    Dism /Mount-Image /ImageFile:$WimPath /Index:$i /MountDir:$MountDir
    Dism /Image:$MountDir /Add-Driver /Driver:$DriversPath /Recurse /ForceUnsigned
    Dism /Unmount-Image /MountDir:$MountDir /Commit
  }
}

Assert-Admin

$bootWim = Join-Path $Root "boot.wim"
$installWim = Join-Path $Root "install.wim"
$drivers = Join-Path $Root "drivers"
$mount = Join-Path $Root "mount"

foreach ($p in @($bootWim, $installWim, $drivers)) {
  if (-not (Test-Path $p)) { throw "Missing required path: $p" }
}

New-Item -ItemType Directory -Force -Path $mount | Out-Null

Inject-AllIndices -WimPath $bootWim -DriversPath $drivers -MountDir $mount
Inject-AllIndices -WimPath $installWim -DriversPath $drivers -MountDir $mount

Write-Host ""
Write-Host "Done. Copy these back to the Linux build machine, into build/wim-work/injected/:" -ForegroundColor Green
Write-Host "  $bootWim"
Write-Host "  $installWim"
