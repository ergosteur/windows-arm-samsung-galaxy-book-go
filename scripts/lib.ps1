<#
Shared config/helpers for the PowerShell (Windows-native) scripts in this
directory. Targets PowerShell 5.1 (in-box on Windows) -- no PS7-only syntax.
#>

$RepoRoot = Resolve-Path (Join-Path $PSScriptRoot "..")
if (-not $env:BUILD_DIR) { $env:BUILD_DIR = Join-Path $RepoRoot "build" }
$BuildDir = $env:BUILD_DIR
$DriversDir = Join-Path $BuildDir "drivers"
$WimWorkDir = Join-Path $BuildDir "wim-work"
$OutputDir = Join-Path $BuildDir "output"
$ToolsDir = Join-Path $BuildDir "tools"

$DriverArchiveId = "samsung-galaxy-book-go-snapdragon-7c-gen-2-np340xla-drivers"
$DriverZipName = "Samsung_Galaxy_Book_Go_Snapdragon7cGen2_NP340XLA_Drivers.zip"
$DriverArchiveUrl = "https://archive.org/download/$DriverArchiveId/$DriverZipName"

$CleanIsoState = Join-Path $BuildDir ".clean-iso-path"

New-Item -ItemType Directory -Force -Path $BuildDir | Out-Null

function Set-CleanIso {
  param([Parameter(Mandatory)][string]$Path)
  Set-Content -Path $CleanIsoState -Value $Path -NoNewline
}

function Get-CleanIso {
  if (-not (Test-Path $CleanIsoState)) {
    throw "No clean ISO recorded yet -- run .\02-get-iso.ps1 first."
  }
  $path = Get-Content -Path $CleanIsoState -Raw
  if (-not (Test-Path $path)) {
    throw "Recorded clean ISO no longer exists: $path`nRun .\02-get-iso.ps1 again."
  }
  return $path
}

function Get-Oscdimg {
  <#
  Fetches oscdimg.exe (Microsoft's ISO-authoring tool, normally only
  shipped inside the multi-GB Windows ADK) directly from Microsoft's own
  public symbol server, keyed by its known PE timestamp/size hash. This is
  the same binary the ADK installs -- just retrieved without installing the
  rest of the ADK. Cached under build/tools so it's only fetched once.
  #>
  $exePath = Join-Path $ToolsDir "oscdimg.exe"
  if (Test-Path $exePath) { return $exePath }

  New-Item -ItemType Directory -Force -Path $ToolsDir | Out-Null
  $url = "https://msdl.microsoft.com/download/symbols/oscdimg.exe/688CABB065000/oscdimg.exe"
  Write-Host "Fetching oscdimg.exe from Microsoft's symbol server..."
  curl.exe -sL -A "Microsoft-Symbol-Server/10.0.0.0" $url -o $exePath

  if (-not (Test-Path $exePath) -or (Get-Item $exePath).Length -lt 10000) {
    Remove-Item -Force -ErrorAction SilentlyContinue $exePath
    throw "Failed to fetch oscdimg.exe from the symbol server."
  }
  return $exePath
}
