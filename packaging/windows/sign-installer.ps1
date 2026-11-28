[CmdletBinding()]
param(
    [Parameter(Mandatory)] [string] $SetupPath,
    [Parameter(Mandatory)] [string] $OutputDirectory,
    [Parameter(Mandatory)] [string] $SignToolPath,
    [Parameter(Mandatory)] [ValidatePattern('^[a-fA-F0-9]{40}$')] [string] $CertificateThumbprint,
    [Parameter(Mandatory)] [ValidatePattern('^[a-f0-9]{40}$')] [string] $ExpectedCommit,
    [Parameter(Mandatory)] [uri] $TimestampUrl
)

$ErrorActionPreference = 'Stop'
if ($TimestampUrl.Scheme -ne 'https' -or $TimestampUrl.UserInfo) {
    throw 'Use an HTTPS RFC 3161 timestamp endpoint from the signing provider.'
}

$setup = Get-Item -LiteralPath $SetupPath
if ($setup.PSIsContainer -or $setup.Extension -ne '.exe') { throw 'SetupPath must be an installer executable.' }
$metadataPath = Join-Path $setup.DirectoryName 'artifact-metadata.json'
$metadata = Get-Content -LiteralPath $metadataPath -Raw | ConvertFrom-Json
$inputHash = (Get-FileHash -LiteralPath $setup.FullName -Algorithm SHA256).Hash.ToLowerInvariant()
if ($metadata.sourceCommit -cne $ExpectedCommit -or $metadata.sha256 -cne $inputHash -or
    $metadata.appLicenseDeclared -ne $true) {
    throw 'Expected an unchanged installer from the approved, licensed source commit.'
}

$signTool = (Get-Item -LiteralPath $SignToolPath).FullName
$certificate = Get-Item -LiteralPath "Cert:\CurrentUser\My\$CertificateThumbprint" -ErrorAction SilentlyContinue
if (-not $certificate -or -not $certificate.HasPrivateKey) {
    throw 'The approved code signing certificate and its private key must be available to this Windows account.'
}

$output = [IO.Path]::GetFullPath($OutputDirectory)
if (Test-Path -LiteralPath $output) { throw 'Choose a new output directory for the signed installer.' }
[IO.Directory]::CreateDirectory($output) | Out-Null
$name = 'Hollywood-Setup-x64-arm64.exe'
$signed = Join-Path $output $name
$manifest = Join-Path $output 'SHA256SUMS.txt'
$record = Join-Path $output 'artifact-metadata.json'
try {
    Copy-Item -LiteralPath $setup.FullName -Destination $signed
    & $signTool sign /fd SHA256 /sha1 $CertificateThumbprint /tr $TimestampUrl.AbsoluteUri /td SHA256 $signed
    if ($LASTEXITCODE -ne 0) { throw "Installer signing failed with exit code $LASTEXITCODE." }

    & $signTool verify /pa /tw $signed
    if ($LASTEXITCODE -ne 0) { throw "Installer signature verification failed with exit code $LASTEXITCODE." }
    $signature = Get-AuthenticodeSignature -LiteralPath $signed
    if ($signature.Status -ne 'Valid' -or -not $signature.TimeStamperCertificate -or
        $signature.SignerCertificate.Thumbprint -ne $CertificateThumbprint) {
        throw 'The installer must have a trusted, timestamped signature from the selected certificate.'
    }

    $hash = (Get-FileHash -LiteralPath $signed -Algorithm SHA256).Hash.ToLowerInvariant()
    $metadata | Add-Member NoteProperty unsignedSha256 $inputHash -Force
    $metadata | Add-Member NoteProperty signerThumbprint $signature.SignerCertificate.Thumbprint -Force
    $metadata.sha256 = $hash
    $metadata.installerSignatureStatus = 'Valid'
    [IO.File]::WriteAllText($manifest, "$hash  $name" + [char]10, [Text.Encoding]::ASCII)
    $metadata | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $record -Encoding utf8
    Write-Host "Signed setup: $signed"
} catch {
    foreach ($file in @($signed, $manifest, $record)) {
        Remove-Item -LiteralPath $file -Force -ErrorAction SilentlyContinue
    }
    throw
}
