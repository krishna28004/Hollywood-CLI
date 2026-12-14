# Release blockers

| Gate | Status | Evidence needed |
| --- | --- | --- |
| Source license | COMPLETE | The owner approved Apache-2.0 for project files they have rights to license. Root LICENSE and NOTICE record the license, attribution, and third-party distribution notes. Third-party materials remain under their own terms. |
| Security | CONDITIONAL | Pattern audit is a first pass. Review asset provenance, embedded .NET and Inno notices, and selected runtime patch before distribution. |
| Windows trusted installer | BLOCKED | Use an approved publisher signing identity with [sign-installer.ps1](../../packaging/windows/sign-installer.ps1), then qualify the signed binary. |
| Windows normal terminal and reboot | CONDITIONAL | Native ARM64 CI covers setup and rollback. On each architecture, validate Windows Terminal on a clean standard-user account, then perform real sign-out and reboot. |
| Linux desktop installation | CONDITIONAL | Native CI PTY and extracted archive tests cover the Ubuntu runner. Check a clean supported desktop login shell, persistent command lookup, and at least one supported emulator. |
| macOS trusted install | BLOCKED | Use the [notarization script](../../packaging/macos/notarize.sh) with an approved Developer ID identity and notarytool profile on a native Mac. Verify Gatekeeper on a clean downloaded disk image and test Terminal.app on both architectures. |
| Public assets | BLOCKED | Complete the remaining distribution checks, including third-party notices and asset provenance, and the platform checks above. Obtain explicit publication approval for the reviewed draft. |

## Clean desktop checks

Use the following checks on the exact signed files intended for public download.

- **Windows:** Use a clean standard-user account. Verify the setup hash, install it, open Windows Terminal from Start, and check `Get-Command hollywood` and `hollywood --version`. Launch `hollywood` and confirm the display works and exits cleanly. Record `(Get-CimInstance Win32_OperatingSystem).LastBootUpTime` before and after a real restart, and repeat the launch in a new terminal. Uninstall through Settings and check that the command is gone.
- **Linux:** On each distribution you plan to list, use a clean non-root account. Verify and extract the archive. Run `./install.sh`, or `./install.sh --setup-path` if Bash or Zsh needs a user command directory. In a new terminal, use `command -v hollywood` and launch `hollywood` from a different directory. Uninstall, then check that prior shell settings and commands still work.
- **macOS:** Download the signed disk image on each supported architecture through the same route users will use. Open it with Gatekeeper active, run the supplied installer from Terminal.app, then check `command -v hollywood` and launch from a fresh terminal. Record the disk image hash and any system prompt. Uninstall and verify that the shell settings are preserved.

## License scope

The root [LICENSE](../../LICENSE) applies Apache-2.0 to Hollywood CLI project material the owner has rights to license. [NOTICE](../../NOTICE) credits the original Hollywood utility as inspiration and points to separate third-party notices included in binary distributions. The original project and other third-party materials retain their own copyright and license terms; the root license does not relicense them.
