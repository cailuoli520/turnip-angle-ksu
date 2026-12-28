#!/system/bin/sh
# Late-start: re-assert the runtime-only ANGLE switch, clear conflicting
# Settings values and record payload status for troubleshooting. Payload
# mounting is handled by Hybrid Mount (or Magisk), not by this script.
MODDIR=${0%/*}; [ -d "$MODDIR" ] || MODDIR=$(pwd)
LOG="$MODDIR/module.log"
log() { echo "$(date '+%m-%d %H:%M:%S') $*" >>"$LOG" 2>/dev/null; }
. "$MODDIR/angle-prop.sh"
if set_angle_runtime_prop; then
  log "service: persist.graphics.egl=angle runtime ok (non-persistent)"
else
  log "service: set persist.graphics.egl runtime FAILED"
fi
if [ -x /system/bin/settings ]; then SET=/system/bin/settings; else SET=settings; fi
# settings 服务在 late_start 早期可能尚未就绪，重试等待，避免出现 Can't find service: settings
i=0
while [ "$i" -lt 30 ]; do
  if "$SET" get global angle_gl_driver_all_angle >/dev/null 2>&1; then
    break
  fi
  sleep 1
  i=$((i + 1))
done
if [ "$i" -lt 30 ]; then
  "$SET" delete global angle_gl_driver_all_angle 2>>"$LOG" && log "service: angle_gl_driver_all_angle cleared" || true
  "$SET" delete global angle_debug_package 2>>"$LOG" && log "service: angle_debug_package cleared" || true
else
  log "service: settings service not ready after 30s; skip clearing settings"
fi
check_payload() {
  dst=$1; src=$2
  [ -f "$dst" ] && [ -f "$src" ] || { echo missing; return; }
  cmp -s "$dst" "$src" && echo active || echo STOCK
}
angle=""
for f in libEGL_angle.so libGLESv2_angle.so libGLESv1_CM_angle.so libfeature_support_angle.so; do
  angle="$angle$f=$(check_payload "/system/lib64/$f" "$MODDIR/system/lib64/$f") "
done
log "service: payload turnip64=$(check_payload /vendor/lib64/hw/vulkan.adreno.so "$MODDIR/system/vendor/lib64/hw/vulkan.adreno.so") turnip=$(check_payload /vendor/lib/hw/vulkan.adreno.so "$MODDIR/system/vendor/lib/hw/vulkan.adreno.so") angle: $angle"
log "service: props persist_egl=$(getprop persist.graphics.egl) hwui_vulkan=$(getprop ro.hwui.use_vulkan) renderer=$(getprop debug.hwui.renderer) backend=$(getprop debug.renderengine.backend) sf_backend=$(getprop debug.stagefright.renderengine.backend)"
exit 0
