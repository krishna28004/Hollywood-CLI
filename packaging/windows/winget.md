# WinGet release checklist

After the package is listed, a Windows user runs:

```powershell
winget install --id Krishna28004.HollywoodCLI --exact --source winget
```

Open a new terminal once and type `hollywood`. Setup adds its command directory to the current user's persistent PATH. The installer includes both x64 and ARM64 builds and chooses the native payload. If the machine already has another `hollywood` command, use `hollywood-cli` as reported by setup.

## Maintain the package

1. Run the release rehearsal on the exact candidate commit. Sign and timestamp its installer with `sign-installer.ps1`, then qualify those signed bytes using the [clean desktop checks](../../docs/release/release-blockers.md). Use the same version for the installer, release tag, and WinGet package.
2. Generate the manifests on a Windows machine with WinGet. Use the signed setup next to the metadata produced by the signing script. Get the full commit SHA and the unsigned setup's SHA-256 from the successful release rehearsal. The script validates the manifests and stages the matching signed setup and checksum for review.

   ```powershell
   ./packaging/windows/New-WinGetManifest.ps1 -SetupPath $signedSetup -Version $version `
       -ExpectedCommit $candidateSha -ExpectedUnsignedSha256 $unsignedSetupSha256 `
       -OutputDirectory ./artifacts/winget
   ```

3. Attach the staged files to the GitHub Release draft for the exact tested commit and tag. If the draft already contains other platform assets, preserve them and merge the checksum entries into its `SHA256SUMS.txt`. Update the notes to identify the signed setup. The automated preview draft uses a different name for its unsigned setup. Once the reviewed release is approved and published, download the final `Hollywood-Setup-x64-arm64.exe` asset and compare its SHA-256 with the installer manifest. Retain the same bytes at that URL for existing clients.
4. Test the generated manifests in a disposable Windows environment with Microsoft’s [Windows Sandbox workflow](https://learn.microsoft.com/en-us/windows/package-manager/package/repository). Verify install and upgrade plus `Get-Command hollywood` and `hollywood --version` in a fresh terminal from another directory. Run the interactive UI, quit, and repeat command discovery after a reboot in a persistent VM. Check uninstall and a machine with a preexisting `hollywood` command. Repeat native install checks on ARM64.
5. Submit the generated `manifests/` tree to [microsoft/winget-pkgs](https://github.com/microsoft/winget-pkgs) and resolve any validation or review issues. After the package appears in the public catalog, test the command above without a local manifest on a clean Windows account. Put it in the README Quick start once it works from the public source.

Catalog verification on a clean machine uses `winget show --id Krishna28004.HollywoodCLI --exact --source winget` before installation. Future versions can use `winget upgrade --id Krishna28004.HollywoodCLI --exact --source winget` and removal uses `winget uninstall --id Krishna28004.HollywoodCLI --exact`.
