#!/system/bin/sh
# Clean up legacy self-mount binds (versions <= 2026.12.28.46) in case the
# module is removed without rebooting after upgrading. The payload itself is
# mounted by Hybrid Mount / Magisk and detached by the root manager.
MODDIR=${0%/*}; [ -d "$MODDIR" ] || MODDIR=$(pwd)
HAL=vulkan.adreno.so
for arch in lib64 lib; do
  dst="/vendor/$arch/hw/$HAL"; src="$MODDIR/system/vendor/$arch/hw/$HAL"
  [ -f "$src" ] || continue
  n=0; while [ "$n" -lt 3 ] && grep -qs " $src " /proc/self/mountinfo; do umount "$dst" 2>/dev/null || break; n=$((n+1)); done
done
for f in libEGL_angle.so libGLESv2_angle.so libGLESv1_CM_angle.so libfeature_support_angle.so; do
  dst="/system/lib64/$f"; src="$MODDIR/system/lib64/$f"
  [ -f "$src" ] || continue
  n=0; while [ "$n" -lt 3 ] && grep -qs " $src " /proc/self/mountinfo; do umount "$dst" 2>/dev/null || break; n=$((n+1)); done
done
# Restore the default EGL selection and remove any legacy persistent ANGLE
# switch (runtime-only value disappears on the next reboot).
if [ -f "$MODDIR/angle-prop.sh" ]; then
  . "$MODDIR/angle-prop.sh"
  clear_angle_persist_prop >/dev/null 2>&1 || true
else
  resetprop -p -d persist.graphics.egl 2>/dev/null || true
fi
exit 0
