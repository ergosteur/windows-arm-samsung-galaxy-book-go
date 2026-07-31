# Windows 11 ARM64 install media for the Samsung Galaxy Book Go (NP340XLA)

Scripts to build a working Windows 11 ARM64 install ISO for the Samsung
Galaxy Book Go (Snapdragon 7c Gen 2, model NP340XLA).

A stock Windows 11 ARM64 ISO boots to a Setup screen with **no working
keyboard or USB**, because Windows Setup's WinPE environment doesn't include
this SoC's USB host controller (xHCI) or I2C keyboard/touchpad drivers, and
Samsung doesn't publish drivers for this model. This repo automates:

1. Staging a clean, official Windows 11 ARM64 ISO — download one directly
   from Microsoft at
   [microsoft.com/en-us/software-download/windows11arm64](https://www.microsoft.com/en-us/software-download/windows11arm64)
   (nothing Microsoft-owned is ever committed to this repo).
2. Fetching the OEM driver pack for this laptop from an
   [archive.org mirror](https://archive.org/details/samsung-galaxy-book-go-snapdragon-7c-gen-2-np340xla-drivers)
   (extracted from the original OEM Windows install by a third party — also
   not committed here).
3. Injecting those drivers into both `boot.wim` (fixes Setup itself) and
   `install.wim` (fixes the installed OS) via DISM.
4. Reassembling a bootable ISO.

## Why driver injection needs real Windows

Steps 1, 2, and 4 are just file manipulation and run fine on Linux/macOS.
Driver injection (step 3) needs real Windows: `DISM /Add-Driver` doesn't
just copy files — it parses each `.inf`, stages it into the offline image's
driver store, and writes matching PnP registry entries. There's no reliable
open-source equivalent of that staging logic. If you're not already on
Windows, a VM works fine for just this step (see Option B below).

## Usage

Two ways to run this: entirely on Windows (`.ps1` scripts, PowerShell 5.1 —
what ships in-box, no PS7/ADK install needed), or split across
Linux/macOS + a Windows machine for just the DISM step (`.sh` scripts).
Either way the final result is the same.

### Option A: all on Windows

Requires only what's already in Windows: PowerShell 5.1, `curl.exe`,
`Mount-DiskImage`/`Dism`/`Get-WindowsImage` (all in-box). `06-rebuild-iso.ps1`
fetches `oscdimg.exe` on first use directly from Microsoft's public symbol
server — the same binary the multi-GB Windows ADK installs, without
installing the rest of the ADK.

Run from an elevated PowerShell prompt:

```powershell
cd scripts
Set-ExecutionPolicy -Scope Process Bypass

.\02-get-iso.ps1 C:\path\to\your-clean-win11-arm64.iso
.\03-fetch-drivers.ps1
.\04-extract-wims.ps1
.\05-inject-drivers.ps1 -Root ..\build\wim-work\handoff
# copy build\wim-work\handoff\boot.wim and install.wim into build\wim-work\injected\
.\06-rebuild-iso.ps1
```

Final ISO: `build\output\<original-name>_samsung-galaxybookgo.iso`.

### Option B: Linux/macOS + a Windows machine/VM for DISM

Requires: `wimlib-imagex`, `curl`, `unzip`, `7z`, and a real `genisoimage`/
`mkisofs` with UDF support (the `xorriso -as mkisofs` emulation some distros
alias `genisoimage` to — Fedora/Bazzite included — silently lacks `-udf`;
`06-rebuild-iso.sh` detects and rejects that emulation with a clear error).

```
brew install wimlib p7zip cdrtools   # macOS/Homebrew — cdrtools = real genisoimage
# or: sudo apt install wimtools p7zip-full genisoimage   (Debian/Ubuntu)
# Fedora/atomic: run in a distrobox/toolbox if your base OS is immutable;
#   sudo dnf install wimlib-utils p7zip genisoimage

# Step 1: download a clean Windows 11 ARM64 ISO from Microsoft:
#   https://www.microsoft.com/en-us/software-download/windows11arm64
# (or build your own via uupdump.net, the Media Creation Tool, etc.)

./scripts/02-get-iso.sh /path/to/your-clean-win11-arm64.iso
./scripts/03-fetch-drivers.sh       # download + extract OEM driver pack
./scripts/04-extract-wims.sh        # stage boot.wim/install.wim + drivers for handoff
```

This produces `build/wim-work/handoff/` — copy that whole folder to a
Windows machine or VM (e.g. `scp -r build/wim-work/handoff/* winbox:C:/winarm/`).

On Windows (elevated PowerShell):

```powershell
cd C:\winarm
Set-ExecutionPolicy -Scope Process Bypass
.\05-inject-drivers.ps1
```

Copy the resulting `boot.wim` and `install.wim` back to the Linux/macOS
machine, into `build/wim-work/injected/`, then:

```
./scripts/06-rebuild-iso.sh
```

Final ISO: `build/output/<original-name>_samsung-galaxybookgo.iso` — the
source ISO's original filename (build number and all) is preserved end to
end, just tagged. Write it to USB with Rufus, `dd`, or Etcher, and install
normally.

## Editions / licensing / product key

Whatever editions are in `install.wim` going in are exactly what's in it
coming out — driver injection and ISO rebuild only add drivers, they never
add, remove, or rename an edition. `04-extract-wims.sh` prints the edition
list right after extraction so you can confirm what you're working with,
and `06-rebuild-iso.sh` re-checks that list against the DISM-injected WIM
before producing the final ISO, warning you if anything doesn't match.

You get whatever edition(s) your source ISO already had — Microsoft's public
download is multi-edition (Home + Pro), so which one installs is determined
by the product key you enter. Your OEM Home key (on the bottom of the laptop
/ in the BIOS) should select Home automatically.

## Repo contents

Only scripts and documentation are committed. Nothing here redistributes
Microsoft's Windows files or Samsung's driver binaries — the Windows ISO
comes from Microsoft directly and the drivers from the archive.org mirror,
both outside this repo, into a gitignored `build/` directory.
