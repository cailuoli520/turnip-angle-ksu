#!/system/bin/sh
MODDIR=${0%/*}; [ -d "$MODDIR" ] || MODDIR=$(pwd)
LOG="$MODDIR/angle-provision.log"
log() { echo "$(date '+%m-%d %H:%M:%S') $*" >>"$LOG" 2>/dev/null; }
sh "$MODDIR/turnip-provision.sh"
sh "$MODDIR/angle-provision.sh"
if [ -x /system/bin/settings ]; then SET=/system/bin/settings; else SET=settings; fi
$SET put global angle_gl_driver_all_angle 1 2>>"$LOG" && log "angle_gl_driver_all_angle=1 ok" || log "set angle_gl_driver_all_angle FAILED"
$SET delete global angle_debug_package 2>>"$LOG" && log "angle_debug_package cleared" || true
log "props: hwui_vulkan=$(getprop ro.hwui.use_vulkan) renderer=$(getprop debug.hwui.renderer) backend=$(getprop debug.renderengine.backend) sf_backend=$(getprop debug.stagefright.renderengine.backend)"
exit 0
