# Public release progress

The first candidate version is **0.2.0-beta.1**. The existing application version is 0.2.0. Candidate packaging stamps the requested beta version into the executable.

| Milestone | Evidence |
| --- | --- |
| R1 · Audit | At the initial audit, the public repository had no original release tags or assets and no project license. The historical Git scan reports matching blob IDs and rules without emitting candidate secret values. |
| R2 · Build fixes | Runtime notices come from the restored runtime pack. Archives carry the source SHA, package version, runtime version, file hashes and a CycloneDX runtime inventory. |
| R3 · Windows | One architecture-selecting Inno Setup installer. The lifecycle harness covers standard-user install, PowerShell/CMD/Git Bash lookup, repair, upgrade, failed upgrade, collision handling and uninstall when all lanes are enabled. |
| R4 · Linux/macOS | Both archive types contain a local installer and an uninstall command. The CI harness uses isolated homes, fresh shells, and a PATH with no SDK or Git. |
| R5 · Portable packaging | The package check verifies each executable’s architecture, extracts the archive, checks file hashes and launches the extracted executable with an empty PATH. |
| R6 · Automation | The release workflow records the source SHA, runs the shared six-lane matrix, and checks the resulting artifact hashes. Creating a private draft uses a separate protected job. |
| R7–R8 · Clean-user validation | Hosted test and actual desktop or reboot results are distinct. See the [release blockers](release-blockers.md). |
| R9 · Docs | The README labels its design concept, and the installation guide documents preview, portable and local installation routes. |
| R10–R11 · Release | Apache-2.0 is approved and recorded in the root LICENSE and NOTICE. Public release authorization and remaining platform qualification are still pending. |

The [baseline automated run](https://github.com/krishna28004/Hollywood-CLI/actions/runs/45993687298) passed all six lanes on commit e056118. The release workflow rebuilds on the candidate commit and checks the exact candidate outputs.

## Defects found during qualification

- macOS represented the same home directory through different path aliases. The installer now checks resolved directory identity and has an alias regression case.
- macOS BSD utilities rejected GNU-style option separators. The installer now uses portable arguments with absolute filesystem paths.
- The Windows launcher check had prepended the installation directory. Child shell tests now reconstruct PATH from the machine and user registry values in Windows order.
- Windows uninstall after an upgrade could leave two generated launchers. Cleanup now checks the full launcher template against the version in the launcher, and the lifecycle verifies that both files are removed.
- Windows-generated archive checksums used CRLF, so GNU checksum verification treated the trailing carriage return as part of the archive name. Checksum files now use LF on every platform.

## Local Windows results

- Windows 10 x64 with a standard user token passed the default install location, a path containing spaces and Unicode, and the command collision case. Fresh PowerShell 5.1, PowerShell 7, CMD and Git Bash child processes resolved and ran the installed command from another directory using the persistent PATH values.
- Repeat installation, repair, a successful versioned upgrade, rejection of a deliberately broken upgrade, and uninstall passed. Uninstall preserved the unrelated command, user configuration and unrelated PATH values. The post-upgrade test now also verifies removal of both generated launchers.
- The packaged x64 app ran directly with an empty PATH. The local ConPTY harness observed animation, keyboard response, pause and resume, resize, Q, Escape, Ctrl+C, and cursor restoration.
- Actual Windows Terminal desktop interaction, reboot and sign-out remain unverified. The cleanup fixture and the normal compressed setup have separate build outputs.

## Candidate verification

The [0.2.0-beta.1 release rehearsal](https://github.com/krishna28004/Hollywood-CLI/actions/runs/46233226025) passed on the licensed source commit `d105d82f5f3b8262b8ec0f71963f97661e017b9f`. All six native jobs passed the build, regression harness, terminal integration checks, package extraction, architecture checks and standalone launch. The Windows setup/rollback lane and final asset verification also passed. The separate [cross-platform CI run](https://github.com/krishna28004/Hollywood-CLI/actions/runs/46233226026) passed on the same commit. No release draft was created.

Linux x64 and ARM64 and macOS Intel and Apple Silicon passed installation into isolated homes, fresh-shell command lookup, a rejected replacement, interactive PTY checks and uninstall. The tests covered opt-in PATH setup for Bash on all four runners and Zsh on the Mac runners. They verified that uninstall preserves unrelated shell profile edits.

Windows x64 and ARM64 passed hosted installer lifecycle checks using the same setup binary. The ARM64 job verified the installed payload architecture, repair, failed-upgrade rollback, and a command collision. Hosted installer results are separate from the local x64 standard-user evidence.

These hashes identify the workflow's engineering artifacts. Rebuilding from different inputs, approving a license, or signing changes the hashes.

| Asset | SHA-256 |
| --- | --- |
| `Hollywood-Setup.exe` | `5b6857078cb1813ff7905f27ddbc8b6a541c886e183227c9ee1e035c9bd86592` |
| `hollywood-linux-arm64.tar.gz` | `5d1138a4811a27334276691475aa4b54284d96ad6d37ea7e902c51481c384c85` |
| `hollywood-linux-x64.tar.gz` | `fe43298b415787dfe03922a77eac3aeadf7d438fe7c9aa12659b37bf81a91d66` |
| `hollywood-osx-arm64.tar.gz` | `ea260d13817e99b382c00b4bd221352c12d695115d2226ff3607d226fbe0f996` |
| `hollywood-osx-x64.tar.gz` | `0d461d633e84139912235751cab69e57ca57a45244f9146b623b9ad0965cf64b` |
| `hollywood-win-arm64.zip` | `84726ce249771f554130e825bb117827d872edc3c726665799b02490d3a2d8f2` |
| `hollywood-win-x64.zip` | `58659f02e2d23d8073547ff1d97712a081fa83a99e43940390936dc5ebcde3b6` |

**Public beta status: NOT READY.** Public release authorization and the remaining platform qualification are tracked in the [blocker list](release-blockers.md). No GitHub Release draft or release was created.

## Running a candidate

The **Release candidate** workflow runs a rehearsal on changes to its workflow file on main. A maintainer can also run it on main from the Actions page with the full commit SHA and beta version. Leave **Create a release draft** unchecked during qualification.

For a draft, configure the **release-draft** environment with required reviewers, no self approval, and deployments from main only. In that environment, set **APPROVED_RELEASE_SHA** to the reviewed commit, **APPROVED_LICENSE_SHA256** to the exact LICENSE file hash, and **QUALIFIED_PREVIEW_ASSETS** to the space-separated list of documented, qualified assets. Run the workflow with the draft switch and verify the draft’s assets and tested commit. Publish from GitHub after the owner explicitly authorizes that draft.

The Windows setup candidate is named `Hollywood-Setup.exe` in engineering outputs and `Hollywood-Setup-unsigned-preview.exe` in an automated preview draft. The versioned Windows asset used by WinGet is `Hollywood-Setup-x64-arm64.exe`, produced by signing the tested candidate. See the [WinGet release checklist](../../packaging/windows/winget.md). The optional macOS signing script in packaging/macos uses a Developer ID Application certificate and an existing notarytool keychain profile. It produces a stapled disk image for separate Gatekeeper and desktop installation qualification.
