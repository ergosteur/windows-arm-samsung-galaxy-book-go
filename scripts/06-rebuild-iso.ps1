<#
.SYNOPSIS
  Windows-native equivalent of 06-rebuild-iso.sh. Rebuilds a bootable ISO
  using the DISM-injected boot.wim/install.wim, via oscdimg.exe (fetched
  from Microsoft's symbol server by lib.ps1's Get-Oscdimg -- no ADK install).

.DESCRIPTION
  Authors a fresh boot catalog with oscdimg using a single UEFI El Torito
  entry pointing at efi\microsoft\boot\efisys.bin -- the same layout UUP
  dump's own Linux converter (genisoimage) uses for ARM64 specifically,
  since ARM64 Windows is UEFI-only (no BIOS/CSM entry needed or used).
#>
[CmdletBinding()]
param()

$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "lib.ps1")

$cleanIso = Get-CleanIso
$injected = Join-Path $WimWorkDir "injected"
$bootWim = Join-Path $injected "boot.wim"
$installWim = Join-Path $injected "install.wim"

foreach ($f in @($bootWim, $installWim)) {
  if (-not (Test-Path $f)) { throw "Missing: $f" }
}

Write-Host "Verifying editions in the injected install.wim match the original..."
$sourceEditionsPath = Join-Path $WimWorkDir "source-editions.txt"
$injectedEditions = Get-WindowsImage -ImagePath $installWim |
  ForEach-Object { "Index: {0}`tName: {1}" -f $_.ImageIndex, $_.ImageName }

if (Test-Path $sourceEditionsPath) {
  $sourceEditions = Get-Content $sourceEditionsPath
  $diff = Compare-Object $sourceEditions $injectedEditions
  if ($diff) {
    Write-Warning "Editions in the injected install.wim differ from the original ISO:"
    $diff | ForEach-Object { Write-Warning ("{0} {1}" -f $_.SideIndicator, $_.InputObject) }
    $ans = Read-Host "Continue anyway? [y/N]"
    if ($ans -notmatch "^[Yy]$") { exit 1 }
  }
  else {
    Write-Host "OK -- editions match:"
    $injectedEditions | ForEach-Object { Write-Host $_ }
  }
}
else {
  Write-Host "(no source-editions.txt from 04-extract-wims.ps1 to compare against -- skipping check)"
  $injectedEditions | ForEach-Object { Write-Host $_ }
}

# Override with a directory junction/mount point (e.g. mklink /J) on a
# drive with more free space if the ISO's drive is tight -- staging needs
# roughly the source ISO's size again. $STAGING_DIR lets that live
# elsewhere without disturbing the junction itself: if $staging already
# exists, only its *contents* are cleared (Remove-Item on the directory
# itself would delete a junction's link rather than just unlink it, on
# PowerShell 5.1, silently defeating the redirect).
$staging = if ($env:STAGING_DIR) { $env:STAGING_DIR } else { Join-Path $BuildDir "iso-staging" }
if (Test-Path $staging) {
  Get-ChildItem -Path $staging -Force | Remove-Item -Recurse -Force
}
else {
  New-Item -ItemType Directory -Force -Path $staging | Out-Null
}

Write-Host "Mounting clean ISO and copying its contents to a staging folder..."
$mount = Mount-DiskImage -ImagePath $cleanIso -PassThru
try {
  $vol = $mount | Get-Volume
  $drive = "$($vol.DriveLetter):"
  $volLabel = $vol.FileSystemLabel

  robocopy $drive $staging /E /R:1 /W:1 /NP /NFL /NDL | Out-Null
  if ($LASTEXITCODE -ge 8) {
    throw "robocopy failed while staging ISO contents (exit code $LASTEXITCODE)"
  }
}
finally {
  Dismount-DiskImage -ImagePath $cleanIso | Out-Null
}

Write-Host "Overwriting sources\boot.wim and sources\install.wim with the injected versions..."
Copy-Item -Force $bootWim (Join-Path $staging "sources\boot.wim")
Copy-Item -Force $installWim (Join-Path $staging "sources\install.wim")

$efisys = Join-Path $staging "efi\microsoft\boot\efisys.bin"
if (-not (Test-Path $efisys)) { throw "Expected boot file missing from staged ISO: $efisys" }

$oscdimg = Get-Oscdimg

New-Item -ItemType Directory -Force -Path $OutputDir | Out-Null
$cleanBase = Split-Path $cleanIso -Leaf
$cleanExt = [IO.Path]::GetExtension($cleanBase)
$cleanName = [IO.Path]::GetFileNameWithoutExtension($cleanBase)
$outIso = Join-Path $OutputDir "${cleanName}_samsung-galaxybookgo${cleanExt}"

Write-Host "Building final ISO with oscdimg..."
$bootdata = "1#pEF,e,b$efisys"
& $oscdimg -m -o -u2 -udfver102 "-bootdata:$bootdata" "-l$volLabel" $staging $outIso
if ($LASTEXITCODE -ne 0) {
  throw "oscdimg failed (exit code $LASTEXITCODE)"
}

Write-Host ""
Write-Host "Final ISO ready: $outIso"
Write-Host "Write it to USB with Rufus and install as normal."
