#!/usr/bin/env bash
set -euo pipefail

: "${ANGLE_REV:?ANGLE_REV is required}"
: "${RUNNER_TEMP:?RUNNER_TEMP is required}"

ANGLE_ROOT="$RUNNER_TEMP/angle-build"
DEPOT="$RUNNER_TEMP/depot_tools"
OUT_ROOT="$RUNNER_TEMP/out"
mkdir -p "$ANGLE_ROOT" "$OUT_ROOT" "$RUNNER_TEMP/tmp"
export PATH="$DEPOT:$PATH"
export TMPDIR="$RUNNER_TEMP/tmp"

if [ ! -d "$DEPOT/.git" ]; then
  git clone --depth 1 https://chromium.googlesource.com/chromium/tools/depot_tools.git "$DEPOT"
fi

if [ ! -d "$ANGLE_ROOT/src/.git" ]; then
  git clone --depth 1 https://chromium.googlesource.com/angle/angle "$ANGLE_ROOT/src"
fi
if ! git -C "$ANGLE_ROOT/src" fetch --depth 1 origin "$ANGLE_REV" 2>/dev/null; then
  echo "WARN: could not fetch exact ANGLE $ANGLE_REV; falling back to main HEAD"
  git -C "$ANGLE_ROOT/src" fetch --depth 1 origin main
  ANGLE_REV="$(git -C "$ANGLE_ROOT/src" rev-parse FETCH_HEAD)"
fi
git -C "$ANGLE_ROOT/src" checkout --detach "$ANGLE_REV"

# Work around an ambiguous CIPD tag for the Android cmdline-tools package
# that gclient would otherwise fail to resolve (version:24.0.0).  The DEPS
# edit is hidden from git with assume-unchanged so gclient does not try to
# rebase a dirty tree.
python3 - "$ANGLE_ROOT/src/DEPS" <<'PY'
import sys
p = sys.argv[1]
s = open(p).read()
needle = "'version': 'version:24.0.0'"
pin = "'version': 'NrSV3V9QdGbNyBOW0hierohhYag2rezYK4483XjzPu8C'"
if needle in s:
    open(p, 'w').write(s.replace(needle, pin))
    print('patched CIPD cmdline-tools pin')
PY
git -C "$ANGLE_ROOT/src" update-index --assume-unchanged DEPS

cat > "$ANGLE_ROOT/.gclient" <<'EOF'
solutions = [
  {
    "name": "src",
    "url": "https://chromium.googlesource.com/angle/angle",
    "deps_file": "DEPS",
    "managed": True,
    "custom_vars": {},
  },
]
target_os = ['android']
EOF

cd "$ANGLE_ROOT"
gclient sync --no-history -D -j4 --revision "src@$ANGLE_REV"
git -C src update-index --no-assume-unchanged DEPS 2>/dev/null || true
git -C src checkout -- DEPS 2>/dev/null || true

# Full history is needed for ANGLE_COMMIT_POSITION (the 2.1.<position> version).
if [ "$(git -C src rev-parse --is-shallow-repository)" = "true" ]; then
  git -C src fetch --unshallow
fi

ACTUAL_REV="$(git -C src rev-parse HEAD)"
if [ "$ACTUAL_REV" != "$ANGLE_REV" ]; then
  echo "ANGLE revision mismatch: built $ACTUAL_REV, wanted $ANGLE_REV" >&2
  exit 1
fi

cd "$ANGLE_ROOT/src"
./buildtools/linux64/gn gen out/Android --args='target_os="android" target_cpu="arm64" arm_control_flow_integrity="none" is_component_build=false is_debug=false angle_enable_vulkan=true angle_assert_always_on=false'
rm -f out/Android/gen/angle/angle_commit.h
ninja -C out/Android angle_apks -j4

rm -rf "$OUT_ROOT/angle-extract"
mkdir -p "$OUT_ROOT/angle-extract" "$OUT_ROOT/angle-libs"
unzip -q -o out/Android/apks/AngleLibraries.apk 'lib/arm64-v8a/*' -d "$OUT_ROOT/angle-extract"
cp "$OUT_ROOT/angle-extract/lib/arm64-v8a/"*.so "$OUT_ROOT/angle-libs/"
cp out/Android/apks/AngleLibraries.apk "$OUT_ROOT/AngleLibraries.apk"
printf '%s\n' "$ACTUAL_REV" > "$OUT_ROOT/angle-rev.txt"
git rev-list HEAD --count > "$OUT_ROOT/angle-position.txt"
echo "ANGLE built: $ACTUAL_REV (position $(cat "$OUT_ROOT/angle-position.txt"))"
