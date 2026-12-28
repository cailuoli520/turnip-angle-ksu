#!/system/bin/sh
MODDIR=${0%/*}; [ -d "$MODDIR" ] || MODDIR=$(pwd)
echo "--- module ---"
if [ -d /data/adb/modules/hybrid_mount ]; then
  if [ -e /data/adb/modules/hybrid_mount/disable ]; then echo "hybrid_mount: installed (DISABLED)"; else echo "hybrid_mount: installed"; fi
else
  echo "hybrid_mount: MISSING (KernelSU needs a metamodule to mount the payload)"
fi
echo "--- properties ---"
for p in ro.hardware.vulkan ro.hwui.use_vulkan debug.hwui.renderer debug.renderengine.backend debug.hwui.vulkan.auto_detect_features debug.stagefright.renderengine.backend; do echo "$p=$(getprop $p)"; done
echo "--- payload (cmp with module files) ---"
for arch in lib64 lib; do dst="/vendor/$arch/hw/vulkan.adreno.so"; src="$MODDIR/system/vendor/$arch/hw/vulkan.adreno.so"; if [ -f "$dst" ] && [ -f "$src" ]; then cmp -s "$dst" "$src" && echo "turnip/$arch: active" || echo "turnip/$arch: STOCK"; else echo "turnip/$arch: missing"; fi; done
for f in libEGL_angle.so libGLESv2_angle.so libGLESv1_CM_angle.so libfeature_support_angle.so; do dst="/system/lib64/$f"; src="$MODDIR/system/lib64/$f"; if [ -f "$dst" ] && [ -f "$src" ]; then cmp -s "$dst" "$src" && echo "$f: active" || echo "$f: STOCK"; else echo "$f: missing"; fi; done
echo "persist.graphics.egl=$(getprop persist.graphics.egl)"
echo "angle_gl_driver_all_angle=$(settings get global angle_gl_driver_all_angle 2>/dev/null)"
echo "angle_debug_package=$(settings get global angle_debug_package 2>/dev/null)"
[ -f "$MODDIR/module.log" ] && { echo "--- module.log ---"; tail -n 8 "$MODDIR/module.log"; }
exit 0
