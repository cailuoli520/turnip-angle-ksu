#!/system/bin/sh
# Runtime-only ANGLE driver selection helper.
#
# persist.graphics.egl is a system-wide GLES driver switch read by EGL loader
# and GraphicsEnvironment.  It must NOT be written to Android's persistent
# property storage: if the module is disabled later, its ANGLE/Turnip payload
# and system.prop are not mounted/applied, but a stale persistent
# persist.graphics.egl=angle would still force ANGLE with the stock libraries
# and can prevent the device from booting.
#
# Clear any legacy persistent copy and set the property with `resetprop -n`
# (skip property_service, direct mmap), so it stays runtime-only and vanishes
# on the next reboot when the module is disabled.

run_resetprop() {
  if command -v resetprop >/dev/null 2>&1; then
    resetprop "$@"
    return $?
  fi
  for p in /data/adb/ksu/bin/resetprop /data/adb/magisk/resetprop /system/bin/resetprop; do
    if [ -x "$p" ]; then "$p" "$@"; return $?; fi
  done
  if [ -x /data/adb/ksud ]; then
    /data/adb/ksud resetprop "$@"
    return $?
  fi
  return 127
}

clear_angle_persist_prop() {
  # resetprop -p -d removes persistent storage only when the runtime property
  # exists; if the runtime property was already absent, create it briefly so
  # the persistent entry is removed too, then leave it deleted.
  if run_resetprop -p -d persist.graphics.egl >/dev/null 2>&1; then
    return 0
  fi
  if run_resetprop -n persist.graphics.egl angle >/dev/null 2>&1; then
    run_resetprop -p -d persist.graphics.egl >/dev/null 2>&1 && return 0
  fi
  return 1
}

set_angle_runtime_prop() {
  clear_angle_persist_prop || true
  run_resetprop -n persist.graphics.egl angle >/dev/null 2>&1
}
