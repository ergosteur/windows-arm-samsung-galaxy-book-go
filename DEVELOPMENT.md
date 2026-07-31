# Development notes

Background, rationale, and gotchas for anyone working on the scripts in
this repo. End-user usage is in [README.md](README.md).

## Why driver injection needs real Windows

`DISM /Add-Driver` doesn't just copy files — it parses each `.inf`, stages
it into the offline image's driver store
(`Windows\System32\DriverStore\FileRepository`), and writes matching PnP
registry entries so Windows actually loads the driver for that hardware ID.
There's no reliable open-source equivalent of that staging logic, so
`05-inject-drivers.ps1` always runs on real Windows (a VM is fine) — it's
the one step that can't be done from Linux/macOS.

`05-inject-drivers.ps1` loops over every image index in both `boot.wim`
(WinPE Setup + recovery — this is what fixes Setup's own keyboard/USB) and
`install.wim` (every edition), driven dynamically by `Dism /Get-WimInfo`
rather than assuming a fixed index count, so it works regardless of how
many editions the source ISO has.

## The two rebuild paths, and why they differ

`06-rebuild-iso.sh`/`06-rebuild-iso.ps1` both rebuild a bootable ISO from
staged content rather than patching the original ISO in place. That wasn't
the first approach: an earlier version of `06-rebuild-iso.sh` used
`xorriso -boot_image any replay` to reuse the original ISO's exact El
Torito boot catalog byte-for-byte. That preserves the original on-disc
layout, which turned out to be wrong: it can't reclaim space when the
injected WIMs are larger than the originals (they always are, since drivers
are being added), so it just appended the new data while leaving the old
data physically in the image — silently producing an ISO nearly double the
correct size (8.7GB instead of ~4.7GB).

The fix was a real rebuild from a staged copy of the ISO's contents:

- **Linux/macOS**: extract the ISO with `7z x`, overwrite
  `sources/boot.wim`/`install.wim`, rebuild with `genisoimage`.
- **Windows**: mount the ISO, `robocopy` its contents out, overwrite the two
  WIMs, rebuild with `oscdimg.exe`.

Both use a **single UEFI El Torito boot entry** (just
`efi/microsoft/boot/efisys.bin`), not the two-entry BIOS+EFI layout regular
x86/x64 Windows media uses — ARM64 Windows is UEFI-only. This isn't a
guess: it's read directly from UUP dump's own Linux converter script
(`convert.sh`), which branches on `$arch == "arm64"` to use exactly one
`-b` boot image. `oscdimg`'s `-bootdata:1#pEF,e,b<file>` mirrors that
exactly (and matches what Microsoft's own `copype.cmd` does for ARM64 WinPE
media).

Both rebuild scripts were verified end-to-end against real DISM-injected
WIMs (from a `winsrvwds` test run): matching ~4.7GB output, correct single
boot entry, correct edition preservation on both platforms.

## `genisoimage`/`mkisofs`: real tool vs. `xorriso` emulation

Some distros (Fedora, and anything built on it like Bazzite) symlink
`genisoimage`/`mkisofs` to `xorriso -as mkisofs`, an emulation layer that
silently lacks `-udf` support entirely (no error — the flag is just not
recognized as invalid, `-help` doesn't list it, and it fails at runtime with
`Unsupported option '--udf'`). UDF is required for Windows Setup media.

`06-rebuild-iso.sh` detects this: it checks candidate binaries for `-udf` in
their `-help` output before using them, preferring a real `cdrtools`
install (`brew install cdrtools`) over whatever's aliased on `PATH`, and
fails with an explicit message pointing at `cdrtools` if only the emulation
is found.

## Fetching `oscdimg.exe` without the ADK

`oscdimg.exe` is Microsoft's own ISO-authoring tool, normally only shipped
inside the multi-GB Windows ADK. `lib.ps1`'s `Get-Oscdimg` fetches it
directly from Microsoft's public symbol server instead, keyed by its known
PE hash:

```powershell
curl.exe -L -A "Microsoft-Symbol-Server/10.0.0.0" `
  https://msdl.microsoft.com/download/symbols/oscdimg.exe/688CABB065000/oscdimg.exe `
  -o oscdimg.exe
```

This is the genuine Microsoft binary (verified: `FileDescription` reads
"Microsoft CD/DVD Premastering Utility", correct size) — just retrieved
without installing the rest of the ADK. `Get-AuthenticodeSignature` reports
`NotSigned` for a binary fetched this way (the signature doesn't survive
this download path), which is expected and not a sign of tampering. Cached
under `build/tools/oscdimg.exe` after first fetch.

## PowerShell 5.1 gotchas

- **File encoding**: PS 5.1 reads `.ps1` files without a BOM using the
  system ANSI codepage, not UTF-8. Non-ASCII characters (em-dashes, smart
  quotes) silently corrupt into garbage bytes that can break string
  literals mid-parse with confusing errors pointing at the wrong line. Keep
  all `.ps1` files pure ASCII.
- **Wildcard matching**: `Get-ChildItem -Filter "*.inf" -Recurse` (without
  `-File`) also matches *directories* whose name contains `.inf` as a
  substring followed by more characters — e.g. this driver pack's
  `kbdhelper.inf_arm64_4565cb1b8919470e\` folders — due to a legacy
  short-filename wildcard fallback in the Win32 API. It silently doubled
  the reported driver count (120 real files counted as 240) until `-File`
  was added.

## Bash gotchas

- **`pipefail` + `grep -q`**: `echo "$var" | grep -q pattern` under
  `set -o pipefail` can fail intermittently with exit 141 even when `grep`
  finds a match — `grep -q` closes its input as soon as it matches,
  `echo` gets SIGPIPE writing to the now-closed pipe, and `pipefail`
  reports that as pipeline failure. Fixed throughout by using
  `grep -q pattern <<<"$var"` (herestring) instead of piping from `echo`.

## Edition preservation

Whatever editions are in `install.wim` going in are exactly what's in it
coming out — driver injection and ISO rebuild only ever add drivers, never
touch edition indices. `04-extract-wims.sh`/`.ps1` records the edition list
(via `wimlib-imagex info` / `Get-WindowsImage`) right after extraction into
`build/wim-work/source-editions.txt`. `06-rebuild-iso.sh`/`.ps1` re-reads
the edition list from the DISM-injected `install.wim` and diffs it against
that recorded list before building the final ISO, warning (and prompting
to confirm) if anything doesn't match — catches the case where the wrong
file got copied back from Windows, or DISM did something unexpected.

## Repo/build layout

`scripts/lib.sh` and `scripts/lib.ps1` define the shared directory layout
(`build/drivers`, `build/wim-work`, `build/output`, etc.) and a small state
file (`build/.clean-iso-path`) that `02-get-iso.*` writes and
`04-extract-wims.*`/`06-rebuild-iso.*` read, so the source ISO's original
filename (build number and all) can be preserved end-to-end without every
script needing to know or guess it.

Nothing under `build/` is committed (see `.gitignore`) — the Windows ISO
and Samsung driver pack are both fetched fresh from their respective
sources each run, not redistributed by this repo.
