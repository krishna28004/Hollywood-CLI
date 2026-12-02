[CmdletBinding()]
param(
    [Parameter(Mandatory)] [string] $SetupPath,
    [Parameter(Mandatory)] [ValidatePattern('^[0-9]+\.[0-9]+\.[0-9]+(-beta\.[1-9][0-9]*)?$')] [string] $Version,
    [Parameter(Mandatory)] [ValidatePattern('^[a-f0-9]{40}$')] [string] $ExpectedCommit,
    [Parameter(Mandatory)] [ValidatePattern('^[a-fA-F0-9]{64}$')] [string] $ExpectedUnsignedSha256,
    [Parameter(Mandatory)] [string] $OutputDirectory
)

$ErrorActionPreference = 'Stop'
$setupName = 'Hollywood-Setup-x64-arm64.exe'
$setup = Get-Item -LiteralPath $SetupPath
if ($setup.PSIsContainer -or $setup.Name -cne $setupName) {
    throw "Use the signed release asset named $setupName."
}

$metadataPath = Join-Path $setup.DirectoryName 'artifact-metadata.json'
$metadata = Get-Content -LiteralPath $metadataPath -Raw | ConvertFrom-Json
$hash = (Get-FileHash -LiteralPath $setup.FullName -Algorithm SHA256).Hash
if ($metadata.version -cne $Version -or $metadata.sourceCommit -cne $ExpectedCommit -or
    $metadata.sha256 -ine $hash -or $metadata.appLicenseDeclared -ne $true -or
    $metadata.unsignedSha256 -ine $ExpectedUnsignedSha256 -or
    $metadata.installerSignatureStatus -cne 'Valid' -or
    (($metadata.architectures | Sort-Object) -join ',') -cne 'win-arm64,win-x64') {
    throw 'The installer metadata does not match the reviewed release version, source, or file.'
}

$signature = Get-AuthenticodeSignature -LiteralPath $setup.FullName
if ($signature.Status -ne 'Valid' -or -not $signature.TimeStamperCertificate -or
    $signature.SignerCertificate.Thumbprint -ine $metadata.signerThumbprint) {
    throw 'The installer must have a trusted, timestamped signature matching its release metadata.'
}

$id = 'Krishna28004.HollywoodCLI'
$repo = 'https://github.com/krishna28004/Hollywood-CLI'
$url = "$repo/releases/download/v$Version/$setupName"
$productCode = '{C6B24AA2-1A28-4F6C-9C4E-4C2DB93D18D5}_is1'
$schema = 'https://aka.ms/winget-manifest'
$schemaVersion = '1.9.0'
$common = "PackageIdentifier: $id`nPackageVersion: '$Version'"
$target = Join-Path $OutputDirectory "manifests/k/Krishna28004/HollywoodCLI/$Version"
$releaseTarget = Join-Path $OutputDirectory "release/v$Version"

if ((Test-Path -LiteralPath $target) -or (Test-Path -LiteralPath $releaseTarget)) {
    throw "Choose a new output directory. Version $Version already exists."
}
$directory = [IO.Directory]::CreateDirectory($ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($target))
$files = [ordered]@{
    "$id.yaml" = @"
# yaml-language-server: `$schema=$schema.version.$schemaVersion.schema.json
$common
DefaultLocale: en-US
ManifestType: version
ManifestVersion: $schemaVersion
"@
    "$id.installer.yaml" = @"
# yaml-language-server: `$schema=$schema.installer.$schemaVersion.schema.json
$common
MinimumOSVersion: 10.0.19045.0
InstallerType: inno
Scope: user
ProductCode: '$productCode'
AppsAndFeaturesEntries:
  - DisplayName: Hollywood CLI
    Publisher: Hollywood CLI contributors
    ProductCode: '$productCode'
Commands:
  - hollywood
  - hollywood-cli
  - krishna
Installers:
  - Architecture: x64
    InstallerUrl: $url
    InstallerSha256: $hash
  - Architecture: arm64
    InstallerUrl: $url
    InstallerSha256: $hash
ManifestType: installer
ManifestVersion: $schemaVersion
"@
    "$id.locale.en-US.yaml" = @"
# yaml-language-server: `$schema=$schema.defaultLocale.$schemaVersion.schema.json
$common
PackageLocale: en-US
Publisher: Hollywood CLI contributors
PublisherUrl: $repo
PublisherSupportUrl: $repo/issues
PackageName: Hollywood CLI
PackageUrl: $repo
License: Apache-2.0
LicenseUrl: $repo/blob/v$Version/LICENSE
ShortDescription: An animated terminal dashboard with simulated logs, code, and radar.
Moniker: hollywood-cli
ManifestType: defaultLocale
ManifestVersion: $schemaVersion
"@
}
foreach ($file in $files.GetEnumerator()) {
    $contents = ($file.Value -replace "`r`n", "`n") + "`n"
    [IO.File]::WriteAllText((Join-Path $directory.FullName $file.Key), $contents, [Text.UTF8Encoding]::new($false))
}

& winget validate --manifest $directory.FullName
if ($LASTEXITCODE -ne 0) { throw "WinGet validation failed. Manifests are at $($directory.FullName)." }

$release = [IO.Directory]::CreateDirectory($ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($releaseTarget))
$releaseSetup = Join-Path $release.FullName $setupName
[IO.File]::Copy($setup.FullName, $releaseSetup)
if ((Get-FileHash -LiteralPath $releaseSetup -Algorithm SHA256).Hash -ine $hash) {
    Remove-Item -LiteralPath $releaseSetup
    throw 'The copied setup does not match the signed file.'
}
[IO.File]::WriteAllText((Join-Path $release.FullName 'SHA256SUMS.txt'),
    "$($hash.ToLowerInvariant())  $setupName`n", [Text.Encoding]::ASCII)
Write-Host "Validated manifests: $($directory.FullName)"
Write-Host "Windows release assets: $($release.FullName)"
