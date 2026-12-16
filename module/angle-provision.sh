#!/system/bin/sh
# Bind-mount the module's ANGLE libs over /system/lib64 for KernelSU.
MODDIR=${MODDIR:-}
if [ -z "$MODDIR" ]; then MODDIR=${0%/*}; [ -d "$MODDIR" ] || MODDIR=$(pwd); fi
LOG="$MODDIR/angle-provision.log"
log() { echo "$(date '+%m-%d %H:%M:%S') $*" >>"$LOG" 2>/dev/null; }
for f in libEGL_angle.so libGLESv2_angle.so libGLESv1_CM_angle.so libfeature_support_angle.so; do
  src="$MODDIR/system/lib64/$f"; dst="/system/lib64/$f"
  [ -f "$src" ] || continue
  [ -e "$dst" ] || continue
  if cmp -s "$dst" "$src" 2>/dev/null; then log "$f already live"; continue; fi
  ctx=$(ls -Z "$dst" 2>/dev/null | awk '{for(i=1;i<=NF;i++) if($i ~ /^u:object_r:/){print $i; exit}}')
  [ -n "$ctx" ] && chcon "$ctx" "$src" 2>/dev/null
  if mount --bind "$src" "$dst" 2>/dev/null; then log "$f bind ok ctx=$ctx"; else log "$f bind FAILED"; fi
done
exit 0
