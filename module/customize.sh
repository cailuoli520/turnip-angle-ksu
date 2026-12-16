#!/system/bin/sh
# Vendor HAL labels for Turnip.
set_perm_recursive $MODPATH/system 0 0 0755 0644 u:object_r:system_file:s0
set_perm $MODPATH/system/vendor 0 0 0755 u:object_r:vendor_file:s0
set_perm $MODPATH/system/vendor/lib64 0 0 0755 u:object_r:vendor_file:s0
set_perm $MODPATH/system/vendor/lib64/hw 0 0 0755 u:object_r:vendor_hal_file:s0
set_perm $MODPATH/system/vendor/lib64/hw/vulkan.adreno.so 0 0 0644 u:object_r:same_process_hal_file:s0
set_perm $MODPATH/system/vendor/lib 0 0 0755 u:object_r:vendor_file:s0
set_perm $MODPATH/system/vendor/lib/hw 0 0 0755 u:object_r:vendor_hal_file:s0
set_perm $MODPATH/system/vendor/lib/hw/vulkan.adreno.so 0 0 0644 u:object_r:same_process_hal_file:s0
# System ANGLE labels.
set_perm $MODPATH/system/lib64 0 0 0755 u:object_r:system_file:s0
for f in libEGL_angle.so libGLESv2_angle.so libGLESv1_CM_angle.so libfeature_support_angle.so; do
  set_perm $MODPATH/system/lib64/$f 0 0 0644 u:object_r:system_lib_file:s0
done
if [ "$KSU" = "true" ]; then _attr=true; else _attr=false; fi
if grep -q '^KernelSU_Module=' "$MODPATH/module.prop" 2>/dev/null; then
  sed -i "s/^KernelSU_Module=.*/KernelSU_Module=$_attr/" "$MODPATH/module.prop"
else
  echo "KernelSU_Module=$_attr" >>"$MODPATH/module.prop"
fi
# Enable ANGLE globally via persist property and clear conflicting ANGLE settings.
setprop persist.graphics.egl angle 2>/dev/null || true
if [ -x /system/bin/settings ]; then
  /system/bin/settings delete global angle_gl_driver_all_angle 2>/dev/null || true
  /system/bin/settings delete global angle_debug_package 2>/dev/null || true
fi
rm -f "$MODPATH/skip_mount"
