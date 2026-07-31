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

## Why a Windows machine is needed partway through

Steps 1, 2, and 4 run fine on Linux/macOS. Driver injection (step 3) needs
real Windows: `DISM /Add-Driver` doesn't just copy files — it parses each
`.inf`, stages it into the offline image's driver store, and writes matching
PnP registry entries. There's no reliable open-source equivalent of that
staging logic, so this one step runs on Windows (a VM is fine).

## Usage

### On Linux/macOS

Requires: `wimlib-imagex`, `xorriso`, `curl`, `unzip`, `7z`.

```
brew install wimlib xorriso p7zip   # macOS/Homebrew
# or: sudo dnf install wimlib-utils xorriso p7zip   (Fedora/atomic — run in
#     a distrobox/toolbox if your base OS is immutable)
# or: sudo apt install wimtools xorriso p7zip-full   (Debian/Ubuntu)

# Step 1: download a clean Windows 11 ARM64 ISO from Microsoft:
#   https://www.microsoft.com/en-us/software-download/windows11arm64
# (or build your own via uupdump.net, the Media Creation Tool, etc.)

./scripts/02-get-iso.sh /path/to/your-clean-win11-arm64.iso
./scripts/03-fetch-drivers.sh       # download + extract OEM driver pack
./scripts/04-extract-wims.sh        # stage boot.wim/install.wim + drivers for handoff
```

This produces `build/wim-work/handoff/` — copy that whole folder to a
Windows machine or VM.

### On Windows (elevated PowerShell)

```powershell
cd path\to\handoff
Set-ExecutionPolicy -Scope Process Bypass
.\05-inject-drivers.ps1
```

Copy the resulting `boot.wim` and `install.wim` back to the Linux machine,
into `build/wim-work/injected/`.

### Back on Linux/macOS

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
