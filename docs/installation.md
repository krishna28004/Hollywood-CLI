# Installation

## Availability

Hollywood CLI has no public release or package-manager listing yet. This guide covers release candidate testing. Use an artifact from a run you trust and compare its SHA-256 with the corresponding manifest before extracting or running it. Local and CI Windows builds are unsigned. macOS CI artifacts are development builds pending signing and notarization.

### Verify a candidate download

From the download directory, calculate the SHA-256 of the exact file you received. Compare it with the matching filename in the trusted candidate's accompanying `SHA256SUMS.txt` or per-file `.sha256` manifest. Examples (replace the filename with your downloaded asset):

- PowerShell: `Get-FileHash -LiteralPath .\Hollywood-Setup.exe -Algorithm SHA256`
- Linux: `sha256sum hollywood-linux-x64.tar.gz`
- macOS: `shasum -a 256 hollywood-osx-arm64.tar.gz`

If the hashes differ or the trusted manifest is missing, do not extract or run the file. A matching hash verifies the bytes against that manifest; it does not authenticate an unsigned candidate.

## Windows setup

The planned Windows quick start is `winget install --id Krishna28004.HollywoodCLI --exact --source winget`. That command becomes available once Microsoft accepts the package into the WinGet catalog. After installation, reopen your terminal once and type `hollywood` from any directory. WinGet and the installer handle the download and persistent user PATH registration. See the [WinGet release checklist](../packaging/windows/winget.md) for status.

1. Open the verified `Hollywood-Setup.exe` candidate. The same setup contains x64 and ARM64 payloads and selects the appropriate one.
2. Keep the default per-user location or choose a directory you own. Setup registers the command and keeps settings on upgrade.
3. Open a new PowerShell, CMD, or Git Bash window and type `hollywood`. Setup displays `hollywood-cli` if it detects a collision.

To repair or upgrade, run the new setup. To remove it, use **Settings → Apps → Installed apps**. Hollywood settings are preserved.

For portable use, extract the matching `hollywood-win-x64.zip` or `hollywood-win-arm64.zip` and run `./hollywood.exe` in PowerShell from that folder. For development setup builds, run `./packaging/windows/build-installer.ps1` from the repository. Its output is in `artifacts/installer/releases/windows/`.

## Linux and macOS archives

1. Download the candidate for your OS and CPU and verify its checksum against the manifest. On macOS, use the development archive only in a test environment authorized to evaluate it.
2. Extract the archive. Open a terminal in the extracted directory and run `./install.sh`.
3. Open a new terminal and type `hollywood`, or `hollywood-cli` if the installer reported a collision.

If neither `~/.local/bin` nor `~/bin` is already on PATH, run `./install.sh --setup-path` in place of step 2. This adds `~/.local/bin` to the standard Bash or Zsh startup files. Open a new terminal afterward. For other shells or custom startup file locations, use the shell’s PATH settings or run `./hollywood` directly from the extracted directory.

Rerun the installer from a newer archive to upgrade. The installer reuses the command directory from the original installation. If you installed into `~/bin` and it is no longer on PATH, add that directory back to PATH before upgrading; `--setup-path` does not migrate an existing `~/bin` installation to `~/.local/bin`. To uninstall, run `~/.local/share/hollywood-cli/uninstall.sh --uninstall`. It removes the launch command and any PATH entry added to your shell startup files while preserving your other settings.

The Linux runtime targets glibc. CI exercises Ubuntu 22.04 x64 and ARM64 and does not qualify older glibc versions, Alpine, or other distributions. macOS candidates target Intel and Apple Silicon separately. Signed and notarized macOS downloads and real Gatekeeper tests are still pending.

## Configuration

Uninstallers preserve settings. Run `hollywood config path` for the default configuration path. The defaults are `%LOCALAPPDATA%\Hollywood\config.json` (Windows), `$XDG_CONFIG_HOME/hollywood/config.json` when `XDG_CONFIG_HOME` is an absolute path, otherwise `~/.config/hollywood/config.json` (Linux), and `~/Library/Application Support/Hollywood/config.json` (macOS).

The path command only prints a location. It does not create the directory or file. If no configuration exists yet, create the parent directory if needed, then copy [the sample configuration](../examples/config.json) to the printed file path before editing it. Do not overwrite an existing configuration. Use strict JSON: property names are case-sensitive, unknown or duplicate keys are rejected, and comments and trailing commas are not accepted. The maximum configuration size is 64 KiB.

To safely try a new configuration before replacing your saved defaults, create a separate `candidate.json` file, for example by copying `examples/config.json` from the source checkout. Validate it, then preview a plain-text frame:

```sh
hollywood config validate candidate.json
hollywood --config candidate.json --snapshot
```

`--config` selects that file for the current run and does not replace the default file. `hollywood config show candidate.json` displays built-in defaults if that file is missing; `hollywood config validate candidate.json` instead fails when the file is missing or invalid. Use validation to confirm that your candidate actually exists and is valid.
