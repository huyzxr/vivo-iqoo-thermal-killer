#!/system/bin/sh
MODDIR=${0%/*}
# Dừng tiến trình nền (nếu còn chạy)
pid=$(cat "$MODDIR/.daemon.lock" 2>/dev/null)
case "$pid" in
  ''|*[!0-9]*) ;;
  *) grep -q "daemon-loop" "/proc/$pid/cmdline" 2>/dev/null && kill "$pid" 2>/dev/null ;;
esac
for udir in /system/etc/uepp/plugins/com.ueppp.misc.cpu.UtilPlugin /system_ext/etc/uepp/plugins/com.ueppp.misc.cpu.UtilPlugin /product/etc/uepp/plugins/com.ueppp.misc.cpu.UtilPlugin; do
  [ -d "$udir" ] || continue
  for xml in "$udir"/*.xml; do
    [ -e "$xml" ] || continue
    umount "$xml" 2>/dev/null
  done
done
cmd thermalservice reset >/dev/null 2>&1
rm -f /dev/.vivo_tk_uepp_noop.xml /data/adb/.vivo_thermal_killer_clocks 2>/dev/null
