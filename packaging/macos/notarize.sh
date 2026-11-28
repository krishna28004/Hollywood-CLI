#!/bin/bash
# Build a stapled DMG around the approved macOS candidate on a native Mac.
set -euo pipefail

if [[ $# != 3 || $(uname -s) != Darwin ]]; then
    echo "Usage on macOS: $0 CANDIDATE_TARBALL EXPECTED_SHA256 ABSOLUTE_OUTPUT_DMG" >&2
    exit 2
fi
: "${HOLLYWOOD_DEVELOPER_ID:?Set the approved Developer ID Application identity}"
: "${HOLLYWOOD_NOTARY_PROFILE:?Set the local notarytool keychain profile name}"
[[ "$2" =~ ^[a-f0-9]{64}$ ]] || { echo 'Provide the verified lowercase SHA-256 digest.' >&2; exit 2; }
[[ "$(shasum -a 256 < "$1" | cut -d ' ' -f 1)" == "$2" ]] || { echo 'Candidate archive SHA-256 mismatch.' >&2; exit 1; }
output=$3
[[ "$output" == /*.dmg && ! -e "$output" && ! -L "$output" ]] || { echo 'Use a new absolute .dmg path.' >&2; exit 2; }

scratch=$(mktemp -d)
mounted=no
cleanup() {
    if [[ "$mounted" == yes ]]; then hdiutil detach -quiet "$scratch/mount" || true; fi
    rmdir "$scratch/mount" 2>/dev/null || true
    for name in hollywood install.sh INSTALL.md LICENSE NOTICE DOTNET-LICENSE.txt THIRD-PARTY-NOTICES.txt artifact-metadata.json sbom.cdx.json; do
        rm -f "$stage/$name"
    done
    rmdir "$stage" 2>/dev/null || true
    rm -f "$scratch/entitlements.plist" "$scratch/snapshot"
    rmdir "$scratch" 2>/dev/null || true
}
stage="$scratch/package"
trap cleanup EXIT
mkdir "$stage"
python3.12 - "$1" "$stage" <<'PY'
import hashlib
import json
from pathlib import Path
import sys
import tarfile

allowed = {"hollywood", "install.sh", "INSTALL.md", "LICENSE", "NOTICE", "DOTNET-LICENSE.txt",
           "THIRD-PARTY-NOTICES.txt", "artifact-metadata.json", "sbom.cdx.json"}
with tarfile.open(sys.argv[1]) as archive:
    members = archive.getmembers()
    names = {member.name for member in members}
    if names - allowed or len(names) != len(members) or not all(member.isfile() for member in members):
        raise SystemExit("Unexpected archive members")
    if not {"hollywood", "install.sh", "LICENSE", "artifact-metadata.json"} <= names:
        raise SystemExit("The approved license or package metadata is missing")
    archive.extractall(sys.argv[2], filter="data")

stage = Path(sys.argv[2])
metadata = json.loads((stage / "artifact-metadata.json").read_text())
if metadata["sha256"].keys() != names - {"artifact-metadata.json"}:
    raise SystemExit("The metadata does not cover all archive members")
for name, expected in metadata["sha256"].items():
    if hashlib.sha256((stage / name).read_bytes()).hexdigest() != expected:
        raise SystemExit(f"The archive checksum for {name} does not match")
PY
cat > "$scratch/entitlements.plist" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0">
<dict><key>com.apple.security.cs.allow-jit</key><true/></dict>
</plist>
EOF

codesign --force --timestamp --options runtime --entitlements "$scratch/entitlements.plist" \
    --sign "$HOLLYWOOD_DEVELOPER_ID" "$stage/hollywood"
codesign --verify --strict "$stage/hollywood"
"$stage/hollywood" --version
python3.12 - "$stage" <<'PY'
import hashlib
import json
from pathlib import Path
import sys

stage = Path(sys.argv[1])
manifest = stage / "artifact-metadata.json"
metadata = json.loads(manifest.read_text())
metadata["sha256"]["hollywood"] = hashlib.sha256((stage / "hollywood").read_bytes()).hexdigest()
manifest.write_text(json.dumps(metadata, indent=2) + "\n")
PY
hdiutil create -quiet -volname 'Hollywood CLI' -srcfolder "$stage" -format UDZO "$output"
codesign --timestamp --sign "$HOLLYWOOD_DEVELOPER_ID" "$output"
xcrun notarytool submit "$output" --keychain-profile "$HOLLYWOOD_NOTARY_PROFILE" --wait
xcrun stapler staple "$output"
xcrun stapler validate "$output"
spctl --assess --type open --context context:primary-signature "$output"
mkdir "$scratch/mount"
hdiutil attach -quiet -readonly -nobrowse -mountpoint "$scratch/mount" "$output"
mounted=yes
codesign --verify --strict "$scratch/mount/hollywood"
[[ "$("$scratch/mount/hollywood" --version)" == "$("$stage/hollywood" --version)" ]]
"$scratch/mount/hollywood" --snapshot --no-config > "$scratch/snapshot"
grep -q 'HOLLYWOOD SIM' "$scratch/snapshot"
rm "$scratch/snapshot"
(cd "$(dirname "$output")" && shasum -a 256 "$(basename "$output")") > "$output.sha256"
