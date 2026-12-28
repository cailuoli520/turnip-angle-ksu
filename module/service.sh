#!/system/bin/sh
MODDIR=${0%/*}; [ -d "$MODDIR" ] || MODDIR=$(pwd)
LOG="$MODDIR/angle-provision.log"
log() { echo "$(date '+%m-%d %H:%M:%S') $*" >>"$LOG" 2>/dev/null; }
. "$MODDIR/angle-prop.sh"
sh "$MODDIR/turnip-provision.sh"
sh "$MODDIR/angle-provision.sh"
if set_angle_runtime_prop; then
  log "persist.graphics.egl=angle runtime ok (non-persistent)"
else
  log "set persist.graphics.egl runtime FAILED"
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
  "$SET" delete global angle_gl_driver_all_angle 2>>"$LOG" && log "angle_gl_driver_all_angle cleared" || true
  "$SET" delete global angle_debug_package 2>>"$LOG" && log "angle_debug_package cleared" || true
else
  log "settings service not ready after 30s; skip clearing settings"
fi
log "props: persist_egl=$(getprop persist.graphics.egl) hwui_vulkan=$(getprop ro.hwui.use_vulkan) renderer=$(getprop debug.hwui.renderer) backend=$(getprop debug.renderengine.backend) sf_backend=$(getprop debug.stagefright.renderengine.backend)"
exit 0
