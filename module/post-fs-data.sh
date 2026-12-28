#!/system/bin/sh
MODDIR=${0%/*}; [ -d "$MODDIR" ] || MODDIR=$(pwd)
. "$MODDIR/angle-prop.sh"
LOG="$MODDIR/angle-provision.log"
log() { echo "$(date '+%m-%d %H:%M:%S') $*" >>"$LOG" 2>/dev/null; }
if set_angle_runtime_prop; then
  log "persist.graphics.egl=angle set at runtime (non-persistent)"
else
  log "WARN: failed to set runtime persist.graphics.egl=angle"
fi
grep -q '^KernelSU_Module=true$' "$MODDIR/module.prop" 2>/dev/null || exit 0
sh "$MODDIR/turnip-provision.sh"
sh "$MODDIR/angle-provision.sh"
exit 0
