# Turnip+ANGLE KernelSU module (auto-built)

Automatically monitors:

- [LFRon/Turnip-Enhanced](https://github.com/LFRon/Turnip-Enhanced) (`main`) — open-source Mesa Turnip Vulkan driver for Adreno, built with [LFRon/Turnip-KSU-Build](https://github.com/LFRon/Turnip-KSU-Build).
- [ANGLE](https://chromium.googlesource.com/angle/angle) (`main`) — Chromium's OpenGL ES implementation; the `AngleLibraries` APK is built from source for Android arm64.

When either upstream changes (checked every 4 hours and on push), GitHub Actions builds both, packages one KernelSU/Magisk module and publishes a GitHub Release. Release notes are written in Chinese and list upstream changes only: new commit subjects are automatically translated and grouped as 修复/改进/新增/更新/调整/变更.

## What the module does

- Ships a **pure payload** under `system/`:
  - `system/vendor/lib64/hw/vulkan.adreno.so` and `system/vendor/lib/hw/vulkan.adreno.so` — Turnip-Enhanced.
  - `system/lib64/libEGL_angle.so`, `libGLESv2_angle.so`, `libGLESv1_CM_angle.so`, `libfeature_support_angle.so` — ANGLE.
- Sets `ro.hardware.vulkan=adreno`, `ro.hwui.use_vulkan=true`, `debug.hwui.renderer=skiavk`, `debug.renderengine.backend=skiavkthreaded`, `debug.hwui.vulkan.auto_detect_features=true`, `debug.stagefright.renderengine.backend=threaded` via `system.prop` (loaded natively by KernelSU/Magisk).
- Enables ANGLE globally with a **runtime-only** `persist.graphics.egl=angle` set via `resetprop -n` in `post-fs-data.sh` / `service.sh`, and clears the conflicting `angle_gl_driver_all_angle` / `angle_debug_package` settings. The property is never written to persistent property storage, so disabling the module and rebooting falls back to the stock driver instead of leaving a stale global ANGLE switch. Any legacy persistent value from older versions is cleared at install and boot.
- **Mounting is delegated to the root manager / a metamodule.** Since `2026.12.28.47` the module no longer bind-mounts its own payload. On KernelSU (>= 3) you need a metamodule that mounts module `system/` payloads — [Hybrid Mount](https://github.com/Hybrid-Mount/meta-hybrid_mount) is tested and recommended. Magisk mounts module payloads natively.
- `customize.sh` only sets permissions/SELinux labels for the payload and clears legacy state; it does not mount anything.

## Requirements

- ARM64 Android with an Adreno GPU (Turnip). ANGLE libraries are arm64-v8a only.
- KernelSU **plus** a mount metamodule such as Hybrid Mount, or Magisk. A plain KernelSU install with no metamodule will not mount the payload (`action.sh` reports `STOCK`).

## Install

1. Remove any older standalone `turnip` / `angle-latest` modules to avoid duplicate mounts.
2. Make sure Hybrid Mount (or another mounting metamodule) is installed and enabled. If you only use Hybrid Mount, keep its default mount config for this module (no `ignore` rule for `turnip-angle` or its paths).
3. Install `turnip-angle-ksu.zip` from the latest Release in KernelSU (or Magisk). Installing over an older `turnip-angle` release is supported.
4. Reboot.
5. Optional: tap the module's Action button in KernelSU. `action.sh` prints Hybrid Mount status, payload `active`/`STOCK` checks, relevant props/settings and the last lines of `module.log`.

## Upgrading from self-mounting versions (<= 2026.12.28.46)

- Install the new zip over the old module and reboot once. The old self-mount binds disappear on reboot; `customize.sh` and `uninstall.sh` still clean up legacy persistent properties and old bind mounts.
- From this version on, the payload is served only by Hybrid Mount / Magisk. If Hybrid Mount is disabled or removed, the module's files are simply not mounted and the device falls back to stock drivers after a reboot.

## Troubleshooting

- `action.sh` shows `payload ... STOCK` or `missing`: the payload was not mounted. Check that `/data/adb/modules/hybrid_mount` exists and is enabled, that `turnip-angle` itself is not disabled or skipped (`skip_mount`), and that Hybrid Mount's `/data/adb/hybrid-mount/config.toml` does not `ignore` this module or its paths. Also inspect `hybrid-mount status` / `/data/adb/hybrid-mount/run/state.json` and reboot.
- `hybrid_mount: MISSING`: install Hybrid Mount (or use Magisk) — KernelSU alone does not mount module files.
- `persist.graphics.egl` is empty: check `module.log`; `resetprop` was not found or failed. Reinstall the module and reboot.
- Disabling the module is safe: `persist.graphics.egl` is runtime-only, so a reboot with the module disabled restores the stock EGL selection. If you are upgrading from an old version that persisted `persist.graphics.egl=angle`, install this version first (its installer clears the legacy persistent value), or run `resetprop -p -d persist.graphics.egl` (as root) before disabling and rebooting.

## Update support

The `module.prop` inside the zip carries:

```
updateJson=https://github.com/cailuoli520/turnip-angle-ksu/releases/latest/download/update.json
```

KernelSU / Magisk's module update check reads that `update.json` (`version`, `versionCode`, `zipUrl`, `changelog`) and offers the new release zip when `versionCode` increases.

## Manual trigger

Actions → **Build Turnip+ANGLE KSU module** → Run workflow:

- `force=true` rebuilds even if upstream revisions are unchanged.
- `turnip_rev` / `angle_rev` override the commit to build.

## Files

- `module/` — module template (payload helper scripts, `system.prop`, `module.prop.in`, `customize.sh`, `uninstall.sh`).
- `scripts/decide.py` — resolves upstream revisions, compares with the latest release's `build-info.json`, decides whether to build.
- `scripts/build-turnip.sh` — builds Turnip-Enhanced HAL.
- `scripts/build-angle.sh` — builds ANGLE `AngleLibraries.apk` and extracts libs.
- `scripts/package-module.sh` — assembles zip, `update.json`, `build-info.json`, release notes.
- `.github/workflows/build.yml` — scheduled/manual/push workflow that builds and publishes.

## Notes

- Target: ARM64 Android with Adreno GPU (Turnip). ANGLE libs are arm64-v8a only.
- Building ANGLE from source downloads a large Chromium-style checkout and takes a while; the workflow runs on `ubuntu-24.04` with disk cleanup.
- Not affiliated with LFRon, Mesa, ANGLE, KernelSU or Hybrid Mount.
