# Hollywood CLI

Hollywood turns your terminal into an animated control room. Code scrolls, a radar sweeps, and simulated network traffic, system metrics, and logs update around it. Typing makes the display busier, and it settles back down when you stop.

The activity on screen is simulated. Hollywood stays offline and never stores what you type.

![Design concept for the Hollywood CLI dashboard](docs/design/hollywood-master-120x30.png)

*Dashboard design concept.* For a view of the actual output, see the [terminal snapshot](docs/design/actual-120x30-snapshot.txt).

## Quick start

Hollywood is currently a development preview. You can run it from source today. Packaged builds are being tested, and official downloads will appear on [GitHub Releases](https://github.com/krishna28004/Hollywood-CLI/releases).

Install Git and the [.NET 10 SDK](https://dotnet.microsoft.com/download/dotnet/10.0), then run these commands in PowerShell, a Linux terminal, or macOS Terminal:

```sh
git clone https://github.com/krishna28004/Hollywood-CLI.git
cd Hollywood-CLI
dotnet run --project src/Hollywood.Cli
```

If you use **Git Bash on Windows**, run the last command with `winpty`:

```bash
winpty dotnet run --project src/Hollywood.Cli
```

Press **Shift+Q** or **Esc** to exit either scene. Plain `q` keeps the animation running.

If you already have an installer build, open a new terminal after setup and enter `hollywood`. Use `hollywood-cli` if setup reports a command name conflict. See the [installation guide](docs/installation.md) for portable builds, upgrades, and uninstall instructions.

## Keyboard controls

| Key | Action |
| --- | --- |
| `Shift+Q` or `Esc` | Quit |
| `Ctrl+C` | Stop and restore the terminal |
| `Shift+Space` or `F8` | Pause or resume |
| `T` | Switch themes (dashboard only) |
| `Shift+L` | Switch layouts (dashboard only) |
| Other keys | Increase the activity on screen |

## Make it yours

If setup reports that it registered `rain`, use that command to fill the terminal with falling green characters. If setup reports a name conflict, run the command it selected with `--cmatrix`: either `hollywood --cmatrix` or `hollywood-cli --cmatrix`. Do not run an existing, unrelated `rain` or `hollywood` command. Press **Shift+Q** to quit. When running from source, use `dotnet run --project src/Hollywood.Cli -- --cmatrix`.

Use **F8** to pause if your terminal sends Shift+Space as ordinary Space.

Choose from five themes: Classic, Cyberpunk, SOC, Matrix, and Retro. Use `focus` for a smaller view or `dense` for more panels.

```sh
hollywood --theme matrix --layout dense
hollywood --layout focus --reduced-motion
hollywood --keyboard-reactive off
hollywood --snapshot --theme retro --seed 12345
```

A snapshot prints a frame as plain text. For all available options, run `hollywood --help`. When running from source, replace `hollywood` in the examples with `dotnet run --project src/Hollywood.Cli --`. In Git Bash on Windows, use the `winpty` prefix for interactive commands.

### Save your defaults

Use the [sample configuration](examples/config.json) as a starting point for your preferred theme, layout, speed, and effects. Run `hollywood config path` to find where to save it and `hollywood config validate` to check it. Hollywood reads your settings at launch.

## Platform testing

| Platform | What we’ve tested |
| --- | --- |
| **Windows x64** | Standard-user setup, command lookup in PowerShell, CMD, and Git Bash, upgrades, rollback, uninstall, and interactive ConPTY tests. |
| **Windows ARM64** | Setup, upgrade, rollback, uninstall, and interactive ConPTY tests on a native CI runner. Standard-user desktop and reboot checks are pending. |
| **Linux x64 and ARM64** | Archive installation and interactive PTY tests on Ubuntu 22.04. |
| **macOS Intel and Apple Silicon** | Archive installation and interactive PTY tests on native runners. Signing, notarization, and Gatekeeper checks are pending. |

For the test runs, checksums, and remaining desktop checks, see the [release progress](docs/release/public-release-progress.md).

## Troubleshooting

- **Hollywood reports a configuration error.** Use `hollywood --no-config` to start with defaults without changing your saved settings. Run `hollywood config path` to find your file, then `hollywood config validate` to check it before restarting normally.
- **`hollywood` isn’t found after setup.** Close the terminal app and reopen it. If setup reported a name conflict, enter `hollywood-cli`.
- **The panels don’t fit.** Enlarge the terminal or use `--layout focus`.
- **Hollywood needs an interactive terminal.** Launch it in a terminal window. To send the output to a file, add `--snapshot`.

## Development

Build the solution and run the shared regression harness from the repository root:

```sh
dotnet build Hollywood.sln -c Release
dotnet tests/Hollywood.UnitTests/bin/Release/net10.0/Hollywood.UnitTests.dll
```

See [CONTRIBUTING.md](CONTRIBUTING.md) for more on the project and its terminal tests.

## License and credits

Hollywood CLI is licensed under the [Apache License, Version 2.0](LICENSE). It is an independent project inspired by [Dustin Kirkland’s Hollywood](https://github.com/dustinkirkland/hollywood). See [NOTICE](NOTICE) for attribution and distribution notes. Candidate archives include the notices for the .NET runtime they bundle; the Windows setup also includes the Inno Setup notice.
