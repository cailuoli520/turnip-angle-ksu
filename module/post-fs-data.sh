#!/system/bin/sh
# Set the runtime-only ANGLE switch. Payload mounting is handled by Hybrid Mount
# (or Magisk); this module does not bind-mount anything itself.
MODDIR=${0%/*}; [ -d "$MODDIR" ] || MODDIR=$(pwd)
. "$MODDIR/angle-prop.sh"
LOG="$MODDIR/module.log"
log() { echo "$(date '+%m-%d %H:%M:%S') $*" >>"$LOG" 2>/dev/null; }
if set_angle_runtime_prop; then
  log "post-fs-data: persist.graphics.egl=angle set at runtime (non-persistent)"
else
  log "post-fs-data: WARN failed to set runtime persist.graphics.egl=angle"
fi
exit 0
