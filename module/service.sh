#!/system/bin/sh
# ============================================================
# Tắt điều khiển nhiệt độ & Mở khóa tùy chỉnh CPU/GPU v2.9.6-unlock
# - 100% thao tác RAM (/sys, /proc, bind-mount RAM, stop service) +
#   skip_mount: KHÔNG đụng phân vùng, khởi động lại là về gốc.
# - Tắt dịch vụ nhiệt & ép xung hệ thống (perf2-hal-1-0, poweropt,
#   thermal-engine, thermal-engine-v2, vivo-vperf-hal-1-0,
#   vendor.perfservice, vendor.vivoperfservice). Bỏ dừng lặp
#   vendor.thermal-hal (lazy AIDL HAL) để tránh spawn-kill mỗi 4s.
# - Tắt & khóa chỉ đọc (root:root 0444) /sys/rsc/fas/enable và
#   /sys/rsc/fas/fla_enable để GameWatch không thể tự hạ trần CPU.
# - v2.9.6:
#   + Vá lỗi get_zygote_pid() bắt nhầm tiến trình con đang fork (gây báo
#     giả soft reboot & tự xóa scaling_min_freq / GPU min_freq): chỉ nhận
#     zygote64/zygote có PPid=1.
#   + Vá lỗi init_valid_freqs()/get_qos_oob_signature() coi mốc boost max
#     (scaling_boost_frequencies), giá trị 9999999 của msm_performance và
#     dòng footer cluster_num là "PEM ghi đè", gây kéo ngược xung của 3C.
#   + Chống lưu nhầm xung đang bị thermal-engine bóp vào SAVED_CLOCKS
#     (kiểm tra cờ thermal/cooling + xác nhận ổn định 2 chu kỳ liên tiếp)
#     và tự khôi phục lại xung đã lưu ngay khi vừa chặn thermal/daemon.
#   + Tách cờ mở khóa sàn/trần msm_performance (chỉ nhả min_freq khi sàn
#     cpu_min_freq thực sự bị kẹt).
#   + Kiểm tra & gỡ trần /proc/sys/walt/sched_fmax_cap mỗi chu kỳ (0 fork,
#     chỉ ghi khi có cụm bị kìm thấp hơn cpuinfo_max_freq).
#   + Tối ưu kill_duplicate_daemons() dùng .daemon.lock + ps -ef (<1s).
# - Tối ưu pin chờ: bật màn hình tuần tra 4s (2s lúc vừa soft reboot),
#   tắt màn hình 45s.
# ============================================================

MODDIR=${0%/*}
LOG="$MODDIR/thermal_killer.log"
LOCK="$MODDIR/.daemon.lock"
SAVED_CLOCKS="/data/adb/.vivo_thermal_killer_clocks"
INTERVAL_ON=4
INTERVAL_BOOT=2
INTERVAL_OFF=45
BOOT_GUARD_SEC=45
CYCLE=0
CAP_RESTORE_NEEDED=0
DAEMON_RESPAWNED=0
COOLING_CLEARED=0
MSM_UNLOCKED_NOW=0
MSM_MIN_UNLOCKED=0
ZYGOTE_CHANGED=0
LAST_ZYGOTE_PID=""
BOOT_GUARD_UNTIL=0
LAST_SAVED_SNAP=""
PENDING_SAVED_SNAP=""
LAST_QOS_OOB=""
VALID_FREQS=""
WAS_OFF=0

UEPP_NOOP_XML="/dev/.vivo_tk_uepp_noop.xml"
SERVICES="perf2-hal-1-0 poweropt-service thermal-engine thermal-engine-v2 vendor.thermal-engine vivo-vperf-hal-1-0 vendor.vivo.hardware.vperf-service vendor.perfservice vendor.vivoperfservice vendor.qti.hardware.perf2-hal-service vendor.qti.hardware.perf-hal-service"

log() {
  msg="$1"
  last=$(tail -1 "$LOG" 2>/dev/null)
  case "$last" in
    *"] $msg") return ;;
  esac
  echo "[$(date '+%m-%d %H:%M:%S')] $msg" >> "$LOG" 2>/dev/null
  size=$(wc -c < "$LOG" 2>/dev/null || echo 0)
  if [ "$size" -gt 65536 ]; then
    tail -c 32768 "$LOG" > "$LOG.tmp" 2>/dev/null && mv "$LOG.tmp" "$LOG" 2>/dev/null
  fi
}

uptime_sec() {
  up=$(cut -d. -f1 /proc/uptime 2>/dev/null)
  case "$up" in
    ''|*[!0-9]*) echo 0 ;;
    *) echo "$up" ;;
  esac
}

is_init_zygote_pid() {
  p="$1"
  [ -n "$p" ] && [ -r "/proc/$p/status" ] || return 1
  ppid=""
  while IFS= read -r ln; do
    case "$ln" in
      PPid:*)
        ppid=${ln#PPid:}
        ppid=${ppid#"${ppid%%[! 	]*}"}
        break
        ;;
    esac
  done < "/proc/$p/status"
  [ "$ppid" = "1" ] || return 1
  cmd=$(tr '\0' ' ' < "/proc/$p/cmdline" 2>/dev/null)
  case "$cmd" in
    zygote64*|zygote*) return 0 ;;
  esac
  return 1
}

get_zygote_pid() {
  # Đường nhanh: nếu zygote trước đó vẫn sống với PPid=1 thì chắc chắn chưa soft reboot
  if is_init_zygote_pid "$LAST_ZYGOTE_PID"; then
    echo "$LAST_ZYGOTE_PID"
    return 0
  fi
  for zname in zygote64 zygote; do
    for zp in $(pidof "$zname" 2>/dev/null); do
      if is_init_zygote_pid "$zp"; then
        echo "$zp"
        return 0
      fi
    done
  done
  return 0
}

is_screen_on() {
  for b in /sys/class/backlight/*/brightness /sys/class/leds/lcd-backlight/brightness; do
    [ -r "$b" ] || continue
    val=$(cat "$b" 2>/dev/null)
    case "$val" in
      ''|*[!0-9]*) continue ;;
      0) return 1 ;;
      *) return 0 ;;
    esac
  done
  if [ -r /sys/class/drm/card0-DSI-1/dpms ]; then
    dpms=$(cat /sys/class/drm/card0-DSI-1/dpms 2>/dev/null)
    [ "$dpms" = "On" ] && return 0 || return 1
  fi
  return 0
}

stop_services() {
  for s in $SERVICES; do
    st=$(getprop "init.svc.$s" 2>/dev/null)
    if [ "$st" = "running" ] || [ "$st" = "restarting" ]; then
      stop "$s" 2>/dev/null
      setprop ctl.stop "$s" 2>/dev/null
      log "Đã dừng dịch vụ: $s"
      DAEMON_RESPAWNED=1
    fi
  done
  if [ "$CYCLE" -eq 1 ] || [ "$DAEMON_RESPAWNED" -eq 1 ]; then
    setprop ctl.interface_stop vendor.vivo.hardware.vperf@1.0::IVPerf/default 2>/dev/null
  fi
}

kill_thermal_engine_v2() {
  pids=$(pidof thermal-engine-v2 2>/dev/null)
  [ -n "$pids" ] || return 0
  for pid in $pids; do
    [ "$pid" = "$$" ] && continue
    kill "$pid" 2>/dev/null
    sleep 0.05
    [ -e "/proc/$pid" ] && kill -9 "$pid" 2>/dev/null
    log "Đã dừng thermal-engine-v2 PID=$pid"
    DAEMON_RESPAWNED=1
  done
}

write_val() {
  node="$1"
  val="$2"
  [ -e "$node" ] || return 0
  chmod 0664 "$node" 2>/dev/null
  printf '%s\n' "$val" > "$node" 2>/dev/null
}

clear_target_cooling() {
  COOLING_CLEARED=0
  for node in /sys/class/thermal/cooling_device*; do
    [ -f "$node/cur_state" ] || continue
    type=$(cat "$node/type" 2>/dev/null)
    case "$type" in
      *chg*|*charger*|*battery*|*usb*|*bcl*)
        continue
        ;;
    esac
    state=$(cat "$node/cur_state" 2>/dev/null)
    if [ -n "$state" ] && [ "$state" != "0" ]; then
      write_val "$node/cur_state" 0
      COOLING_CLEARED=1
    fi
  done

  if [ -f /sys/class/kgsl/kgsl-3d0/thermal_pwrlevel ]; then
    state=$(cat /sys/class/kgsl/kgsl-3d0/thermal_pwrlevel 2>/dev/null)
    if [ -n "$state" ] && [ "$state" != "0" ]; then
      write_val /sys/class/kgsl/kgsl-3d0/thermal_pwrlevel 0
      COOLING_CLEARED=1
    fi
  fi
  if [ -f /sys/class/kgsl/kgsl-3d0/throttling ]; then
    state=$(cat /sys/class/kgsl/kgsl-3d0/throttling 2>/dev/null)
    if [ -n "$state" ] && [ "$state" != "0" ]; then
      write_val /sys/class/kgsl/kgsl-3d0/throttling 0
      COOLING_CLEARED=1
    fi
  fi
}

has_active_thermal_throttle() {
  for s in thermal-engine thermal-engine-v2 vendor.thermal-engine; do
    st=$(getprop "init.svc.$s" 2>/dev/null)
    if [ "$st" = "running" ] || [ "$st" = "restarting" ]; then
      return 0
    fi
  done
  [ -n "$(pidof thermal-engine-v2 2>/dev/null)" ] && return 0

  for node in /sys/class/thermal/cooling_device*; do
    [ -f "$node/cur_state" ] || continue
    type=$(cat "$node/type" 2>/dev/null)
    case "$type" in
      *chg*|*charger*|*battery*|*usb*|*bcl*)
        continue
        ;;
    esac
    state=$(cat "$node/cur_state" 2>/dev/null)
    if [ -n "$state" ] && [ "$state" != "0" ]; then
      return 0
    fi
  done

  if [ -f /sys/class/kgsl/kgsl-3d0/thermal_pwrlevel ]; then
    state=$(cat /sys/class/kgsl/kgsl-3d0/thermal_pwrlevel 2>/dev/null)
    [ -n "$state" ] && [ "$state" != "0" ] && return 0
  fi
  if [ -f /sys/class/kgsl/kgsl-3d0/throttling ]; then
    state=$(cat /sys/class/kgsl/kgsl-3d0/throttling 2>/dev/null)
    [ -n "$state" ] && [ "$state" != "0" ] && return 0
  fi
  return 1
}

unlock_msm_performance() {
  MSM_UNLOCKED_NOW=0
  MSM_MIN_UNLOCKED=0
  for dir in /sys/kernel/msm_performance/parameters /sys/module/msm_performance/parameters; do
    [ -d "$dir" ] || continue

    node="$dir/cpu_max_freq"
    if [ -e "$node" ]; then
      cur=$(cat "$node" 2>/dev/null)
      need_max=0
      for pair in $cur; do
        c=${pair%%:*}
        f=${pair#*:}
        case "$c" in ''|*[!0-9]*) continue ;; esac
        case "$f" in ''|*[!0-9]*) continue ;; esac
        hw_max=$(cat "/sys/devices/system/cpu/cpu$c/cpufreq/cpuinfo_max_freq" 2>/dev/null)
        case "$hw_max" in ''|*[!0-9]*) hw_max=0 ;; esac
        if [ "$hw_max" -gt 0 ] && [ "${#f}" -le 9 ] && [ "$f" -lt "$hw_max" ]; then
          need_max=1
          break
        fi
      done
      if [ "$need_max" -eq 1 ] || [ "$CYCLE" -eq 1 ]; then
        val=""
        for c in 0 1 2 3 4 5 6 7; do
          [ -d "/sys/devices/system/cpu/cpu$c" ] || continue
          if [ -n "$val" ]; then
            val="$val $c:9999999"
          else
            val="$c:9999999"
          fi
        done
        if [ -n "$val" ]; then
          write_val "$node" "$val"
          if [ "$need_max" -eq 1 ]; then
            MSM_UNLOCKED_NOW=1
            log "Đã gỡ khóa trần msm_performance ($node): $cur"
          fi
        fi
      fi
    fi

    node="$dir/cpu_min_freq"
    if [ -e "$node" ]; then
      cur=$(cat "$node" 2>/dev/null)
      need_min=0
      for pair in $cur; do
        f=${pair#*:}
        case "$f" in ''|*[!0-9]*) continue ;; esac
        if [ "${#f}" -gt 9 ] || [ "$f" -gt 0 ]; then
          need_min=1
          break
        fi
      done
      if [ "$need_min" -eq 1 ] || [ "$CYCLE" -eq 1 ]; then
        val=""
        for c in 0 1 2 3 4 5 6 7; do
          [ -d "/sys/devices/system/cpu/cpu$c" ] || continue
          if [ -n "$val" ]; then
            val="$val $c:0"
          else
            val="$c:0"
          fi
        done
        if [ -n "$val" ]; then
          write_val "$node" "$val"
          if [ "$need_min" -eq 1 ]; then
            MSM_UNLOCKED_NOW=1
            MSM_MIN_UNLOCKED=1
            log "Đã gỡ khóa sàn msm_performance ($node): $cur"
          fi
        fi
      fi
    fi
  done
}

prepare_cpu_gpu_nodes() {
  for policy in /sys/devices/system/cpu/cpufreq/policy*; do
    [ -d "$policy" ] || continue
    chmod 0664 "$policy/scaling_max_freq" "$policy/scaling_min_freq" "$policy/scaling_governor" 2>/dev/null
  done

  kgsl=/sys/class/kgsl/kgsl-3d0
  if [ -d "$kgsl" ]; then
    chmod 0664 "$kgsl/max_clock_mhz" "$kgsl/min_clock_mhz" "$kgsl/devfreq/max_freq" "$kgsl/devfreq/min_freq" "$kgsl/devfreq/governor" 2>/dev/null
  fi
}

get_gpu_hw_max_hz() {
  kgsl=/sys/class/kgsl/kgsl-3d0
  max_hz=0
  for f in $(cat "$kgsl/gpu_available_frequencies" "$kgsl/devfreq/available_frequencies" 2>/dev/null); do
    case "$f" in
      ''|*[!0-9]*) continue ;;
    esac
    [ "$f" -gt "$max_hz" ] && max_hz="$f"
  done
  echo "$max_hz"
}

build_clocks_snapshot() {
  snap=""
  for policy in /sys/devices/system/cpu/cpufreq/policy*; do
    [ -d "$policy" ] || continue
    pname=${policy##*/}
    cur_max=$(cat "$policy/scaling_max_freq" 2>/dev/null)
    case "$cur_max" in
      ''|*[!0-9]*) continue ;;
    esac
    snap="${snap}${pname}=${cur_max}
"
  done
  kgsl=/sys/class/kgsl/kgsl-3d0
  if [ -d "$kgsl" ]; then
    g_mhz=$(cat "$kgsl/max_clock_mhz" 2>/dev/null)
    g_hz=$(cat "$kgsl/devfreq/max_freq" 2>/dev/null)
    case "$g_mhz" in
      ''|*[!0-9]*) ;;
      *) snap="${snap}gpu_max_mhz=${g_mhz}
" ;;
    esac
    case "$g_hz" in
      ''|*[!0-9]*) ;;
      *) snap="${snap}gpu_max_hz=${g_hz}
" ;;
    esac
  fi
  printf '%s' "$snap"
}

has_any_custom_cap_active() {
  for policy in /sys/devices/system/cpu/cpufreq/policy*; do
    [ -d "$policy" ] || continue
    hw_max=$(cat "$policy/cpuinfo_max_freq" 2>/dev/null)
    cur_max=$(cat "$policy/scaling_max_freq" 2>/dev/null)
    case "$hw_max" in ''|*[!0-9]*) continue ;; esac
    case "$cur_max" in ''|*[!0-9]*) continue ;; esac
    [ "$cur_max" -lt "$hw_max" ] && return 0
  done
  kgsl=/sys/class/kgsl/kgsl-3d0
  if [ -d "$kgsl" ]; then
    hw_hz=$(get_gpu_hw_max_hz)
    cur_hz=$(cat "$kgsl/devfreq/max_freq" 2>/dev/null)
    case "$hw_hz" in ''|*[!0-9]*) hw_hz=0 ;; esac
    case "$cur_hz" in ''|*[!0-9]*) cur_hz=0 ;; esac
    [ "$hw_hz" -gt 0 ] && [ "$cur_hz" -gt 0 ] && [ "$cur_hz" -lt "$hw_hz" ] && return 0
  fi
  return 1
}

save_current_clocks() {
  immediate="$1"
  snap=$(build_clocks_snapshot)
  [ -n "$snap" ] || return 0
  if [ "$snap" = "$LAST_SAVED_SNAP" ]; then
    PENDING_SAVED_SNAP=""
    return 0
  fi
  if has_active_thermal_throttle; then
    PENDING_SAVED_SNAP=""
    return 0
  fi
  # Xác nhận ổn định 2 chu kỳ liên tiếp (trừ khi lưu khởi tạo immediate=1) để tránh lưu nhầm nhịp bóp nhiệt thoảng qua
  if [ "$immediate" != "1" ] && [ "$snap" != "$PENDING_SAVED_SNAP" ]; then
    PENDING_SAVED_SNAP="$snap"
    return 0
  fi
  PENDING_SAVED_SNAP=""
  printf '%s\n' "$snap" > "$SAVED_CLOCKS.tmp" 2>/dev/null && mv "$SAVED_CLOCKS.tmp" "$SAVED_CLOCKS" 2>/dev/null
  LAST_SAVED_SNAP="$snap"
  one_line=$(printf '%s' "$snap" | tr '\n' ' ')
  log "Đã lưu mức xung tự chỉnh: $one_line"
}

restore_saved_clocks() {
  force_all="$1"
  reason="${2:-soft reboot}"
  RESTORED_ANY=0
  [ -r "$SAVED_CLOCKS" ] || return 0
  restored=""
  while IFS='=' read -r k v; do
    [ -n "$k" ] && [ -n "$v" ] || continue
    case "$v" in
      ''|*[!0-9]*) continue ;;
    esac
    case "$k" in
      policy*)
        p="/sys/devices/system/cpu/cpufreq/$k"
        [ -d "$p" ] || continue
        hw_max=$(cat "$p/cpuinfo_max_freq" 2>/dev/null)
        hw_min=$(cat "$p/cpuinfo_min_freq" 2>/dev/null)
        cur_max=$(cat "$p/scaling_max_freq" 2>/dev/null)
        case "$hw_max" in ''|*[!0-9]*) continue ;; esac
        case "$hw_min" in ''|*[!0-9]*) continue ;; esac
        case "$cur_max" in ''|*[!0-9]*) continue ;; esac
        [ "$v" -ge "$hw_min" ] && [ "$v" -le "$hw_max" ] || continue
        [ "$cur_max" -eq "$v" ] && continue
        # Nếu đang bị hệ thống đẩy lên trần hw_max hoặc vừa soft reboot/respawn daemon thì áp lại
        if [ "$force_all" = "1" ] || [ "$cur_max" -ge "$hw_max" ]; then
          chmod 0664 "$p/scaling_max_freq" 2>/dev/null
          printf '%s\n' "$v" > "$p/scaling_max_freq" 2>/dev/null
          restored="${restored}${k}:${cur_max}->${v} "
        fi
        ;;
      gpu_max_mhz)
        kgsl=/sys/class/kgsl/kgsl-3d0
        [ -f "$kgsl/max_clock_mhz" ] || continue
        hw_hz=$(get_gpu_hw_max_hz)
        hw_mhz=$((hw_hz / 1000000))
        cur_mhz=$(cat "$kgsl/max_clock_mhz" 2>/dev/null)
        case "$cur_mhz" in
          ''|*[!0-9]*) continue ;;
        esac
        [ "$v" -gt 0 ] && [ "$cur_mhz" -ne "$v" ] || continue
        if [ "$force_all" = "1" ] || { [ "$hw_mhz" -gt 0 ] && [ "$cur_mhz" -ge "$hw_mhz" ]; }; then
          chmod 0664 "$kgsl/max_clock_mhz" 2>/dev/null
          printf '%s\n' "$v" > "$kgsl/max_clock_mhz" 2>/dev/null
          restored="${restored}gpu_mhz:${cur_mhz}->${v} "
        fi
        ;;
      gpu_max_hz)
        kgsl=/sys/class/kgsl/kgsl-3d0
        [ -f "$kgsl/devfreq/max_freq" ] || continue
        hw_hz=$(get_gpu_hw_max_hz)
        cur_hz=$(cat "$kgsl/devfreq/max_freq" 2>/dev/null)
        case "$cur_hz" in
          ''|*[!0-9]*) continue ;;
        esac
        [ "$v" -gt 0 ] && [ "$cur_hz" -ne "$v" ] || continue
        if [ "$force_all" = "1" ] || { [ "$hw_hz" -gt 0 ] && [ "$cur_hz" -ge "$hw_hz" ]; }; then
          chmod 0664 "$kgsl/devfreq/max_freq" 2>/dev/null
          printf '%s\n' "$v" > "$kgsl/devfreq/max_freq" 2>/dev/null
          restored="${restored}gpu_hz:${cur_hz}->${v} "
        fi
        ;;
    esac
  done < "$SAVED_CLOCKS"
  if [ -n "$restored" ]; then
    RESTORED_ANY=1
    log "Đã khôi phục xung ($reason): $restored"
  fi
}

release_stuck_min_boost() {
  # Nhả boot-boost còn kẹt lại khi perf / thermal daemon bị dừng lúc soft reboot
  for node in /sys/kernel/msm_performance/parameters/cpu_min_freq /sys/module/msm_performance/parameters/cpu_min_freq; do
    [ -e "$node" ] || continue
    val=""
    for c in 0 1 2 3 4 5 6 7; do
      [ -d "/sys/devices/system/cpu/cpu$c" ] || continue
      if [ -n "$val" ]; then
        val="$val $c:0"
      else
        val="$c:0"
      fi
    done
    [ -n "$val" ] && write_val "$node" "$val"
  done

  if [ -e /proc/sys/walt/sched_boost ]; then
    sb=$(cat /proc/sys/walt/sched_boost 2>/dev/null)
    if [ -n "$sb" ] && [ "$sb" != "0" ]; then
      write_val /proc/sys/walt/sched_boost 0
      log "Đã nhả walt/sched_boost: $sb->0"
    fi
  fi

  released_cpu=0
  for policy in /sys/devices/system/cpu/cpufreq/policy*; do
    [ -d "$policy" ] || continue
    min=$(cat "$policy/cpuinfo_min_freq" 2>/dev/null)
    cur_min=$(cat "$policy/scaling_min_freq" 2>/dev/null)
    case "$min" in
      ''|*[!0-9]*) continue ;;
    esac
    case "$cur_min" in
      ''|*[!0-9]*) cur_min=0 ;;
    esac
    if [ "$cur_min" -gt "$min" ]; then
      chmod 0664 "$policy/scaling_min_freq" 2>/dev/null
      printf '%s\n' "$min" > "$policy/scaling_min_freq" 2>/dev/null
      released_cpu=1
    fi
  done
  [ "$released_cpu" -eq 1 ] && log "Đã nhả scaling_min_freq bị kẹt boot-boost về mức tối thiểu"

  kgsl=/sys/class/kgsl/kgsl-3d0
  if [ -d "$kgsl" ]; then
    min_hz=0
    for f in $(cat "$kgsl/gpu_available_frequencies" "$kgsl/devfreq/available_frequencies" 2>/dev/null); do
      case "$f" in
        ''|*[!0-9]*) continue ;;
      esac
      [ "$f" -gt 0 ] || continue
      if [ "$min_hz" -eq 0 ] || [ "$f" -lt "$min_hz" ]; then
        min_hz="$f"
      fi
    done
    if [ "$min_hz" -gt 0 ]; then
      min_mhz=$((min_hz / 1000000))
      cur_gpu_min=$(cat "$kgsl/devfreq/min_freq" 2>/dev/null)
      case "$cur_gpu_min" in
        ''|*[!0-9]*) cur_gpu_min=0 ;;
      esac
      if [ "$cur_gpu_min" -gt "$min_hz" ]; then
        chmod 0664 "$kgsl/min_clock_mhz" "$kgsl/devfreq/min_freq" 2>/dev/null
        printf '%s\n' "$min_mhz" > "$kgsl/min_clock_mhz" 2>/dev/null
        printf '%s\n' "$min_hz" > "$kgsl/devfreq/min_freq" 2>/dev/null
        log "Đã nhả GPU min_freq bị kẹt: ${min_mhz}MHz (${min_hz}Hz)"
      fi
    fi
  fi
}

disable_and_lock_rsc_fas() {
  for node in /sys/rsc/fas/enable /sys/rsc/fas/fla_enable; do
    [ -e "$node" ] || continue
    before=$(cat "$node" 2>/dev/null)
    if [ "$before" != "0" ]; then
      write_val "$node" 0
      after=$(cat "$node" 2>/dev/null)
      if [ "$after" = "0" ]; then
        log "Đã tắt & khóa $node: $before->0 (0444)"
        CAP_RESTORE_NEEDED=1
      fi
    fi
    # Khóa chỉ đọc thuộc root để GameWatch/system không thể tự bật lại FAS/FLA
    chown root:root "$node" 2>/dev/null
    chmod 0444 "$node" 2>/dev/null
  done

  node=/sys/rsc/fas/fla_min_cap_guarantee
  if [ -e "$node" ]; then
    before=$(cat "$node" 2>/dev/null)
    if [ "$before" != "1000" ]; then
      write_val "$node" 1000
      CAP_RESTORE_NEEDED=1
    fi
    chown root:root "$node" 2>/dev/null
    chmod 0444 "$node" 2>/dev/null
  fi
}

disable_walt_pause() {
  node=/proc/sys/walt/sched_sbt_pause_cpus
  [ -e "$node" ] || return 0
  sbt_enable=$(cat /proc/sys/walt/sched_sbt_enable 2>/dev/null)
  [ "$sbt_enable" = "0" ] && return 0
  before=$(cat "$node" 2>/dev/null)
  [ "$before" = "0" ] && return 0
  chmod 0644 "$node" 2>/dev/null
  printf '%s\n' 0 > "$node" 2>/dev/null
}

restore_walt_fmax_cap() {
  node=/proc/sys/walt/sched_fmax_cap
  [ -e "$node" ] || return 0
  cur_vals=$(cat "$node" 2>/dev/null)
  [ -n "$cur_vals" ] || return 0
  set -- $cur_vals
  caps=""
  need_restore=0
  for policy in /sys/devices/system/cpu/cpufreq/policy*; do
    [ -d "$policy" ] || continue
    max=$(cat "$policy/cpuinfo_max_freq" 2>/dev/null)
    case "$max" in ''|*[!0-9]*) continue ;; esac
    if [ -n "$caps" ]; then
      caps="$caps $max"
    else
      caps="$max"
    fi
    cur_i="$1"
    [ "$#" -gt 0 ] && shift
    case "$cur_i" in
      ''|*[!0-9]*) ;;
      *) [ "$cur_i" -lt "$max" ] && need_restore=1 ;;
    esac
  done
  [ "$need_restore" -eq 1 ] || return 0
  chmod 0644 "$node" 2>/dev/null
  printf '%s\n' "$caps" > "$node" 2>/dev/null
}

init_valid_freqs() {
  VALID_FREQS=" "
  for policy in /sys/devices/system/cpu/cpufreq/policy*; do
    [ -d "$policy" ] || continue
    for fnode in scaling_available_frequencies scaling_boost_frequencies cpuinfo_max_freq cpuinfo_min_freq; do
      [ -r "$policy/$fnode" ] || continue
      for f in $(cat "$policy/$fnode" 2>/dev/null); do
        case "$f" in
          ''|*[!0-9]*) continue ;;
        esac
        case "$VALID_FREQS" in
          *" $f "*) ;;
          *) VALID_FREQS="${VALID_FREQS}${f} " ;;
        esac
      done
    done
  done
}

get_qos_oob_signature() {
  node=/sys/rsc/fas/fla_freq_qos_req
  [ -r "$node" ] || return 0
  [ -n "$VALID_FREQS" ] || init_valid_freqs
  oob=""
  while IFS= read -r line; do
    # Chỉ đọc các dòng plist node bắt đầu bằng '(' (bỏ header platform_maxfreq & footer cluster_num)
    case "$line" in
      '('*) ;;
      *) continue ;;
    esac
    val=""
    for w in $line; do
      val="$w"
    done
    case "$val" in
      ''|*[!0-9]*|0|2147483647|9999999) continue ;;
    esac
    case "$VALID_FREQS" in
      *" $val "*) continue ;;
      *) oob="${oob}${val}," ;;
    esac
  done < "$node"
  printf '%s' "$oob"
}

disable_uepp_cpu_util_plugin() {
  target_dirs="/system/etc/uepp/plugins/com.ueppp.misc.cpu.UtilPlugin /system_ext/etc/uepp/plugins/com.ueppp.misc.cpu.UtilPlugin /product/etc/uepp/plugins/com.ueppp.misc.cpu.UtilPlugin"
  found_xml=""
  for udir in $target_dirs; do
    [ -d "$udir" ] || continue
    for xml in "$udir"/*.xml; do
      [ -f "$xml" ] || continue
      found_xml="$xml"
      break
    done
    [ -n "$found_xml" ] && break
  done
  [ -n "$found_xml" ] || return 0

  noop="$UEPP_NOOP_XML"
  if [ ! -f "$noop" ]; then
    cat > "$noop" 2>/dev/null <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<group __id__="com.ueppp.misc.cpu.UtilPlugin"
    __ver__="1">
    <group __id__="working_mode_cpu_config">
        <group __id__="scaling_max_freq"/>
    </group>
</group>
EOF
    if [ ! -f "$noop" ]; then
      noop="$MODDIR/.uepp_noop.xml"
      cat > "$noop" 2>/dev/null <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<group __id__="com.ueppp.misc.cpu.UtilPlugin"
    __ver__="1">
    <group __id__="working_mode_cpu_config">
        <group __id__="scaling_max_freq"/>
    </group>
</group>
EOF
    fi
    [ -f "$noop" ] || return 0
    chown 0:0 "$noop" 2>/dev/null
    chmod 0644 "$noop" 2>/dev/null
    chcon --reference="$found_xml" "$noop" 2>/dev/null || chcon u:object_r:system_file:s0 "$noop" 2>/dev/null
  fi

  mounted_any=0
  for udir in $target_dirs; do
    [ -d "$udir" ] || continue
    for xml in "$udir"/*.xml; do
      [ -f "$xml" ] || continue
      if grep -Fq " $xml " /proc/mounts 2>/dev/null; then
        continue
      fi
      if mount -o bind "$noop" "$xml" 2>/dev/null || mount --bind "$noop" "$xml" 2>/dev/null; then
        mounted_any=1
      fi
    done
  done

  if [ "$mounted_any" -eq 1 ]; then
    log "Đã chặn com.ueppp.misc.cpu.UtilPlugin (bind-mount RAM)"
    pem_pids=$(pidof com.vivo.pem 2>/dev/null)
    for ppid in $pem_pids; do
      kill "$ppid" 2>/dev/null
    done
    [ -n "$pem_pids" ] && log "Đã tải lại com.vivo.pem để ngừng tự ghi đè xung CPU"
  fi
}

kill_duplicate_daemons() {
  if [ -r "$LOCK" ]; then
    old_pid=$(cat "$LOCK" 2>/dev/null)
    case "$old_pid" in
      ''|*[!0-9]*) ;;
      *)
        if [ "$old_pid" != "$$" ] && [ -r "/proc/$old_pid/cmdline" ]; then
          old_cmd=$(tr '\0' ' ' < "/proc/$old_pid/cmdline" 2>/dev/null)
          case "$old_cmd" in
            *"vivo_iqoo_thermal_killer/service.sh"*"--daemon-loop"*)
              kill "$old_pid" 2>/dev/null
              ;;
          esac
        fi
        ;;
    esac
  fi
  for pid in $(ps -ef 2>/dev/null | awk '/vivo_iqoo_thermal_killer\/service\.sh/ && /--daemon-loop/ {print $2}'); do
    [ "$pid" = "$$" ] && continue
    kill "$pid" 2>/dev/null
  done
}

run_cycle() {
  CYCLE=$((CYCLE + 1))
  CAP_RESTORE_NEEDED=0
  DAEMON_RESPAWNED=0
  COOLING_CLEARED=0
  ZYGOTE_CHANGED=0

  now_up=$(uptime_sec)
  cur_zp=$(get_zygote_pid)
  if [ -n "$cur_zp" ]; then
    if [ -n "$LAST_ZYGOTE_PID" ] && [ "$cur_zp" != "$LAST_ZYGOTE_PID" ]; then
      ZYGOTE_CHANGED=1
      log "Phát hiện khởi động lại mềm (zygote: $LAST_ZYGOTE_PID->$cur_zp)"
    fi
    LAST_ZYGOTE_PID="$cur_zp"
  fi

  stop_services
  kill_thermal_engine_v2
  if [ "$CYCLE" -eq 1 ] || [ "$ZYGOTE_CHANGED" -eq 1 ]; then
    disable_uepp_cpu_util_plugin
  fi
  disable_and_lock_rsc_fas
  disable_walt_pause
  restore_walt_fmax_cap
  clear_target_cooling

  # Lớp dự phòng: nhận diện dấu vân tay ngoài bảng (4000000/5000000/614400) trong fla_freq_qos_req
  PEM_OVERRIDE=0
  cur_oob=$(get_qos_oob_signature)
  if [ "$CYCLE" -gt 1 ] && [ -n "$cur_oob" ] && [ "$cur_oob" != "$LAST_QOS_OOB" ]; then
    PEM_OVERRIDE=1
    log "Phát hiện PEM/hệ thống ghi đè xung ngoài bảng (freq_qos=$cur_oob)"
  fi
  LAST_QOS_OOB="$cur_oob"

  # Chỉ mở cửa sổ BOOT_GUARD khi thực sự khởi động lại mềm (ZYGOTE_CHANGED=1)
  if [ "$ZYGOTE_CHANGED" -eq 1 ]; then
    new_until=$((now_up + BOOT_GUARD_SEC))
    [ "$new_until" -gt "$BOOT_GUARD_UNTIL" ] && BOOT_GUARD_UNTIL="$new_until"
  fi

  # Luôn kiểm tra & nhả khóa sàn/trần msm_performance mỗi chu kỳ (chỉ ghi khi phát hiện bị kẹt)
  unlock_msm_performance

  if [ "$CYCLE" -eq 1 ] || [ "$CAP_RESTORE_NEEDED" -eq 1 ] || [ "$DAEMON_RESPAWNED" -eq 1 ] || [ "$COOLING_CLEARED" -eq 1 ] || [ "$ZYGOTE_CHANGED" -eq 1 ] || [ "$MSM_UNLOCKED_NOW" -eq 1 ]; then
    prepare_cpu_gpu_nodes
  fi

  # Nhả boot-boost scaling_min_freq khi khởi động lại mềm, lần chạy đầu tiên hoặc vừa gỡ khóa sàn msm_performance
  if [ "$CYCLE" -eq 1 ] || [ "$ZYGOTE_CHANGED" -eq 1 ] || [ "$MSM_MIN_UNLOCKED" -eq 1 ]; then
    release_stuck_min_boost
  fi

  INTERFERED=0
  if [ "$DAEMON_RESPAWNED" -eq 1 ] || [ "$COOLING_CLEARED" -eq 1 ] || [ "$CAP_RESTORE_NEEDED" -eq 1 ] || [ "$MSM_UNLOCKED_NOW" -eq 1 ]; then
    INTERFERED=1
  fi

  if [ "$CYCLE" -eq 1 ]; then
    if [ -f "$SAVED_CLOCKS" ]; then
      # Chỉ kéo lại các cụm đang bị đẩy về trần hw_max; nếu đang giữ mức tùy chỉnh thì giữ nguyên
      restore_saved_clocks 0 "khởi chạy"
      if [ "$RESTORED_ANY" -eq 1 ] || ! has_any_custom_cap_active; then
        new_until=$((now_up + BOOT_GUARD_SEC))
        [ "$new_until" -gt "$BOOT_GUARD_UNTIL" ] && BOOT_GUARD_UNTIL="$new_until"
      elif [ "$INTERFERED" -eq 0 ]; then
        save_current_clocks 1
      fi
    elif [ "$INTERFERED" -eq 0 ] && has_any_custom_cap_active; then
      save_current_clocks 1
    fi
    LAST_QOS_OOB=$(get_qos_oob_signature)
  elif [ -f "$SAVED_CLOCKS" ]; then
    if [ "$ZYGOTE_CHANGED" -eq 1 ]; then
      PENDING_SAVED_SNAP=""
      restore_saved_clocks 1 "soft reboot"
      LAST_QOS_OOB=$(get_qos_oob_signature)
    elif [ "$PEM_OVERRIDE" -eq 1 ]; then
      PENDING_SAVED_SNAP=""
      restore_saved_clocks 1 "chặn PEM"
      LAST_QOS_OOB=$(get_qos_oob_signature)
    elif [ "$INTERFERED" -eq 1 ]; then
      # Vừa dừng daemon / xóa cooling / gỡ msm_performance: tuyệt đối không lưu xung bị bóp, khôi phục xung đã lưu
      PENDING_SAVED_SNAP=""
      restore_saved_clocks 1 "chặn thermal/daemon"
      LAST_QOS_OOB=$(get_qos_oob_signature)
    elif [ "$now_up" -lt "$BOOT_GUARD_UNTIL" ]; then
      # Trong cửa sổ 45s sau boot/soft reboot: chỉ kéo lại nếu hệ thống đẩy về trần hw_max
      restore_saved_clocks 0 "bảo vệ boot"
    else
      # Chạy bình thường ngoài cửa sổ boot: luôn tôn trọng & tự lưu mức xung bạn đặt trong 3C / Scene (sau 2 chu kỳ sạch)
      save_current_clocks 0
    fi
  elif [ "$INTERFERED" -eq 0 ] && [ "$now_up" -ge "$BOOT_GUARD_UNTIL" ]; then
    save_current_clocks 0
  else
    PENDING_SAVED_SNAP=""
  fi

  topt=$(getprop sys.game.touch.opt.enable 2>/dev/null)
  [ "$topt" = "1" ] || setprop sys.game.touch.opt.enable 1 2>/dev/null
}

if [ "$1" = "--once" ]; then
  run_cycle
  exit 0
fi

if [ "$1" = "--daemon-loop" ]; then
  echo -1000 > /proc/self/oom_score_adj 2>/dev/null
  [ -r "$SAVED_CLOCKS" ] && LAST_SAVED_SNAP=$(cat "$SAVED_CLOCKS" 2>/dev/null)
  log "Khởi chạy v2.9.6-unlock PID=$$ (bật màn: ${INTERVAL_ON}s | tắt màn: ${INTERVAL_OFF}s)"
  run_cycle
  while :; do
    if is_screen_on; then
      WAS_OFF=0
      run_cycle
      now_up=$(uptime_sec)
      if [ "$now_up" -lt "$BOOT_GUARD_UNTIL" ]; then
        sleep "$INTERVAL_BOOT"
      else
        sleep "$INTERVAL_ON"
      fi
    else
      WAS_OFF=1
      sleep "$INTERVAL_OFF"
    fi
  done
fi

kill_duplicate_daemons
nohup sh "$0" --daemon-loop </dev/null >/dev/null 2>&1 &
echo $! > "$LOCK"
log "Tiến trình nền v2.9.6-unlock đang chạy PID=$(cat "$LOCK" 2>/dev/null)"
