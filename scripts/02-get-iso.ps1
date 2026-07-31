<#
.SYNOPSIS
  Windows-native equivalent of 02-get-iso.sh. Stages a clean Windows 11
  ARM64 ISO you already have for driver injection -- no download, no build.

.DESCRIPTION
  Get one from Microsoft directly:
    https://www.microsoft.com/en-us/software-download/windows11arm64
  (or build your own via uupdump.net, the Media Creation Tool, etc.)

  Validates the ISO by mounting it (Mount-DiskImage -- in-box, no 7z/ADK
  needed) and checking for sources\boot.wim and sources\install.wim.

.PARAMETER SrcIso
  Path to the clean Windows 11 ARM64 ISO.
#>
[CmdletBinding()]
param(
  [Parameter(Mandatory, Position = 0)]
  [string]$SrcIso
)

$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "lib.ps1")

if (-not (Test-Path $SrcIso)) {
  throw "ISO not found: $SrcIso"
}
$SrcIso = (Resolve-Path $SrcIso).Path

Write-Host "Mounting ISO to check for sources\boot.wim and sources\install.wim..."
$mount = Mount-DiskImage -ImagePath $SrcIso -PassThru
try {
  $vol = $mount | Get-Volume
  $drive = "$($vol.DriveLetter):"

  foreach ($wim in @("sources\boot.wim", "sources\install.wim")) {
    $full = Join-Path $drive $wim
    if (-not (Test-Path $full)) {
      throw "$wim not found on $drive -- is this a Windows install ISO?"
    }
  }

  # Microsoft's own official ARM64 media uses volume labels like
  # "CCCOMA_A64FRE_EN-GB_DV9" -- "_A64", not "ARM64"/"AA64".
  $label = $vol.FileSystemLabel
  if ($label -notmatch "(?i)arm64|aa64|_a64") {
    Write-Warning "Couldn't confirm this is an ARM64 ISO from its volume label ('$label')."
    Write-Warning "Continuing anyway -- make sure it actually is ARM64 before installing."
  }
}
finally {
  Dismount-DiskImage -ImagePath $SrcIso | Out-Null
}

New-Item -ItemType Directory -Force -Path $OutputDir | Out-Null
$dest = Join-Path $OutputDir (Split-Path $SrcIso -Leaf)
if ((Resolve-Path $SrcIso).Path -ne (Join-Path $OutputDir (Split-Path $SrcIso -Leaf))) {
  Copy-Item -Path $SrcIso -Destination $dest -Force
}
Set-CleanIso -Path $dest

Write-Host "Using $dest as the clean base ISO (original filename preserved)."
Write-Host "Next: .\03-fetch-drivers.ps1  then  .\04-extract-wims.ps1"
