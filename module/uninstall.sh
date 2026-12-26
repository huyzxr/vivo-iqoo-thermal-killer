#!/system/bin/sh
MODDIR=${0%/*}
# Dừng tiến trình nền (nếu còn chạy)
# (SIGKILL: bản chạy qua ksud late-load bỏ qua SIGTERM)
pid=$(cat "$MODDIR/.daemon.lock" 2>/dev/null)
case "$pid" in
  ''|*[!0-9]*) ;;
  *) grep -q "daemon-loop" "/proc/$pid/cmdline" 2>/dev/null && kill -9 "$pid" 2>/dev/null ;;
esac
for pid in $(ps -ef 2>/dev/null | awk '$NF == "--daemon-loop" && $(NF-1) ~ /vivo_iqoo_thermal_killer\/service\.sh$/ {print $2}'); do
  kill -9 "$pid" 2>/dev/null
done
for udir in /system/etc/uepp/plugins/com.ueppp.misc.cpu.UtilPlugin /system_ext/etc/uepp/plugins/com.ueppp.misc.cpu.UtilPlugin /product/etc/uepp/plugins/com.ueppp.misc.cpu.UtilPlugin; do
  [ -d "$udir" ] || continue
  for xml in "$udir"/*.xml; do
    [ -e "$xml" ] || continue
    # gỡ trong namespace của init (bind-mount chặn PEM nằm ở đó) và namespace hiện tại
    if [ -x /system/bin/nsenter ]; then
      n=0; while grep -Fq " $xml " /proc/1/mounts 2>/dev/null && [ $n -lt 5 ]; do
        /system/bin/nsenter -t 1 -m -- umount "$xml" 2>/dev/null; n=$((n+1))
      done
    fi
    umount "$xml" 2>/dev/null
  done
done
# PEM nạp lại cấu hình gốc (tên tiến trình: com.vivo.pem / com.pemPieProcess)
for pid in $(pidof com.vivo.pem com.pemPieProcess 2>/dev/null); do kill "$pid" 2>/dev/null; done
# Bỏ khóa bus bộ nhớ (boost_freq về hw_min)
for b in DDR LLCC L3; do
  d=/sys/devices/system/cpu/bus_dcvs/$b
  [ -r "$d/hw_min_freq" ] && cat "$d/hw_min_freq" > "$d/boost_freq" 2>/dev/null
done
cmd thermalservice reset >/dev/null 2>&1
rm -f /dev/.vivo_tk_uepp_noop.xml /dev/.vivo_tk_stopped_svcs /dev/.vivo_tk_fas_orig /data/adb/.vivo_thermal_killer_clocks /data/adb/.vivo_thermal_killer.conf /data/adb/.vivo_thermal_killer_bus 2>/dev/null
