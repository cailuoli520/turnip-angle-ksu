#!/system/bin/sh
MODDIR=${0%/*}; [ -d "$MODDIR" ] || MODDIR=$(pwd)
grep -q '^KernelSU_Module=true$' "$MODDIR/module.prop" 2>/dev/null || exit 0
sh "$MODDIR/turnip-provision.sh"
sh "$MODDIR/angle-provision.sh"
exit 0
