#!/system/bin/sh
# vivo/iQOO Thermal Killer & CPU/GPU Clock Unlocker v2.9.13-unlock
# 100% RAM runtime (skip_mount) · Play Integrity & TempRoot safe

set_perm "$MODPATH/service.sh" 0 0 0755
set_perm "$MODPATH/uninstall.sh" 0 0 0755
set_perm "$MODPATH/action.sh" 0 0 0755
set_perm_recursive "$MODPATH/webroot" 0 0 0755 0644

ui_print "=========================================="
ui_print "  vivo/iQOO Thermal Killer & Clock Unlock"
ui_print "  Version : v2.9.13-unlock (versionCode 42)"
ui_print "  Mode    : 100% RAM Runtime (skip_mount)"
ui_print "  Mới     : WebUI bật/tắt từng tính năng ·"
ui_print "            Khóa trạng thái nhiệt Android"
ui_print "  GitHub  : github.com/huyzxr/vivo-iqoo-thermal-killer"
ui_print "=========================================="
ui_print "  Khởi động lại máy để áp dụng hoàn chỉnh."
ui_print "  Lưu ý: Không khóa min=max liên tục khi"
ui_print "  không có tản nhiệt ngoài (sò lạnh)."
ui_print "=========================================="
