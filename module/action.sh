#!/system/bin/sh
# Nút "Hành động" trong KernelSU / SukiSU / APatch / Magisk: xem trạng thái nhanh
MODDIR=${0%/*}
SAVED=/data/adb/.vivo_thermal_killer_clocks
KGSL=/sys/class/kgsl/kgsl-3d0

rf() { v=""; [ -r "$1" ] && read -r v < "$1" 2>/dev/null; echo "$v"; }
mhz() { case "$1" in ''|*[!0-9]*) echo "?";; *) echo "$(($1 / 1000))";; esac; }

echo "== vivo/iQOO Thermal Killer $(grep '^version=' "$MODDIR/module.prop" | cut -d= -f2) =="
pid=$(rf "$MODDIR/.daemon.lock")
if [ -n "$pid" ] && grep -q "daemon-loop" "/proc/$pid/cmdline" 2>/dev/null; then
  echo "Tiến trình nền : ĐANG CHẠY (PID $pid)"
else
  echo "Tiến trình nền : KHÔNG CHẠY → đang khởi động lại..."
  sh "$MODDIR/service.sh"
  sleep 1
  echo "                 PID mới $(rf "$MODDIR/.daemon.lock")"
fi

echo ""
echo "-- Xung CPU (MHz): hiện tại | min-max đang áp | đã lưu"
for p in /sys/devices/system/cpu/cpufreq/policy*; do
  n=${p##*/}
  smax=$(grep "^$n=" "$SAVED" 2>/dev/null | cut -d= -f2)
  smin=$(grep "^${n}_min=" "$SAVED" 2>/dev/null | cut -d= -f2)
  echo "$n: $(mhz "$(rf "$p/scaling_cur_freq")") | $(mhz "$(rf "$p/scaling_min_freq")")-$(mhz "$(rf "$p/scaling_max_freq")") | $(mhz "$smin")-$(mhz "$smax")"
done
if [ -d "$KGSL" ]; then
  gcur=$(rf "$KGSL/devfreq/cur_freq")
  case "$gcur" in ''|*[!0-9]*) gcur="?";; *) gcur=$((gcur / 1000000));; esac
  gsmax=$(grep '^gpu_max_mhz=' "$SAVED" 2>/dev/null | cut -d= -f2)
  gsmin=$(grep '^gpu_min_mhz=' "$SAVED" 2>/dev/null | cut -d= -f2)
  echo "GPU    : $gcur | $(rf "$KGSL/min_clock_mhz")-$(rf "$KGSL/max_clock_mhz") | ${gsmin:-?}-${gsmax:-?}"
fi

echo ""
echo "-- Dịch vụ nhiệt"
for s in thermal-engine thermal-engine-v2 poweropt-service vivo-vperf-hal-1-0 vendor.perfservice vendor.vivoperfservice; do
  st=$(getprop "init.svc.$s")
  [ -n "$st" ] && echo "$s: $st"
done

ov=$(dumpsys thermalservice 2>/dev/null | grep -m1 "IsStatusOverride" | cut -d: -f2 | tr -d ' ')
st=$(dumpsys thermalservice 2>/dev/null | grep -m1 "Thermal Status" | cut -d: -f2 | tr -d ' ')
if [ "$ov" = "true" ]; then
  echo "Trạng thái nhiệt Android: ĐÃ KHÓA = ${st:-?} (game không nhận cảnh báo nhiệt)"
else
  echo "Trạng thái nhiệt Android: không khóa, đang = ${st:-?}"
fi

echo ""
echo "-- Nhiệt độ (°C)"
for z in /sys/class/thermal/thermal_zone*; do
  t=$(rf "$z/type")
  case "$t" in
    cpuss-0|cpuss-1|gpuss-0|ddr|msm-skin-therm|quiet_therm)
      v=$(rf "$z/temp")
      case "$v" in ''|*[!0-9]*) ;; *) echo "$t: $((v / 1000))";; esac
      ;;
  esac
done
b=$(rf /sys/class/power_supply/battery/temp)
case "$b" in ''|*[!0-9]*) ;; *) echo "pin: $((b / 10))";; esac

echo ""
echo "-- Log gần nhất"
tail -n 6 "$MODDIR/thermal_killer.log" 2>/dev/null
echo ""
echo "Mẹo: chỉnh xung trong 3C CPU Manager / Scene → module tự lưu & giữ mức đó."
