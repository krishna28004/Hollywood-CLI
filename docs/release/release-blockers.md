# Release blockers

| Gate | Status | Evidence needed |
| --- | --- | --- |
| Source license | BLOCKED | Owner approves the license and confirms they can license the project files. Commit the approved LICENSE and NOTICE after checking asset provenance and copyright holders. |
| Security | CONDITIONAL | Pattern audit is a first pass. Review asset provenance, embedded .NET and Inno notices, and selected runtime patch before distribution. |
| Windows trusted installer | BLOCKED | Use an approved publisher signing identity with [sign-installer.ps1](../../packaging/windows/sign-installer.ps1), then qualify the signed binary. |
| Windows normal terminal and reboot | CONDITIONAL | Native ARM64 CI covers setup and rollback. On each architecture, validate Windows Terminal on a clean standard-user account, then perform real sign-out and reboot. |
| Linux desktop installation | CONDITIONAL | Native CI PTY and extracted archive tests cover the Ubuntu runner. Check a clean supported desktop login shell, persistent command lookup, and at least one supported emulator. |
| macOS trusted install | BLOCKED | Use the [notarization script](../../packaging/macos/notarize.sh) with an approved Developer ID identity and notarytool profile on a native Mac. Verify Gatekeeper on a clean downloaded disk image and test Terminal.app on both architectures. |
| Public assets | BLOCKED | Finish license, platform qualification and explicit publication approval for the reviewed draft. |

## Clean desktop checks

Use the following checks on the exact signed files intended for public download.

- **Windows:** Use a clean standard-user account. Verify the setup hash, install it, open Windows Terminal from Start, and check `Get-Command hollywood` and `hollywood --version`. Launch `hollywood` and confirm the display works and exits cleanly. Record `(Get-CimInstance Win32_OperatingSystem).LastBootUpTime` before and after a real restart, and repeat the launch in a new terminal. Uninstall through Settings and check that the command is gone.
- **Linux:** On each distribution you plan to list, use a clean non-root account. Verify and extract the archive. Run `./install.sh`, or `./install.sh --setup-path` if Bash or Zsh needs a user command directory. In a new terminal, use `command -v hollywood` and launch `hollywood` from a different directory. Uninstall, then check that prior shell settings and commands still work.
- **macOS:** Download the signed disk image on each supported architecture through the same route users will use. Open it with Gatekeeper active, run the supplied installer from Terminal.app, then check `command -v hollywood` and launch from a fresh terminal. Record the disk image hash and any system prompt. Uninstall and verify that the shell settings are preserved.

## Choosing the project license

Apache-2.0 is a permissive option with explicit patent terms and notice obligations. MIT is shorter and has a simpler attribution model. A reciprocal license would change the terms for downstream modifications and redistribution. The recommended starting point is Apache-2.0 for original project material the owner has rights to license.

The application has no third-party NuGet package references in the current project files. It bundles a Microsoft .NET runtime and the Windows installer uses Inno Setup, which have their own terms and notices. The original Linux Hollywood project is credited as inspiration. A review of source and design image provenance must rule out copied material requiring additional terms before an owner approves the proposal.

Use the [Apache Software Foundation text](https://www.apache.org/licenses/LICENSE-2.0.txt) for the root LICENSE if approved. The proposed NOTICE identifies the owner’s copyright line, original Hollywood inspiration, the bundled .NET terms, and the Inno Setup engine. Confirm the copyright line and notice scope before adoption.
