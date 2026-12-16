#!/usr/bin/env bash
set -euo pipefail

: "${GITHUB_WORKSPACE:?}"
: "${GITHUB_REPOSITORY:?}"
: "${RUNNER_TEMP:?}"
: "${TURNIP_REV:?}"
: "${ANGLE_REV:?}"
: "${VERSION:?}"
: "${VERSION_CODE:?}"
: "${TAG:?}"
: "${UPDATE_JSON:?}"
: "${MODULE_COMMIT:?}"

OUT_ROOT="$RUNNER_TEMP/out"
STAGE="$RUNNER_TEMP/module-stage"
TURNIP_SHORT="${TURNIP_REV:0:9}"
ANGLE_SHORT="${ANGLE_REV:0:9}"

rm -rf "$STAGE"
mkdir -p "$STAGE"
cp -a "$GITHUB_WORKSPACE/module/." "$STAGE/"
sed -e "s|@VERSION@|$VERSION|g" \
    -e "s|@VERSION_CODE@|$VERSION_CODE|g" \
    -e "s|@UPDATE_JSON@|$UPDATE_JSON|g" \
    -e "s|@TURNIP_SHORT@|$TURNIP_SHORT|g" \
    -e "s|@ANGLE_SHORT@|$ANGLE_SHORT|g" \
    "$GITHUB_WORKSPACE/module/module.prop.in" > "$STAGE/module.prop"
rm -f "$STAGE/module.prop.in"
chmod 755 "$STAGE"/*.sh

mkdir -p "$STAGE/system/vendor/lib64/hw" "$STAGE/system/vendor/lib/hw" "$STAGE/system/lib64"
cp "$OUT_ROOT/vulkan.adreno.so" "$STAGE/system/vendor/lib64/hw/vulkan.adreno.so"
cp "$OUT_ROOT/vulkan.adreno.so" "$STAGE/system/vendor/lib/hw/vulkan.adreno.so"
cp "$OUT_ROOT/angle-libs/"*.so "$STAGE/system/lib64/"

(cd "$STAGE" && zip -qr "$OUT_ROOT/turnip-angle-ksu.zip" .)
cp "$OUT_ROOT/turnip-angle-ksu.zip" "$OUT_ROOT/turnip-angle-ksu-${TAG}.zip"

ANGLE_POS="$(cat "$OUT_ROOT/angle-position.txt")"
ANGLE_VERSION="2.1.${ANGLE_POS}"
TURNIP_VERSION="$(strings "$OUT_ROOT/vulkan.adreno.so" | grep -m1 -E '^Mesa [0-9]+\.[0-9]' || echo 'unknown')"
ZIP_SHA="$(sha256sum "$OUT_ROOT/turnip-angle-ksu.zip" | awk '{print $1}')"
ZIP_SIZE="$(stat -c %s "$OUT_ROOT/turnip-angle-ksu.zip")"

python3 - "$OUT_ROOT" "$TAG" "$VERSION" "$VERSION_CODE" "$GITHUB_REPOSITORY" "$MODULE_COMMIT" "$TURNIP_REV" "$ANGLE_REV" "$TURNIP_VERSION" "$ANGLE_VERSION" "$ZIP_SHA" "$ZIP_SIZE" <<'PY'
import json, os, sys, datetime
out_root, tag, version, version_code, repo, module_commit, turnip_rev, angle_rev, turnip_version, angle_version, zip_sha, zip_size = sys.argv[1:]
zip_url = f'https://github.com/{repo}/releases/download/{tag}/turnip-angle-ksu.zip'
update_json = {
    'version': version,
    'versionCode': int(version_code),
    'zipUrl': zip_url,
    'changelog': f'https://github.com/{repo}/releases/tag/{tag}',
    'support': f'https://github.com/{repo}/issues',
}
with open(os.path.join(out_root, 'update.json'), 'w') as f:
    json.dump(update_json, f, indent=2, ensure_ascii=False)
    f.write('\n')
build_info = {
    'schema': 1,
    'date': datetime.datetime.now(datetime.timezone.utc).strftime('%Y-%m-%dT%H:%M:%SZ'),
    'module_commit': module_commit,
    'turnip_rev': turnip_rev,
    'turnip_version': turnip_version,
    'angle_rev': angle_rev,
    'angle_version': angle_version,
    'version': version,
    'version_code': int(version_code),
    'tag': tag,
    'zip': {'name': 'turnip-angle-ksu.zip', 'sha256': zip_sha, 'size': int(zip_size)},
    'update_json': f'https://github.com/{repo}/releases/latest/download/update.json',
}
with open(os.path.join(out_root, 'build-info.json'), 'w') as f:
    json.dump(build_info, f, indent=2, ensure_ascii=False)
    f.write('\n')
notes = f'''## Turnip+ANGLE {version}

- Turnip-Enhanced: `{turnip_rev}` (`{turnip_version}`)
- ANGLE: `{angle_rev}` (`{angle_version}`)
- Module zip: `turnip-angle-ksu.zip` (sha256 `{zip_sha}`)

### Install

1. Install `turnip-angle-ksu.zip` in KernelSU / Magisk.
2. Reboot.
3. The module replaces `/vendor/*/hw/vulkan.adreno.so` with Turnip, replaces the system ANGLE libraries, sets HWUI Vulkan properties, and enables `angle_gl_driver_all_angle=1`.

### Notes

- The module includes `updateJson`; KernelSU/Magisk module update check will pick up newer builds from this repository's latest release.
- Only ARM64 Android devices with an Adreno GPU are targeted (Turnip). ANGLE libraries are arm64-v8a only.
'''
with open(os.path.join(out_root, 'release-notes.md'), 'w') as f:
    f.write(notes)
print('wrote update.json / build-info.json / release-notes.md')
PY

echo "Packaged $OUT_ROOT/turnip-angle-ksu.zip ($ZIP_SIZE bytes, sha256 $ZIP_SHA)"
