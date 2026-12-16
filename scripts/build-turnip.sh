#!/usr/bin/env bash
set -euo pipefail

: "${TURNIP_REV:?TURNIP_REV is required}"
: "${RUNNER_TEMP:?RUNNER_TEMP is required}"

TURNIP_BUILD_REPO="https://github.com/LFRon/Turnip-KSU-Build.git"
TURNIP_BUILD_REV="8c3eedf0a7137205cb9f576b56992afb0c76c33a"
WORK="$RUNNER_TEMP/turnip-work"
OUT="$RUNNER_TEMP/turnip-out"
SRC="$RUNNER_TEMP/Turnip-KSU-Build"
OUT_ROOT="$RUNNER_TEMP/out"
mkdir -p "$OUT_ROOT"

rm -rf "$WORK" "$OUT" "$SRC"
git clone --depth 1 "$TURNIP_BUILD_REPO" "$SRC"
git -C "$SRC" fetch --depth 1 origin "$TURNIP_BUILD_REV" 2>/dev/null || true
git -C "$SRC" checkout --detach "$TURNIP_BUILD_REV"

cd "$SRC"
./build.sh all --mesa-rev "$TURNIP_REV" --workdir "$WORK" --out "$OUT" --jobs "$(nproc)"

ACTUAL_REV="$(git -C "$WORK/mesa-source" rev-parse HEAD)"
if [ "$ACTUAL_REV" != "$TURNIP_REV" ]; then
  echo "Turnip revision mismatch: built $ACTUAL_REV, wanted $TURNIP_REV" >&2
  exit 1
fi

rm -rf "$OUT_ROOT/turnip-extract"
mkdir -p "$OUT_ROOT/turnip-extract"
unzip -q -o "$OUT/turnip.zip" -d "$OUT_ROOT/turnip-extract"
cp "$OUT_ROOT/turnip-extract/system/vendor/lib64/hw/vulkan.adreno.so" "$OUT_ROOT/vulkan.adreno.so"
cp "$OUT/turnip.zip" "$OUT_ROOT/turnip.zip"
printf '%s\n' "$ACTUAL_REV" > "$OUT_ROOT/turnip-rev.txt"
echo "Turnip built: $ACTUAL_REV"
