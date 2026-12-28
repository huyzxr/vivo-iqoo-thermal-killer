#!/system/bin/sh
# vivo/iQOO Thermal Killer & CPU/GPU Clock Unlocker v2.9.19-unlock
# 100% RAM runtime (skip_mount) · Play Integrity & TempRoot safe

set_perm "$MODPATH/service.sh" 0 0 0755
set_perm "$MODPATH/uninstall.sh" 0 0 0755
set_perm "$MODPATH/action.sh" 0 0 0755
set_perm_recursive "$MODPATH/webroot" 0 0 0755 0644

ui_print "=========================================="
ui_print "  vivo/iQOO Thermal Killer & Clock Unlock"
ui_print "  Version : v2.9.19-unlock (versionCode 48)"
ui_print "  Mode    : 100% RAM Runtime (skip_mount)"
ui_print "  Features: Interactive WebUI · Quick Modes"
ui_print "            Android Thermal Lock · Bus Lock"
ui_print "  GitHub  : github.com/huyzxr/vivo-iqoo-thermal-killer"
ui_print "=========================================="
ui_print "  Reboot your device to apply completely."
ui_print "  Note: Avoid locking min=max continuously"
ui_print "  without an external cooler."
ui_print "=========================================="
