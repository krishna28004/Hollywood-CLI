# Terminal restoration test status

**Status: Windows ConPTY partially verified; Linux and macOS PTY verified in CI; direct desktop host state inspection remains untested.** Platform adapters are in `src/Hollywood.Cli/Terminal/`.

Current code inspection shows that it saves input/output modes, enters the alternate screen, hides the cursor, and attempts best-effort restoration on disposal. Acquisition rollback calls the same disposal path, but that rollback has been inspected in code only. No direct desktop sentinel-screen or host restoration test has run.

| Case | Status | Evidence needed |
|---|---|---|
| Ordinary keys / Escape | Prior ConPTY verification; POSIX verified in CI | Ordinary keys keep the scene active. Escape exits cleanly; the POSIX harness also checks cursor-show restoration. |
| Ctrl+C | Pass in ConPTY | Sending ETX (`0x03`) caused the app's cancel path to exit with code 130 and restore cursor visibility. Direct Windows Terminal/Console Host input remains unverified. |
| Partial acquisition failure | Not tested | Inject failures after each console-mode/VT setup step and verify rollback. |
| Renderer write failure | Not tested | Inject a failing writer and verify original exception remains visible while restoration is attempted. |
| Repeated process launch/exit | Pass in ConPTY | Independent pseudoconsole sessions completed after Ctrl+C. Repeated `Dispose()` on the same lease is still not directly tested. |
| Forced process termination | Not guaranteed | Document host-dependent recovery; no watchdog or persistent recovery process is intended. |
| POSIX ordinary keys, Shift+Q/Escape, Ctrl+C/SIGTERM and restore | Pass in CI (four native POSIX runners) | The [cross-platform CI run](https://github.com/krishna28004/Hollywood-CLI/actions/runs/49002288471) at `66a0f23` passed the PTY integration step on Linux x64/ARM64 and macOS Intel/Apple Silicon. The harness checks clean exit status, Ctrl+C (130), SIGTERM (143), and cursor-show output; it does not verify a visible desktop sentinel screen. |

The cited CI run skipped the Windows ConPTY step, so the Windows results above refer to earlier verification. The ConPTY harness does not assert alternate-screen escape pairs because ConPTY processes those modes internally. A direct visible host test with a recognizable preexisting screen sentinel is still required.

Known concern: restoration errors are currently best effort and swallowed by `Dispose`; recording cleanup failures without masking the initiating failure remains a hardening task.
