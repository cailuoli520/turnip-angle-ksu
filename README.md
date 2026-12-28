# Turnip+ANGLE KernelSU module (auto-built)

Automatically monitors:

- [LFRon/Turnip-Enhanced](https://github.com/LFRon/Turnip-Enhanced) (`main`) — open-source Mesa Turnip Vulkan driver for Adreno, built with [LFRon/Turnip-KSU-Build](https://github.com/LFRon/Turnip-KSU-Build).
- [ANGLE](https://chromium.googlesource.com/angle/angle) (`main`) — Chromium's OpenGL ES implementation; the `AngleLibraries` APK is built from source for Android arm64.

When either upstream changes (checked every 4 hours and on push), GitHub Actions builds both, packages one KernelSU/Magisk module and publishes a GitHub Release. Release notes are written in Chinese and list upstream changes only: new commit subjects are automatically translated and grouped as 修复/改进/新增/更新/调整/变更.

## What the module does

- Replaces `/vendor/lib64/hw/vulkan.adreno.so` and `/vendor/lib/hw/vulkan.adreno.so` with Turnip-Enhanced.
- Replaces system ANGLE libraries in `/system/lib64/` (`libEGL_angle.so`, `libGLESv2_angle.so`, `libGLESv1_CM_angle.so`, `libfeature_support_angle.so`).
- Sets `ro.hardware.vulkan=adreno`, `ro.hwui.use_vulkan=true`, `debug.hwui.renderer=skiavk`, `debug.renderengine.backend=skiavkthreaded`, `debug.hwui.vulkan.auto_detect_features=true`, `debug.stagefright.renderengine.backend=threaded` via `system.prop`.
- Enables ANGLE globally with a **runtime-only** `persist.graphics.egl=angle` set via `resetprop -n` in `post-fs-data.sh` / `service.sh`, and clears the conflicting `angle_gl_driver_all_angle` / `angle_debug_package` settings. The property is never written to persistent property storage, so disabling the module and rebooting falls back to the stock driver instead of leaving a stale global ANGLE switch. Any legacy persistent value from older versions is cleared at install and boot.
- The module uses KernelSU self-provisioning bind mounts (same approach as Turnip-KSU-Build) as a fallback; if a KernelSU metamodule already mounts the module's `system/` payload, the scripts detect the files are already live and skip. `KernelSU_Module=true` is stamped at install time.

## Install

1. Remove any older `turnip` / `angle-latest` modules to avoid duplicate mounts.
2. Install the `turnip-angle-ksu.zip` asset from the latest Release in KernelSU (or Magisk).
3. Reboot.

## Update support

The `module.prop` inside the zip carries:

```
updateJson=https://github.com/cailuoli520/turnip-angle-ksu/releases/latest/download/update.json
```

KernelSU / Magisk's module update check reads that `update.json` (`version`, `versionCode`, `zipUrl`, `changelog`) and offers the new release zip when `versionCode` increases.

A KernelSU metamodule that mounts module files is supported: the module's own bind-mount helper is idempotent and does nothing when the payload is already live.

## Manual trigger

Actions → **Build Turnip+ANGLE KSU module** → Run workflow:

- `force=true` rebuilds even if upstream revisions are unchanged.
- `turnip_rev` / `angle_rev` override the commit to build.

## Files

- `module/` — module template (scripts, `system.prop`, `module.prop.in`).
- `scripts/decide.py` — resolves upstream revisions, compares with the latest release's `build-info.json`, decides whether to build.
- `scripts/build-turnip.sh` — builds Turnip-Enhanced HAL.
- `scripts/build-angle.sh` — builds ANGLE `AngleLibraries.apk` and extracts libs.
- `scripts/package-module.sh` — assembles zip, `update.json`, `build-info.json`, release notes.
- `.github/workflows/build.yml` — scheduled/manual/push workflow that builds and publishes.

## Notes

- Target: ARM64 Android with Adreno GPU (Turnip). ANGLE libs are arm64-v8a only.
- **Disabling the module:** if you are upgrading from an older version that persisted `persist.graphics.egl=angle`, install this version first (its installer clears the legacy persistent value), or run `resetprop -p -d persist.graphics.egl` (as root) before disabling and rebooting. A stale persistent value while the module is disabled forces ANGLE with stock libraries and can prevent booting.
- Building ANGLE from source downloads a large Chromium-style checkout and takes a while; the workflow runs on `ubuntu-24.04` with disk cleanup.
- Not affiliated with LFRon, Mesa, ANGLE or KernelSU.
