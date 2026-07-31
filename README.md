# Windows 11 ARM64 install media for the Samsung Galaxy Book Go (NP340XLA)

Scripts to build a working Windows 11 ARM64 install ISO for the Samsung
Galaxy Book Go (Snapdragon 7c Gen 2, model NP340XLA).

A stock Windows 11 ARM64 ISO boots to a Setup screen with **no working
keyboard or USB**, because Samsung doesn't publish drivers for this model
and the stock WinPE environment doesn't include them. This repo:

1. Stages a clean, official Windows 11 ARM64 ISO.
2. Fetches the OEM driver pack for this laptop from an
   [archive.org mirror](https://archive.org/details/samsung-galaxy-book-go-snapdragon-7c-gen-2-np340xla-drivers).
3. Injects those drivers into both `boot.wim` (fixes Setup itself) and
   `install.wim` (fixes the installed OS) via DISM.
4. Reassembles a bootable ISO.

Driver injection (step 3) requires a real Windows machine or VM — see
[DEVELOPMENT.md](DEVELOPMENT.md) for why.

## Usage

Two ways to run this — pick one:

- **Option A: all on Windows.** Just PowerShell 5.1 (in-box, no PS7/ADK).
- **Option B: Linux/macOS, with a Windows machine/VM for just the DISM step.**

### Option A: all on Windows

From an elevated PowerShell prompt:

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

Get a clean ISO from Microsoft at
[microsoft.com/en-us/software-download/windows11arm64](https://www.microsoft.com/en-us/software-download/windows11arm64).

Final ISO: `build\output\<original-name>_samsung-galaxybookgo.iso`.

### Option B: Linux/macOS + a Windows machine/VM for DISM

Requires: `wimlib-imagex`, `curl`, `unzip`, `7z`, and a real `genisoimage`/
`mkisofs` with UDF support (see DEVELOPMENT.md if `06-rebuild-iso.sh`
complains about this).

```
brew install wimlib p7zip cdrtools   # macOS/Homebrew
# or: sudo apt install wimtools p7zip-full genisoimage   (Debian/Ubuntu)
# or: sudo dnf install wimlib-utils p7zip genisoimage   (Fedora)

./scripts/02-get-iso.sh /path/to/your-clean-win11-arm64.iso
./scripts/03-fetch-drivers.sh
./scripts/04-extract-wims.sh
```

This produces `build/wim-work/handoff/` — copy that whole folder to a
Windows machine or VM (e.g. `scp -r build/wim-work/handoff/* winbox:C:/winarm/`).

On Windows (elevated PowerShell):

```powershell
cd C:\winarm
Set-ExecutionPolicy -Scope Process Bypass
.\05-inject-drivers.ps1
```

Copy the resulting `boot.wim` and `install.wim` back, into
`build/wim-work/injected/`, then:

```
./scripts/06-rebuild-iso.sh
```

Final ISO: `build/output/<original-name>_samsung-galaxybookgo.iso`. Write it
to USB with Rufus, `dd`, or Etcher, and install normally.

## Editions / licensing

Whatever edition(s) your source ISO has going in is what you get out —
driver injection and ISO rebuild never add, remove, or rename an edition.
Which one installs is determined by the product key you enter (your OEM
Home key should select Home automatically).

## Repo contents

Only scripts and documentation are committed — no Microsoft or Samsung
binaries. Everything is fetched fresh into a gitignored `build/` directory.
