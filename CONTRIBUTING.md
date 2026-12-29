# Contributing

## Local checks

Install the .NET 10 SDK, then run:

```powershell
dotnet build Hollywood.sln -c Release
dotnet run --project tests/Hollywood.UnitTests -c Release
dotnet run --project src/Hollywood.Cli -c Release -- --help
dotnet run --project src/Hollywood.Cli -c Release -- config validate examples/config.json
```

For a reproducible plain-text rendering report, run a fixed-seed snapshot without your local configuration:

```powershell
dotnet run --project src/Hollywood.Cli -c Release -- --snapshot --no-config --seed 12345
```

The snapshot uses a fixed 120x30 canvas and ignores saved settings for this run. Attach the output when reporting a rendering problem; for interactive layout problems, also report your terminal dimensions.

Changes to interactive behavior should include a regression check and state the terminal host used. Snapshot output is not proof of interactive host compatibility. Keep simulated modules offline and read-only; do not add real network activity or access private user data.

## Pull requests

Describe the change, exact verification commands and results, platform/host tested, and any remaining gaps. Never include local configuration, credentials, build output, or private research files.
