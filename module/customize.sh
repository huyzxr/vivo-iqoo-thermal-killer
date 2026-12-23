#!/system/bin/sh
# vivo/iQOO Thermal Killer & CPU/GPU Clock Unlocker v2.9.7-unlock
# 100% RAM runtime (skip_mount) · Play Integrity & TempRoot safe

set_perm "$MODPATH/service.sh" 0 0 0755
set_perm "$MODPATH/uninstall.sh" 0 0 0755
set_perm "$MODPATH/action.sh" 0 0 0755

ui_print "=========================================="
ui_print "  vivo/iQOO Thermal Killer & Clock Unlock"
ui_print "  Version : v2.9.7-unlock (versionCode 36)"
ui_print "  Mode    : 100% RAM Runtime (skip_mount)"
ui_print "  Mới     : Giữ đúng xung chỉnh trong 3C ·"
ui_print "            GPU max không bị xóa · ~0 fork"
ui_print "  GitHub  : github.com/huyzxr/vivo-iqoo-thermal-killer"
ui_print "=========================================="
ui_print "  Khởi động lại máy để áp dụng hoàn chỉnh."
ui_print "  Lưu ý: Không khóa min=max liên tục khi"
ui_print "  không có tản nhiệt ngoài (sò lạnh)."
ui_print "=========================================="
