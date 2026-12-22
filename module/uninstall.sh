#!/system/bin/sh
for udir in /system/etc/uepp/plugins/com.ueppp.misc.cpu.UtilPlugin /system_ext/etc/uepp/plugins/com.ueppp.misc.cpu.UtilPlugin /product/etc/uepp/plugins/com.ueppp.misc.cpu.UtilPlugin; do
  [ -d "$udir" ] || continue
  for xml in "$udir"/*.xml; do
    [ -e "$xml" ] || continue
    umount "$xml" 2>/dev/null
  done
done
rm -f /dev/.vivo_tk_uepp_noop.xml /data/adb/.vivo_thermal_killer_clocks 2>/dev/null
