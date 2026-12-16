#!/system/bin/sh
MODDIR=${0%/*}; [ -d "$MODDIR" ] || MODDIR=$(pwd)
echo "--- properties ---"
for p in ro.hardware.vulkan ro.hwui.use_vulkan debug.hwui.renderer debug.renderengine.backend debug.hwui.vulkan.auto_detect_features debug.stagefright.renderengine.backend; do echo "$p=$(getprop $p)"; done
echo "--- turnip ---"
for arch in lib64 lib; do dst="/vendor/$arch/hw/vulkan.adreno.so"; src="$MODDIR/system/vendor/$arch/hw/vulkan.adreno.so"; if [ -f "$dst" ] && [ -f "$src" ]; then cmp -s "$dst" "$src" && echo "$arch: active" || echo "$arch: STOCK"; fi; done
echo "--- angle ---"
for f in libEGL_angle.so libGLESv2_angle.so libGLESv1_CM_angle.so libfeature_support_angle.so; do dst="/system/lib64/$f"; src="$MODDIR/system/lib64/$f"; if [ -f "$dst" ] && [ -f "$src" ]; then cmp -s "$dst" "$src" && echo "$f: active" || echo "$f: STOCK"; fi; done
echo "persist.graphics.egl=$(getprop persist.graphics.egl)"
echo "angle_gl_driver_all_angle=$(settings get global angle_gl_driver_all_angle 2>/dev/null)"
echo "angle_debug_package=$(settings get global angle_debug_package 2>/dev/null)"
for l in "$MODDIR/turnip-provision.log" "$MODDIR/angle-provision.log"; do [ -f "$l" ] && { echo "--- $(basename $l) ---"; tail -n 5 "$l"; }; done
exit 0
