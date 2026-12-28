#!/system/bin/sh
# ============================================================
# Tắt điều khiển nhiệt độ & Mở khóa tùy chỉnh CPU/GPU v2.9.17-unlock
# - 100% thao tác RAM (/sys, /proc, bind-mount RAM, stop service) +
#   skip_mount: KHÔNG đụng phân vùng, khởi động lại là về gốc.
# - Tắt dịch vụ nhiệt & ép xung hệ thống (perf2-hal-1-0, poweropt,
#   thermal-engine, thermal-engine-v2, vivo-vperf-hal-1-0 (xem v2.9.16),
#   vendor.perfservice, vendor.vivoperfservice). Bỏ dừng lặp
#   vendor.thermal-hal (lazy AIDL HAL) để tránh spawn-kill mỗi 4s.
# - Tắt & khóa chỉ đọc /sys/rsc/fas/{enable,fla_enable,fla_min_cap_guarantee}.
# - v2.9.17: WebUI ghi chú rõ cho mọi công tắc (làm gì / tắt thì sao); công tắc tăng tốc xếp cuối, mặc định tắt.
# - v2.9.16: công tắc boost_service: để riêng dịch vụ tăng tốc của vivo (vivo-vperf-hal-1-0)
#   chạy trong khi dịch vụ nhiệt vẫn bị dừng; không kéo xuống sàn xung nó vừa nâng.
# - v2.9.15: tắt màn hình vẫn xem màn hình mỗi 2 giây → bật màn hình là khóa bus / áp xung lại ngay.
# - v2.9.14: --save-clocks cho app OriginManager (lưu đúng mức người dùng chọn);
#   --bus-lock: khóa DDR/LLCC/L3 ở mức cao nhất (thả khi tắt màn hình / Tiết kiệm);
#   app chỉnh xung khác phải giữ nguyên mức 2 chu kỳ (~4s) mới lưu.
# - v2.9.13: nút chuyển nhanh chế độ Chơi game / Tiết kiệm (--profile);
#   gỡ chặn PEM làm trong namespace mount của init (trước đây chỉ gỡ bản sao);
#   khởi động lại PEM theo cả tên tiến trình com.pemPieProcess.
# - v2.9.12: WebUI đa ngôn ngữ: Tiếng Việt, English, 中文, Русский.
# - v2.9.11: chống chạy trùng tiến trình nền (SIGKILL + khóa sở hữu) khi root TempRoot / late-load.
# - v2.9.10: WebUI thêm mục Nguồn & tác giả (avatar GitHub tự đồng bộ, báo bản mới).
# - v2.9.9: WebUI bật/tắt từng tính năng (KernelSU / SukiSU / APatch).
#   Cấu hình lưu ở /data/adb/.vivo_thermal_killer.conf (giữ khi cập nhật),
#   áp dụng tức thì qua tín hiệu USR1; tắt tính năng nào là hoàn tác ngay
#   tính năng đó (bật lại dịch vụ nhiệt, gỡ bind-mount PEM, mở khóa FAS...).
# - v2.9.8: khóa trạng thái nhiệt Android = 0 (cmd thermalservice
#   override-status 0) để game / GameCube không nhận cảnh báo CRITICAL dồn
#   dập từ vendor.thermal-hal rồi tự hạ FPS. Tắt bằng file no_thermal_lock.
# - v2.9.7 — "Giữ xung theo ý người dùng":
#   + Mức xung (CPU max/min từng cụm, GPU max/min) CHỈ được thay đổi khi
#     app chỉnh xung (3C CPU Manager, Scene, FKM, SmartPack, Kernel
#     Adiutor) đang mở trên màn hình (hoặc 12s sau khi rời app). Mọi thay
#     đổi khác (thermal, PEM, GameWatch, soft reboot, perf HAL) đều bị
#     kéo về đúng mức đã lưu — kể cả khi bạn HẠ xung.
#   + Không còn ép GPU thermal_pwrlevel=0: trên kgsl, max_clock_mhz chính
#     là thermal_pwrlevel nên bản cũ xóa mất mức GPU người dùng đặt.
#   + Xóa cooling_device không còn ép "khôi phục" toàn bộ xung: kernel tự
#     nhả trần QoS, xung tự về mức người dùng.
#   + Lưu & áp lại cả mức min (CPU/GPU) → thay luôn chức năng "áp khi
#     khởi động" của 3C. Chưa có bản lưu → mặc định mở hết (hw min/max).
#   + Gần như 0 fork mỗi chu kỳ (đọc sysfs bằng builtin read, ngủ bằng
#     read -t trên FIFO thay cho sleep, gộp getprop & kiểm tra dịch vụ mỗi
#     60s, cache danh sách cooling device), chống spam log khi bị nguồn
#     khác giữ trần không ghi đè được.
# - Tối ưu pin chờ: bật màn hình tuần tra 4s (2s khi đang mở app chỉnh
#   xung; dịch vụ nhiệt 60s hoặc ngay khi có ghi đè), tắt màn hình 45s.
# ============================================================

MODDIR=${0%/*}
VER="v2.9.17-unlock"
LOG="$MODDIR/thermal_killer.log"
LOCK="$MODDIR/.daemon.lock"
SAVED_CLOCKS="/data/adb/.vivo_thermal_killer_clocks"
# Khóa bus bộ nhớ (DDR / LLCC / L3) ở mức cao nhất — bật/tắt từ OriginManager
BUS_FILE="/data/adb/.vivo_thermal_killer_bus"
BUS_DIR="/sys/devices/system/cpu/bus_dcvs"
BUS_LIST="DDR LLCC L3"
BUS_LOCK=0
BUS_HELD=0
BUS_SCREEN_OFF=0
INTERVAL_ON=4
INTERVAL_TUNER=2
INTERVAL_OFF=45
INTERVAL_OFF_POLL=2
TUNER_GRACE=12
STUCK_LIMIT=3
SVC_EVERY=15
FIFO="/dev/.vivo_tk_nap_fifo"
CPUFREQ=/sys/devices/system/cpu/cpufreq
KGSL=/sys/class/kgsl/kgsl-3d0
UEPP_NOOP_XML="/dev/.vivo_tk_uepp_noop.xml"
CONF="/data/adb/.vivo_thermal_killer.conf"
STOPPED_LIST="/dev/.vivo_tk_stopped_svcs"
FAS_ORIG="/dev/.vivo_tk_fas_orig"
FAS_NODES="/sys/rsc/fas/enable /sys/rsc/fas/fla_enable /sys/rsc/fas/fla_min_cap_guarantee"
UEPP_DIRS="/system/etc/uepp/plugins/com.ueppp.misc.cpu.UtilPlugin /system_ext/etc/uepp/plugins/com.ueppp.misc.cpu.UtilPlugin /product/etc/uepp/plugins/com.ueppp.misc.cpu.UtilPlugin"

# Tính năng bật/tắt được từ WebUI (1 = bật). Thứ tự = thứ tự ghi vào CONF.
FEATURE_KEYS="stop_services clear_cooling thermal_lock clock_keep block_pem lock_fas unlock_kernel boost_service"
# Chế độ chuyển nhanh (WebUI). Cả hai chế độ đều GIỮ tắt giới hạn nhiệt;
# "save" chỉ trả lại cho vivo quyền hạ xung khi dùng nhẹ (PEM/FAS) và bỏ giữ xung.
PROFILE_GAME="stop_services=1 clear_cooling=1 thermal_lock=1 clock_keep=1 block_pem=1 lock_fas=1 unlock_kernel=1"
PROFILE_SAVE="stop_services=1 clear_cooling=1 thermal_lock=1 clock_keep=0 block_pem=0 lock_fas=0 unlock_kernel=1"

# Tiến trình chạy qua ksud late-load có namespace mount RIÊNG: mount/umount ở đó
# không tới được system_server/PEM (gỡ chặn PEM trước đây chỉ gỡ bản sao).
# => Mọi bind-mount chặn PEM đều làm & kiểm tra trong namespace của init.
NSENTER=""
for nb in /system/bin/nsenter /system/xbin/nsenter; do
  [ -x "$nb" ] && { NSENTER="$nb"; break; }
done
if [ -n "$NSENTER" ]; then GMOUNTS=/proc/1/mounts; else GMOUNTS=/proc/mounts; fi
gmount() {
  if [ -n "$NSENTER" ]; then "$NSENTER" -t 1 -m -- "$@"; else "$@"; fi
}
# App PEM (com.vivo.pem) chạy dưới tên tiến trình com.pemPieProcess trên
# OriginOS mới (persistent, system tự mở lại). Khởi động lại để nạp lại UtilPlugin.
reload_pem() {
  pem_pids=$(pidof com.vivo.pem com.pemPieProcess 2>/dev/null)
  for ppid in $pem_pids; do
    kill "$ppid" 2>/dev/null
  done
  [ -n "$pem_pids" ]
}
F_STOP_SERVICES=1
F_CLEAR_COOLING=1
F_THERMAL_LOCK=1
F_CLOCK_KEEP=1
F_BLOCK_PEM=1
F_LOCK_FAS=1
F_UNLOCK_KERNEL=1
F_BOOST_SERVICE=0
CONF_SIG=""

# App chỉnh xung được phép thay đổi mức xung đã lưu (tên tiến trình chính)
TUNER_PKGS="ccc71.st.cpu ccc71.at.free ccc71.at ccc71.pmw com.omarea.vtools com.omarea.vboot com.franco.kernel com.grarak.kerneladiutor com.smartpack.kernelmanager"

SERVICES="perf2-hal-1-0 poweropt-service thermal-engine thermal-engine-v2 vendor.thermal-engine vivo-vperf-hal-1-0 vendor.vivo.hardware.vperf-service vendor.perfservice vendor.vivoperfservice vendor.qti.hardware.perf2-hal-service vendor.qti.hardware.perf-hal-service"
# Dịch vụ tăng tốc: nâng xung trong chốc lát khi mở / đóng app, cuộn. Đo trên V2352A: chạy
# một mình thì không hạ trần xung (thứ bóp xung là các dịch vụ còn lại trong SERVICES).
BOOST_SERVICES="vivo-vperf-hal-1-0 vendor.vivo.hardware.vperf-service"

umask 022

CYCLE=0
UP=0
RV=""
LV=""
GIDX=""
DAEMON_RESPAWNED=0
COOLING_CLEARED=0
ZYGOTE_CHANGED=0
LAST_ZYGOTE_PID=""
LAST_ZYGOTE_NAME=""
SAVED_SNAP=""
PREV_SNAP=""
SNAP=""
TUNER_UNTIL=0
TUNER_STABLE=0
TUNER_NAME=""
STUCK=0
SVC_CHECK_NOW=0
THERMAL_LOCKED=0
RELOAD_REQ=0
INIT_NOW=0
STOPPED_SVCS=""
NAP_FD=0
LAST_ENF=""
ENF_DONE=""
POLICIES=""
COOL_NODES=""
GPU_FREQS=""
GPU_HW_MAX_MHZ=0
GPU_HW_MIN_MHZ=0

# ---------------------------------------------------------------- tiện ích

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

# Đọc dòng đầu của file vào RV (builtin, không fork)
rd() {
  RV=""
  [ -r "$1" ] || return 1
  read -r RV 2>/dev/null < "$1"
  return 0
}

is_num() {
  case "$1" in
    ''|*[!0-9]*) return 1 ;;
  esac
  return 0
}

# Ghi giá trị vào node; bị chặn thì chmod rồi thử lại
wval() {
  [ -e "$1" ] || return 1
  printf '%s\n' "$2" 2>/dev/null > "$1" && return 0
  chmod 0664 "$1" 2>/dev/null
  printf '%s\n' "$2" 2>/dev/null > "$1"
}

# Ngủ không fork: read -t trên FIFO mở sẵn (fd 9); lỗi thì dùng sleep
nap_init() {
  rm -f "$FIFO" 2>/dev/null
  if mkfifo "$FIFO" 2>/dev/null && exec 9<>"$FIFO"; then
    NAP_FD=1
  fi
  rm -f "$FIFO" 2>/dev/null
}

nap() {
  [ "$RELOAD_REQ" -eq 1 ] && return 0
  if [ "$NAP_FD" -eq 1 ]; then
    read -t "$1" -u9 _nap 2>/dev/null
  else
    sleep "$1"
  fi
}

now_uptime() {
  rd /proc/uptime
  UP=${RV%%.*}
  is_num "$UP" || UP=0
}

# ---------------------------------------------------------------- khởi tạo tĩnh

init_static() {
  POLICIES=""
  for policy in "$CPUFREQ"/policy*; do
    [ -d "$policy" ] && POLICIES="$POLICIES $policy"
  done

  # Danh sách cooling device CPU/GPU cố định (bỏ sạc/pin/USB/BCL)
  COOL_NODES=""
  for node in /sys/class/thermal/cooling_device*; do
    [ -f "$node/cur_state" ] || continue
    rd "$node/type"
    case "$RV" in
      *chg*|*charger*|*battery*|*usb*|*bcl*) continue ;;
    esac
    COOL_NODES="$COOL_NODES $node"
  done

  # Bảng tần số GPU: vị trí trong danh sách = pwrlevel (0 = cao nhất)
  GPU_FREQS=""
  GPU_HW_MAX_MHZ=0
  GPU_HW_MIN_MHZ=0
  if [ -d "$KGSL" ]; then
    rd "$KGSL/gpu_available_frequencies"
    GPU_FREQS="$RV"
    for f in $GPU_FREQS; do
      is_num "$f" || continue
      m=$((f / 1000000))
      [ "$m" -gt "$GPU_HW_MAX_MHZ" ] && GPU_HW_MAX_MHZ=$m
      if [ "$m" -gt 0 ] && { [ "$GPU_HW_MIN_MHZ" -eq 0 ] || [ "$m" -lt "$GPU_HW_MIN_MHZ" ]; }; then
        GPU_HW_MIN_MHZ=$m
      fi
    done
  fi
}

gpu_idx_of() {
  GIDX=""
  gi=0
  for f in $GPU_FREQS; do
    is_num "$f" || continue
    if [ $((f / 1000000)) -eq "$1" ]; then
      GIDX=$gi
      return 0
    fi
    gi=$((gi + 1))
  done
  return 1
}

# ---------------------------------------------------------------- soft reboot

# $1 = pid, $2 = Name mong đợi (rỗng = bỏ qua). Đúng khi còn sống & PPid=1
zygote_ok() {
  [ -n "$1" ] && [ -r "/proc/$1/status" ] || return 1
  z_name=""
  z_ppid=""
  while IFS= read -r ln; do
    case "$ln" in
      Name:*)
        z_name=${ln#Name:}
        z_name=${z_name#"${z_name%%[! 	]*}"}
        ;;
      PPid:*)
        z_ppid=${ln#PPid:}
        z_ppid=${z_ppid#"${z_ppid%%[! 	]*}"}
        break
        ;;
    esac
  done < "/proc/$1/status"
  [ "$z_ppid" = "1" ] || return 1
  [ -z "$2" ] || [ "$z_name" = "$2" ]
}

check_zygote() {
  ZYGOTE_CHANGED=0
  zygote_ok "$LAST_ZYGOTE_PID" "$LAST_ZYGOTE_NAME" && return 0
  for zp in $(pidof zygote64 zygote 2>/dev/null); do
    if zygote_ok "$zp" ""; then
      if [ -n "$LAST_ZYGOTE_PID" ] && [ "$zp" != "$LAST_ZYGOTE_PID" ]; then
        ZYGOTE_CHANGED=1
        log "Phát hiện khởi động lại mềm (zygote: $LAST_ZYGOTE_PID->$zp)"
      fi
      LAST_ZYGOTE_PID="$zp"
      LAST_ZYGOTE_NAME="$z_name"
      return 0
    fi
  done
  return 0
}

# ---------------------------------------------------------------- dịch vụ nhiệt

is_screen_on() {
  for b in /sys/class/backlight/*/brightness /sys/class/leds/lcd-backlight/brightness; do
    rd "$b" || continue
    case "$RV" in
      ''|*[!0-9]*) continue ;;
      0) return 1 ;;
      *) return 0 ;;
    esac
  done
  if rd /sys/class/drm/card0-DSI-1/dpms; then
    [ "$RV" = "On" ] && return 0 || return 1
  fi
  return 0
}

is_boost_service() {
  case " $BOOST_SERVICES " in *" $1 "*) return 0 ;; esac
  return 1
}

# Bật lại dịch vụ tăng tốc nếu đang dừng, và bỏ nó khỏi danh sách dịch vụ module đã dừng
start_boost_service() {
  for s in $BOOST_SERVICES; do
    [ "$(getprop "init.svc.$s" 2>/dev/null)" = "stopped" ] || continue
    setprop ctl.start "$s" 2>/dev/null
    log "Đã bật dịch vụ tăng tốc: $s"
  done
  kept=""
  for s in $STOPPED_SVCS; do
    is_boost_service "$s" || kept="${kept:+$kept }$s"
  done
  if [ "$kept" != "$STOPPED_SVCS" ]; then
    STOPPED_SVCS="$kept"
    printf '%s\n' $STOPPED_SVCS > "$STOPPED_LIST" 2>/dev/null
  fi
}

stop_services() {
  svc_run=$(getprop 2>/dev/null | grep -E '^\[init\.svc\.[^]]+\]: \[(running|restarting)\]')
  for s in $SERVICES; do
    [ "$F_BOOST_SERVICE" -eq 1 ] && is_boost_service "$s" && continue
    case "$svc_run" in
      *"[init.svc.$s]"*)
        stop "$s" 2>/dev/null
        setprop ctl.stop "$s" 2>/dev/null
        log "Đã dừng dịch vụ: $s"
        DAEMON_RESPAWNED=1
        case " $STOPPED_SVCS " in
          *" $s "*) ;;
          *)
            STOPPED_SVCS="${STOPPED_SVCS:+$STOPPED_SVCS }$s"
            printf '%s\n' $STOPPED_SVCS > "$STOPPED_LIST" 2>/dev/null
            ;;
        esac
        ;;
    esac
  done
  if [ "$F_BOOST_SERVICE" -eq 1 ]; then
    start_boost_service
  elif [ "$CYCLE" -eq 1 ] || [ "$DAEMON_RESPAWNED" -eq 1 ]; then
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

clear_target_cooling() {
  COOLING_CLEARED=0
  for node in $COOL_NODES; do
    rd "$node/cur_state"
    case "$RV" in
      ''|0) continue ;;
    esac
    wval "$node/cur_state" 0
    COOLING_CLEARED=1
  done
  # KHÔNG ghi thermal_pwrlevel ở đây: kgsl dùng chính nó để lưu GPU max
  # người dùng đặt. Bóp GPU của kernel đi qua cooling device (đã xóa ở trên).
  if rd "$KGSL/throttling"; then
    case "$RV" in
      ''|0) ;;
      *) wval "$KGSL/throttling" 0 ;;
    esac
  fi
}

unlock_msm_performance() {
  for dir in /sys/kernel/msm_performance/parameters /sys/module/msm_performance/parameters; do
    [ -d "$dir" ] || continue

    node="$dir/cpu_max_freq"
    if rd "$node"; then
      cur="$RV"
      need_max=0
      for pair in $cur; do
        c=${pair%%:*}
        f=${pair#*:}
        is_num "$c" && is_num "$f" || continue
        rd "/sys/devices/system/cpu/cpu$c/cpufreq/cpuinfo_max_freq"
        is_num "$RV" || continue
        if [ "${#f}" -le 9 ] && [ "$f" -lt "$RV" ]; then
          need_max=1
          break
        fi
      done
      if [ "$need_max" -eq 1 ] || [ "$CYCLE" -eq 1 ]; then
        val=""
        for c in 0 1 2 3 4 5 6 7; do
          [ -d "/sys/devices/system/cpu/cpu$c" ] || continue
          val="${val:+$val }$c:9999999"
        done
        if [ -n "$val" ]; then
          wval "$node" "$val"
          [ "$need_max" -eq 1 ] && log "Đã gỡ khóa trần msm_performance ($node): $cur"
        fi
      fi
    fi

    # Sàn ở đây có thể do dịch vụ tăng tốc vừa nâng
    [ "$F_BOOST_SERVICE" -eq 1 ] && continue
    node="$dir/cpu_min_freq"
    if rd "$node"; then
      cur="$RV"
      need_min=0
      for pair in $cur; do
        f=${pair#*:}
        is_num "$f" || continue
        if [ "${#f}" -gt 9 ] || [ "$f" -gt 0 ]; then
          need_min=1
          break
        fi
      done
      if [ "$need_min" -eq 1 ] || [ "$CYCLE" -eq 1 ]; then
        val=""
        for c in 0 1 2 3 4 5 6 7; do
          [ -d "/sys/devices/system/cpu/cpu$c" ] || continue
          val="${val:+$val }$c:0"
        done
        if [ -n "$val" ]; then
          wval "$node" "$val"
          [ "$need_min" -eq 1 ] && log "Đã gỡ khóa sàn msm_performance ($node): $cur"
        fi
      fi
    fi
  done
}

# $1 = 1 → chown/chmod lại dù giá trị đã đúng (lần đầu / soft reboot)
# Lưu giá trị + quyền gốc của FAS (1 lần mỗi lần boot). Node đang ở trạng
# thái module đã khóa (0444 root) thì bỏ qua — khi gỡ sẽ trả về system 0664.
save_fas_orig() {
  [ -f "$FAS_ORIG" ] && return 0
  : > "$FAS_ORIG" 2>/dev/null || return 0
  for node in $FAS_NODES; do
    rd "$node" || continue
    fas_val="$RV"
    fas_perm=$(stat -c '%a %u:%g' "$node" 2>/dev/null)
    case "$fas_perm" in
      ''|"444 0:0") continue ;;
    esac
    echo "$node $fas_val $fas_perm" >> "$FAS_ORIG"
  done
}

disable_and_lock_rsc_fas() {
  relock="$1"
  save_fas_orig
  for node in /sys/rsc/fas/enable /sys/rsc/fas/fla_enable; do
    rd "$node" || continue
    before="$RV"
    node_lock="$relock"
    if [ "$before" != "0" ]; then
      wval "$node" 0
      rd "$node"
      [ "$RV" = "0" ] && log "Đã tắt & khóa $node: $before->0 (0444)"
      node_lock=1
    fi
    if [ "$node_lock" = "1" ]; then
      chown root:root "$node" 2>/dev/null
      chmod 0444 "$node" 2>/dev/null
    fi
  done

  node=/sys/rsc/fas/fla_min_cap_guarantee
  if rd "$node"; then
    node_lock="$relock"
    if [ "$RV" != "1000" ]; then
      wval "$node" 1000
      node_lock=1
    fi
    if [ "$node_lock" = "1" ]; then
      chown root:root "$node" 2>/dev/null
      chmod 0444 "$node" 2>/dev/null
    fi
  fi
}

disable_walt_pause() {
  node=/proc/sys/walt/sched_sbt_pause_cpus
  rd "$node" || return 0
  case "$RV" in
    ''|0) return 0 ;;
  esac
  rd /proc/sys/walt/sched_sbt_enable
  [ "$RV" = "0" ] && return 0
  wval "$node" 0
}

restore_walt_fmax_cap() {
  node=/proc/sys/walt/sched_fmax_cap
  rd "$node" || return 0
  [ -n "$RV" ] || return 0
  set -- $RV
  caps=""
  need_restore=0
  for policy in $POLICIES; do
    rd "$policy/cpuinfo_max_freq"
    is_num "$RV" || continue
    caps="${caps:+$caps }$RV"
    cur_i="$1"
    [ "$#" -gt 0 ] && shift
    if is_num "$cur_i" && [ "$cur_i" -lt "$RV" ]; then
      need_restore=1
    fi
  done
  [ "$need_restore" -eq 1 ] && wval "$node" "$caps"
}

reset_sched_boost() {
  rd /proc/sys/walt/sched_boost || return 0
  case "$RV" in
    ''|0) ;;
    *)
      sb="$RV"
      wval /proc/sys/walt/sched_boost 0
      log "Đã nhả walt/sched_boost: $sb->0"
      ;;
  esac
}

prepare_cpu_gpu_nodes() {
  for policy in $POLICIES; do
    chmod 0664 "$policy/scaling_max_freq" "$policy/scaling_min_freq" "$policy/scaling_governor" 2>/dev/null
  done
  if [ -d "$KGSL" ]; then
    chmod 0664 "$KGSL/max_clock_mhz" "$KGSL/min_clock_mhz" "$KGSL/devfreq/max_freq" "$KGSL/devfreq/min_freq" "$KGSL/devfreq/governor" 2>/dev/null
  fi
}

ensure_touch_opt() {
  topt=$(getprop sys.game.touch.opt.enable 2>/dev/null)
  [ "$topt" = "1" ] || setprop sys.game.touch.opt.enable 1 2>/dev/null
}

# Khóa trạng thái nhiệt Android (ThermalManagerService) ở 0 = NONE.
# vendor.thermal-hal vẫn chạy và đổi severity liên tục (đo được ~39 lần/giây
# quanh ngưỡng 95°C) → framework báo CRITICAL dồn dập cho game & GameCube,
# khiến chúng tự hạ FPS. Override chỉ là trạng thái phần mềm trong
# system_server (mất khi reboot / system_server khởi động lại), không đụng
# LMh hay ngưỡng tắt máy của phần cứng. Tạo file $MODDIR/no_thermal_lock để tắt.
lock_thermal_status() {
  if [ "$F_THERMAL_LOCK" -ne 1 ]; then
    if [ "$THERMAL_LOCKED" -ne 2 ]; then
      cmd thermalservice reset >/dev/null 2>&1
      THERMAL_LOCKED=2
      log "Đã tắt khóa trạng thái nhiệt Android (thermalservice reset)"
    fi
    return 0
  fi
  if cmd thermalservice override-status 0 >/dev/null 2>&1; then
    if [ "$THERMAL_LOCKED" -ne 1 ]; then
      THERMAL_LOCKED=1
      log "Đã khóa trạng thái nhiệt Android = 0 (thermalservice override-status)"
    fi
  else
    # system_server chưa sẵn sàng (đang boot) → thử lại ở chu kỳ kế tiếp
    THERMAL_LOCKED=0
    SVC_CHECK_NOW=1
  fi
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
      if grep -Fq " $xml " "$GMOUNTS" 2>/dev/null; then
        continue
      fi
      if gmount mount -o bind "$noop" "$xml" 2>/dev/null || gmount mount --bind "$noop" "$xml" 2>/dev/null; then
        mounted_any=1
      fi
    done
  done

  if [ "$mounted_any" -eq 1 ]; then
    log "Đã chặn com.ueppp.misc.cpu.UtilPlugin (bind-mount RAM)"
    reload_pem && log "Đã khởi động lại PEM (PID $pem_pids) để ngừng tự ghi đè xung CPU"
  fi
}

# ---------------------------------------------------------------- mức xung người dùng

# Ảnh chụp hiện tại: "policy0=MAX policy0_min=MIN ... gpu_max_mhz=X gpu_min_mhz=Y"
build_snap() {
  SNAP=""
  for policy in $POLICIES; do
    pname=${policy##*/}
    rd "$policy/scaling_max_freq"
    is_num "$RV" || continue
    SNAP="$SNAP $pname=$RV"
    rd "$policy/scaling_min_freq"
    is_num "$RV" && SNAP="$SNAP ${pname}_min=$RV"
  done
  if [ "$GPU_HW_MAX_MHZ" -gt 0 ]; then
    rd "$KGSL/max_clock_mhz"
    is_num "$RV" && SNAP="$SNAP gpu_max_mhz=$RV"
    rd "$KGSL/min_clock_mhz"
    is_num "$RV" && SNAP="$SNAP gpu_min_mhz=$RV"
  fi
  SNAP=${SNAP# }
}

# Tra khóa $1 trong chuỗi "k=v k=v" $2 → LV
lookup() {
  LV=""
  case " $2 " in
    *" $1="*)
      t=" $2 "
      t=${t#*" $1="}
      LV=${t%% *}
      ;;
  esac
}

# Sàn min cao hơn mức đã lưu là do dịch vụ tăng tốc nâng tạm: coi như đúng mức đã lưu,
# để không kéo xuống và không lưu nhầm thành mức của người dùng.
ignore_boost_floors() {
  masked=""
  for kv in $SNAP; do
    k=${kv%%=*}
    case "$k" in
      *_min|gpu_min_mhz)
        lookup "$k" "$SAVED_SNAP"
        is_num "$LV" && [ "${kv#*=}" -gt "$LV" ] && kv="$k=$LV"
        ;;
    esac
    masked="$masked $kv"
  done
  SNAP=${masked# }
}

write_saved() {
  printf '%s\n' $SAVED_SNAP > "$SAVED_CLOCKS.tmp" 2>/dev/null && mv "$SAVED_CLOCKS.tmp" "$SAVED_CLOCKS" 2>/dev/null
}

# Nạp bản lưu (đọc được định dạng cũ v2.9.x); thiếu/sai khóa → mặc định mở hết
load_saved() {
  raw=""
  if [ -r "$SAVED_CLOCKS" ]; then
    while IFS= read -r line || [ -n "$line" ]; do
      case "$line" in
        *=*) raw="${raw:+$raw }$line" ;;
      esac
    done < "$SAVED_CLOCKS"
  fi

  SAVED_SNAP=""
  for policy in $POLICIES; do
    pname=${policy##*/}
    rd "$policy/cpuinfo_max_freq"; hw_max="$RV"
    rd "$policy/cpuinfo_min_freq"; hw_min="$RV"
    is_num "$hw_max" && is_num "$hw_min" || continue
    lookup "$pname" "$raw"; mx="$LV"
    if ! is_num "$mx" || [ "$mx" -lt "$hw_min" ] || [ "$mx" -gt "$hw_max" ]; then
      mx="$hw_max"
    fi
    lookup "${pname}_min" "$raw"; mn="$LV"
    if ! is_num "$mn" || [ "$mn" -lt "$hw_min" ] || [ "$mn" -gt "$mx" ]; then
      mn="$hw_min"
    fi
    SAVED_SNAP="$SAVED_SNAP $pname=$mx ${pname}_min=$mn"
  done
  if [ "$GPU_HW_MAX_MHZ" -gt 0 ]; then
    lookup gpu_max_mhz "$raw"; gmx="$LV"
    if ! is_num "$gmx" || [ "$gmx" -lt "$GPU_HW_MIN_MHZ" ] || [ "$gmx" -gt "$GPU_HW_MAX_MHZ" ]; then
      gmx="$GPU_HW_MAX_MHZ"
    fi
    lookup gpu_min_mhz "$raw"; gmn="$LV"
    if ! is_num "$gmn" || [ "$gmn" -lt "$GPU_HW_MIN_MHZ" ] || [ "$gmn" -gt "$gmx" ]; then
      gmn="$GPU_HW_MIN_MHZ"
    fi
    SAVED_SNAP="$SAVED_SNAP gpu_max_mhz=$gmx gpu_min_mhz=$gmn"
  fi
  SAVED_SNAP=${SAVED_SNAP# }

  # Chuẩn hóa file lưu sang định dạng mới (chỉ ghi khi khác)
  [ "$raw" = "$SAVED_SNAP" ] || write_saved
}

# App chỉnh xung đang hiển thị (oom_score_adj <= 100) hoặc vừa rời app < TUNER_GRACE giây
tuner_active() {
  now_uptime
  [ "$UP" -lt "$TUNER_UNTIL" ] && return 0
  for tp in $(pidof $TUNER_PKGS 2>/dev/null); do
    rd "/proc/$tp/oom_score_adj"
    case "$RV" in
      ''|*[!0-9-]*) continue ;;
    esac
    if [ "$RV" -le 100 ]; then
      TUNER_UNTIL=$((UP + TUNER_GRACE))
      TUNER_NAME=$(tr '\0' ' ' < "/proc/$tp/cmdline" 2>/dev/null)
      TUNER_NAME=${TUNER_NAME%% *}
      [ -n "$TUNER_NAME" ] || TUNER_NAME="app chỉnh xung"
      return 0
    fi
  done
  return 1
}

# Ghi lại các giá trị đang lệch so với bản lưu; ENF_DONE = mô tả thay đổi
enforce_saved() {
  ENF_DONE=""
  ENF_QUIET=""
  for kv in $SAVED_SNAP; do
    k=${kv%%=*}
    v=${kv#*=}
    is_num "$v" || continue
    case "$k" in
      gpu_max_mhz)
        rd "$KGSL/max_clock_mhz" || continue
        [ "$RV" = "$v" ] && continue
        cur="$RV"
        wval "$KGSL/max_clock_mhz" "$v"
        rd "$KGSL/max_clock_mhz"
        if [ "$RV" != "$v" ] && gpu_idx_of "$v"; then
          # Có tiến trình ghi thẳng thermal_pwrlevel → đặt đúng mức người dùng (không phải 0)
          wval "$KGSL/thermal_pwrlevel" "$GIDX"
        fi
        ENF_DONE="$ENF_DONE gpu_max:${cur}->${v}"
        ;;
      gpu_min_mhz)
        rd "$KGSL/min_clock_mhz" || continue
        [ "$RV" = "$v" ] && continue
        [ "$F_BOOST_SERVICE" -eq 1 ] && is_num "$RV" && [ "$RV" -gt "$v" ] && continue
        cur="$RV"
        wval "$KGSL/min_clock_mhz" "$v"
        rd "$KGSL/min_clock_mhz"
        [ "$RV" != "$v" ] && wval "$KGSL/devfreq/min_freq" "$((v * 1000000))"
        ENF_DONE="$ENF_DONE gpu_min:${cur}->${v}"
        ;;
      policy*_min)
        node="$CPUFREQ/${k%_min}/scaling_min_freq"
        rd "$node" || continue
        [ "$RV" = "$v" ] && continue
        [ "$F_BOOST_SERVICE" -eq 1 ] && is_num "$RV" && [ "$RV" -gt "$v" ] && continue
        cur="$RV"
        wval "$node" "$v"
        # Sàn min bị nâng tạm (boost chạm/ứng dụng của vivo, thường là QoS riêng
        # không ghi đè được) khi không có sự kiện đặc biệt → ghi lặng lẽ, không log
        if [ "$ENF_QUIET_OK" -eq 1 ] && is_num "$cur" && [ "$cur" -gt "$v" ]; then
          ENF_QUIET="$ENF_QUIET ${k}"
        else
          ENF_DONE="$ENF_DONE ${k}:${cur}->${v}"
        fi
        ;;
      policy*)
        node="$CPUFREQ/$k/scaling_max_freq"
        rd "$node" || continue
        [ "$RV" = "$v" ] && continue
        cur="$RV"
        wval "$node" "$v"
        ENF_DONE="$ENF_DONE ${k}:${cur}->${v}"
        ;;
    esac
  done
}

# Sàn boost_freq = hw_max → bus luôn chạy tốc độ cao nhất; trả về hw_min là bỏ sàn
lock_bus() {
  bus_changed=0
  for b in $BUS_LIST; do
    rd "$BUS_DIR/$b/hw_max_freq" || continue
    is_num "$RV" || continue
    bmax="$RV"
    rd "$BUS_DIR/$b/boost_freq"
    [ "$RV" = "$bmax" ] && continue
    wval "$BUS_DIR/$b/boost_freq" "$bmax"
    bus_changed=1
  done
  if [ "$BUS_HELD" -eq 0 ] && [ "$bus_changed" -eq 1 ] && [ "$BUS_SCREEN_OFF" -eq 0 ]; then
    rd "$BUS_DIR/DDR/hw_max_freq"; d="$RV"; rd "$BUS_DIR/LLCC/hw_max_freq"; l="$RV"; rd "$BUS_DIR/L3/hw_max_freq"; t="$RV"
    log "Đã khóa bus bộ nhớ ở mức cao nhất: DDR $((d / 1000)) · LLCC $((l / 1000)) · L3 $((t / 1000)) MHz"
  fi
  BUS_HELD=1
  BUS_SCREEN_OFF=0
}
release_bus() {
  for b in $BUS_LIST; do
    rd "$BUS_DIR/$b/hw_min_freq" || continue
    is_num "$RV" || continue
    bmin="$RV"
    rd "$BUS_DIR/$b/boost_freq"
    [ "$RV" = "$bmin" ] || wval "$BUS_DIR/$b/boost_freq" "$bmin"
  done
  BUS_HELD=0
  [ -n "$1" ] && log "Đã thả khóa bus bộ nhớ ($1)"
}
# Chỉ khóa khi đang giữ xung (chế độ Chơi game); chế độ Tiết kiệm → thả
manage_bus() {
  if [ "$BUS_LOCK" -eq 1 ] && [ "$F_CLOCK_KEEP" -eq 1 ]; then
    lock_bus
  elif [ "$BUS_HELD" -eq 1 ]; then
    if [ "$BUS_LOCK" -eq 1 ]; then release_bus "chế độ Tiết kiệm"; else release_bus "đã tắt"; fi
  fi
}

manage_clocks() {
  [ "$F_CLOCK_KEEP" -eq 1 ] || return 0
  build_snap
  [ -n "$SNAP" ] || return 0
  [ "$F_BOOST_SERVICE" -eq 1 ] && ignore_boost_floors

  if [ "$SNAP" = "$SAVED_SNAP" ]; then
    TUNER_STABLE=0
    STUCK=0
    LAST_ENF=""
    PREV_SNAP="$SNAP"
    return 0
  fi

  if tuner_active; then
    # Người dùng đang chỉnh: nhận mức mới khi ổn định 1 chu kỳ & chu kỳ sạch
    STUCK=0
    LAST_ENF=""
    # Phải giữ nguyên 2 chu kỳ liên tiếp (~4 giây): vivo nâng tạm sàn min khi chạm
    # màn hình chỉ vài giây → không bị lưu nhầm thành mức của người dùng.
    if [ "$SNAP" = "$PREV_SNAP" ] && [ "$DAEMON_RESPAWNED" -eq 0 ] && [ "$COOLING_CLEARED" -eq 0 ]; then
      TUNER_STABLE=$((TUNER_STABLE + 1))
    else
      TUNER_STABLE=0
    fi
    if [ "$TUNER_STABLE" -ge 2 ]; then
      TUNER_STABLE=0
      SAVED_SNAP="$SNAP"
      write_saved
      log "Đã lưu mức xung từ $TUNER_NAME: $SAVED_SNAP"
    fi
    PREV_SNAP="$SNAP"
    return 0
  fi
  PREV_SNAP="$SNAP"
  TUNER_STABLE=0

  # Vừa xóa cooling: kernel tự nhả trần QoS (bất đồng bộ) → để chu kỳ sau xét
  if [ "$COOLING_CLEARED" -eq 1 ] && [ "$DAEMON_RESPAWNED" -eq 0 ] && [ "$ZYGOTE_CHANGED" -eq 0 ] && [ "$CYCLE" -gt 1 ]; then
    return 0
  fi

  # Bị nguồn khác giữ trần không ghi đè được: thử thưa lại (mỗi 8 chu kỳ)
  if [ "$STUCK" -ge "$STUCK_LIMIT" ] && [ $((CYCLE % 8)) -ne 0 ]; then
    return 0
  fi

  ENF_QUIET_OK=1
  if [ "$CYCLE" -eq 1 ] || [ "$ZYGOTE_CHANGED" -eq 1 ] || [ "$DAEMON_RESPAWNED" -eq 1 ]; then
    ENF_QUIET_OK=0
  fi
  enforce_saved
  [ -n "$ENF_DONE" ] || return 0
  SVC_CHECK_NOW=1

  if [ "$CYCLE" -eq 1 ]; then
    reason="khởi chạy"
  elif [ "$ZYGOTE_CHANGED" -eq 1 ]; then
    reason="soft reboot"
  elif [ "$DAEMON_RESPAWNED" -eq 1 ]; then
    reason="chặn thermal/daemon"
  else
    reason="hệ thống ghi đè"
  fi

  if [ "$ENF_DONE" = "$LAST_ENF" ]; then
    STUCK=$((STUCK + 1))
    [ "$STUCK" -eq "$STUCK_LIMIT" ] && log "Cảnh báo: nguồn khác vẫn giữ xung, không áp được:$ENF_DONE (thử lại thưa hơn)"
  else
    STUCK=0
    log "Đã áp lại mức xung đã lưu ($reason):$ENF_DONE"
  fi
  LAST_ENF="$ENF_DONE"
}

# ---------------------------------------------------------------- cấu hình (WebUI)

load_config() {
  F_STOP_SERVICES=1; F_CLEAR_COOLING=1; F_THERMAL_LOCK=1; F_CLOCK_KEEP=1
  F_BLOCK_PEM=1; F_LOCK_FAS=1; F_UNLOCK_KERNEL=1; F_BOOST_SERVICE=0
  if [ -r "$CONF" ]; then
    while IFS='=' read -r ck cv || [ -n "$ck" ]; do
      case "$cv" in 0|1) ;; *) continue ;; esac
      case "$ck" in
        stop_services) F_STOP_SERVICES=$cv ;;
        clear_cooling) F_CLEAR_COOLING=$cv ;;
        thermal_lock)  F_THERMAL_LOCK=$cv ;;
        clock_keep)    F_CLOCK_KEEP=$cv ;;
        block_pem)     F_BLOCK_PEM=$cv ;;
        lock_fas)      F_LOCK_FAS=$cv ;;
        unlock_kernel) F_UNLOCK_KERNEL=$cv ;;
        boost_service) F_BOOST_SERVICE=$cv ;;
      esac
    done < "$CONF"
  fi
  BUS_LOCK=0
  rd "$BUS_FILE" && [ "$RV" = "1" ] && BUS_LOCK=1
  # Tương thích v2.9.8: file no_thermal_lock = tắt khóa trạng thái nhiệt
  [ -f "$MODDIR/no_thermal_lock" ] && F_THERMAL_LOCK=0
  CONF_SIG="stop_services=$F_STOP_SERVICES clear_cooling=$F_CLEAR_COOLING thermal_lock=$F_THERMAL_LOCK clock_keep=$F_CLOCK_KEEP block_pem=$F_BLOCK_PEM lock_fas=$F_LOCK_FAS unlock_kernel=$F_UNLOCK_KERNEL boost_service=$F_BOOST_SERVICE"
}

write_config() {
  printf '%s\n' $CONF_SIG > "$CONF.tmp" 2>/dev/null && mv "$CONF.tmp" "$CONF" 2>/dev/null
}

restore_services() {
  if [ -z "$STOPPED_SVCS" ]; then
    # Không có danh sách (vd. bị bản cũ dừng): bật lại dịch vụ trong danh sách đang ở trạng thái stopped
    svc_stop=$(getprop 2>/dev/null | grep -E '^\[init\.svc\.[^]]+\]: \[stopped\]')
    for s in $SERVICES; do
      case "$svc_stop" in *"[init.svc.$s]"*) STOPPED_SVCS="${STOPPED_SVCS:+$STOPPED_SVCS }$s" ;; esac
    done
    [ -n "$STOPPED_SVCS" ] || return 0
  fi
  for s in $STOPPED_SVCS; do
    start "$s" 2>/dev/null
    setprop ctl.start "$s" 2>/dev/null
  done
  log "Đã bật lại dịch vụ hệ thống:$(printf ' %s' $STOPPED_SVCS)"
  STOPPED_SVCS=""
  rm -f "$STOPPED_LIST" 2>/dev/null
}

restore_uepp() {
  unmounted=0
  for udir in $UEPP_DIRS; do
    [ -d "$udir" ] || continue
    for xml in "$udir"/*.xml; do
      [ -e "$xml" ] || continue
      # gỡ hết các lớp (có thể bị chồng nhiều lần)
      while grep -Fq " $xml " "$GMOUNTS" 2>/dev/null; do
        gmount umount "$xml" 2>/dev/null || break
        unmounted=1
      done
    done
  done
  if [ "$unmounted" -eq 1 ]; then
    if reload_pem; then
      log "Đã gỡ chặn com.vivo.pem (bỏ bind-mount UtilPlugin, khởi động lại PEM PID $pem_pids)"
    else
      log "Đã gỡ chặn com.vivo.pem (bỏ bind-mount UtilPlugin)"
    fi
  fi
}

restore_fas() {
  restored_fas=0
  for fn in $FAS_NODES; do
    [ -e "$fn" ] || continue
    fperm=$(stat -c '%a' "$fn" 2>/dev/null)
    orig=""
    [ -r "$FAS_ORIG" ] && orig=$(grep -m1 "^$fn " "$FAS_ORIG" 2>/dev/null)
    if [ -n "$orig" ]; then
      set -- $orig
      rd "$fn"
      [ "$RV" = "$2" ] && [ "$fperm" = "$3" ] && continue
      chmod 0664 "$fn" 2>/dev/null
      printf '%s\n' "$2" > "$fn" 2>/dev/null
      chown "$4" "$fn" 2>/dev/null
      chmod "$3" "$fn" 2>/dev/null
      restored_fas=1
    elif [ "$fperm" = "444" ]; then
      chown system:system "$fn" 2>/dev/null
      chmod 0664 "$fn" 2>/dev/null
      restored_fas=1
    fi
  done
  [ "$restored_fas" -eq 1 ] && log "Đã mở khóa vivo RSC FAS (trả quyền & giá trị gốc)"
}

# Hoàn tác ngay các tính năng đang tắt (idempotent: chỉ làm khi còn dấu vết)
apply_disabled_features() {
  [ "$F_STOP_SERVICES" -eq 1 ] || restore_services
  [ "$F_THERMAL_LOCK" -eq 1 ] || lock_thermal_status
  [ "$F_BLOCK_PEM" -eq 1 ] || restore_uepp
  [ "$F_LOCK_FAS" -eq 1 ] || restore_fas
}

handle_reload() {
  RELOAD_REQ=0
  old_sig="$CONF_SIG"
  load_config
  load_saved
  if [ "$CONF_SIG" != "$old_sig" ]; then
    log "Đã áp dụng cấu hình: $CONF_SIG"
  fi
  [ "$F_THERMAL_LOCK" -eq 1 ] && [ "$THERMAL_LOCKED" -eq 2 ] && THERMAL_LOCKED=0
  apply_disabled_features
  STUCK=0
  LAST_ENF=""
  PREV_SNAP=""
  SVC_CHECK_NOW=1
  INIT_NOW=1
}

daemon_pid() {
  DPID=""
  rd "$LOCK"
  is_num "$RV" || return 1
  grep -q -- "--daemon-loop" "/proc/$RV/cmdline" 2>/dev/null || return 1
  DPID="$RV"
}

# Chỉ một tiến trình nền được giữ khóa. Mỗi chu kỳ đọc lại khóa (builtin, 0 fork):
# có bản mới hơn còn sống → bản này tự thoát; khóa mất/hỏng → giành lại.
check_owner() {
  rd "$LOCK"
  [ "$RV" = "$$" ] && return 0
  if is_num "$RV" && [ -r "/proc/$RV/cmdline" ] &&
     grep -q "vivo_iqoo_thermal_killer/service.sh" "/proc/$RV/cmdline" 2>/dev/null &&
     grep -q -- "--daemon-loop" "/proc/$RV/cmdline" 2>/dev/null; then
    log "Đã có tiến trình nền mới PID=$RV — PID=$$ tự thoát"
    exit 0
  fi
  echo "$$" > "$LOCK" 2>/dev/null
}

# ---------------------------------------------------------------- vòng lặp

run_cycle() {
  CYCLE=$((CYCLE + 1))
  DAEMON_RESPAWNED=0
  COOLING_CLEARED=0

  check_zygote
  # Dịch vụ nhiệt chỉ tự bật lại sau boot/soft reboot (getprop + pidof tốn
  # ~50ms CPU): kiểm tra mỗi SVC_EVERY chu kỳ, ngay khi vừa bật màn hình hoặc
  # khi chu kỳ trước phải kéo xung về. Cooling device vẫn xóa mỗi chu kỳ và
  # mức xung vẫn được giữ mỗi chu kỳ nên thermal bật lại cũng không bóp được.
  if [ "$CYCLE" -eq 1 ] || [ "$ZYGOTE_CHANGED" -eq 1 ] || [ "$SVC_CHECK_NOW" -eq 1 ] || [ $((CYCLE % SVC_EVERY)) -eq 0 ]; then
    SVC_CHECK_NOW=0
    [ "$ZYGOTE_CHANGED" -eq 1 ] && [ "$THERMAL_LOCKED" -eq 1 ] && THERMAL_LOCKED=0
    if [ "$F_STOP_SERVICES" -eq 1 ]; then
      stop_services
      kill_thermal_engine_v2
    fi
    lock_thermal_status
  fi

  if [ "$CYCLE" -eq 1 ] || [ "$ZYGOTE_CHANGED" -eq 1 ] || [ "$INIT_NOW" -eq 1 ]; then
    INIT_NOW=0
    [ "$F_BLOCK_PEM" -eq 1 ] && disable_uepp_cpu_util_plugin
    [ "$F_LOCK_FAS" -eq 1 ] && disable_and_lock_rsc_fas 1
    [ "$F_UNLOCK_KERNEL" -eq 1 ] && [ "$F_BOOST_SERVICE" -eq 0 ] && reset_sched_boost
    prepare_cpu_gpu_nodes
    ensure_touch_opt
  else
    [ "$F_LOCK_FAS" -eq 1 ] && disable_and_lock_rsc_fas 0
    [ $((CYCLE % 30)) -eq 0 ] && ensure_touch_opt
  fi

  if [ "$F_UNLOCK_KERNEL" -eq 1 ]; then
    disable_walt_pause
    restore_walt_fmax_cap
    unlock_msm_performance
  fi
  [ "$F_CLEAR_COOLING" -eq 1 ] && clear_target_cooling
  manage_clocks
  manage_bus
}

# Dùng SIGKILL: tiến trình nền được khởi chạy qua `ksud late-load` (TempRoot qua adb)
# thừa hưởng trạng thái bỏ qua SIGTERM và shell không thể gỡ lại → `kill` thường không diệt được.
kill_duplicate_daemons() {
  if [ -r "$LOCK" ]; then
    old_pid=$(cat "$LOCK" 2>/dev/null)
    if is_num "$old_pid" && [ "$old_pid" != "$$" ] && [ -r "/proc/$old_pid/cmdline" ]; then
      old_cmd=$(tr '\0' ' ' < "/proc/$old_pid/cmdline" 2>/dev/null)
      case "$old_cmd" in
        *"vivo_iqoo_thermal_killer/service.sh"*"--daemon-loop"*)
          kill -9 "$old_pid" 2>/dev/null
          ;;
      esac
    fi
  fi
  # Chỉ khớp đúng dòng lệnh "sh …/vivo_iqoo_thermal_killer/service.sh --daemon-loop" (2 trường cuối),
  # tránh diệt nhầm shell khác chỉ tình cờ chứa chuỗi này.
  for pid in $(ps -ef 2>/dev/null | awk '$NF == "--daemon-loop" && $(NF-1) ~ /vivo_iqoo_thermal_killer\/service\.sh$/ {print $2}'); do
    [ "$pid" = "$$" ] && continue
    kill -9 "$pid" 2>/dev/null
  done
}

# ---------------------------------------------------------------- lệnh cho WebUI

signal_daemon() {
  if daemon_pid; then
    kill -USR1 "$DPID" 2>/dev/null && return 0
  fi
  return 1
}

case "$1" in
  --status)
    init_static
    load_config
    build_snap
    saved=""
    [ -r "$SAVED_CLOCKS" ] && saved=$(tr '\n' ' ' < "$SAVED_CLOCKS")
    if daemon_pid; then echo "daemon=$DPID"; else echo "daemon="; fi
    echo "version=$VER"
    for kv in $CONF_SIG; do echo "f_$kv"; done
    echo "bus_lock=$BUS_LOCK"
    case "${CONF_SIG% boost_service=*}" in
      "$PROFILE_GAME") echo "profile=game" ;;
      "$PROFILE_SAVE") echo "profile=save" ;;
      *) echo "profile=custom" ;;
    esac
    echo "snap=$SNAP"
    echo "saved=$saved"
    ov=$(dumpsys thermalservice 2>/dev/null | grep -E -m2 'IsStatusOverride|Thermal Status' | tr -d ' ' | tr '\n' ' ')
    echo "thermal=$ov"
    for z in /sys/class/thermal/thermal_zone*; do
      rd "$z/type"
      case "$RV" in
        cpuss-0|cpuss-1|gpuss-0|msm-skin-therm)
          zt="$RV"; rd "$z/temp"; echo "temp_$zt=$RV" ;;
      esac
    done
    rd /sys/class/power_supply/battery/temp; echo "temp_battery=$RV"
    for policy in $POLICIES; do rd "$policy/scaling_cur_freq"; echo "cur_${policy##*/}=$RV"; done
    rd "$KGSL/gpuclk"; echo "cur_gpu=$RV"
    svc=""
    for s in thermal-engine poweropt-service vivo-vperf-hal-1-0 vendor.perfservice vendor.vivoperfservice; do
      st=$(getprop "init.svc.$s"); [ -n "$st" ] && svc="$svc $s:$st"
    done
    echo "services=${svc# }"
    echo "pem_block=$(grep -c 'UtilPlugin' "$GMOUNTS" 2>/dev/null)"
    rd /sys/rsc/fas/fla_enable; echo "fas=$RV $(stat -c '%a' /sys/rsc/fas/fla_enable 2>/dev/null)"
    exit 0
    ;;
  --set)
    key="$2"; val="$3"
    case "$val" in 0|1) ;; *) echo "ERR giá trị không hợp lệ"; exit 1 ;; esac
    case " $FEATURE_KEYS " in *" $key "*) ;; *) echo "ERR tính năng không hợp lệ"; exit 1 ;; esac
    load_config
    [ "$key" = "thermal_lock" ] && [ "$val" = "1" ] && rm -f "$MODDIR/no_thermal_lock"
    new=""
    for kv in $CONF_SIG; do
      k=${kv%%=*}
      if [ "$k" = "$key" ]; then new="$new $k=$val"; else new="$new $kv"; fi
    done
    CONF_SIG=${new# }
    write_config
    if signal_daemon; then echo "OK"; else echo "OK_NODAEMON"; fi
    exit 0
    ;;
  --profile)
    load_config   # dịch vụ tăng tốc là lựa chọn riêng, đổi chế độ không làm mất
    case "$2" in
      game) CONF_SIG="$PROFILE_GAME boost_service=$F_BOOST_SERVICE"; pname="Chơi game" ;;
      save) CONF_SIG="$PROFILE_SAVE boost_service=$F_BOOST_SERVICE"; pname="Tiết kiệm" ;;
      *) echo "ERR chế độ không hợp lệ"; exit 1 ;;
    esac
    rm -f "$MODDIR/no_thermal_lock"
    write_config
    log "Chuyển chế độ: $pname (từ WebUI)"
    if signal_daemon; then echo "OK"; else echo "OK_NODAEMON"; fi
    exit 0
    ;;
  --bus-lock)
    case "$2" in 0|1) ;; *) echo "ERR giá trị không hợp lệ"; exit 1 ;; esac
    echo "$2" > "$BUS_FILE"
    if [ "$2" = "1" ]; then log "Bật khóa bus bộ nhớ (từ OriginManager)"; else log "Tắt khóa bus bộ nhớ (từ OriginManager)"; fi
    if signal_daemon; then echo "OK"; else echo "OK_NODAEMON"; fi
    exit 0
    ;;
  --save-clocks)
    # OriginManager gửi đúng mức người dùng chọn: "policy0=.. policy0_min=.. gpu_max_mhz=.."
    shift
    args="$*"
    [ -n "$args" ] || { echo "ERR thiếu giá trị"; exit 1; }
    for kv in $args; do
      k=${kv%%=*}; v=${kv#*=}
      case "$k" in
        policy[0-9]|policy[0-9][0-9]|policy[0-9]_min|policy[0-9][0-9]_min|gpu_max_mhz|gpu_min_mhz) ;;
        *) echo "ERR khóa không hợp lệ: $k"; exit 1 ;;
      esac
      is_num "$v" || { echo "ERR giá trị không hợp lệ: $kv"; exit 1; }
    done
    init_static
    load_saved
    new=""
    for kv in $SAVED_SNAP; do
      k=${kv%%=*}
      lookup "$k" "$args"
      if [ -n "$LV" ]; then new="$new $k=$LV"; else new="$new $kv"; fi
    done
    SAVED_SNAP=${new# }
    write_saved
    load_saved   # kiểm tra lại theo dải phần cứng, sai thì chuẩn hóa
    log "Đã lưu mức xung từ OriginManager: $SAVED_SNAP"
    echo "saved=$SAVED_SNAP"
    if signal_daemon; then echo "OK"; else echo "OK_NODAEMON"; fi
    exit 0
    ;;
  --reset-clocks)
    rm -f "$SAVED_CLOCKS"
    log "Đã đặt lại mức xung đã lưu về mặc định (từ WebUI)"
    if signal_daemon; then echo "OK"; else echo "OK_NODAEMON"; fi
    exit 0
    ;;
  --clear-log)
    : > "$LOG"
    echo "OK"
    exit 0
    ;;
  --once)
    init_static
    load_config
    load_saved
    run_cycle
    exit 0
    ;;
esac

if [ "$1" = "--daemon-loop" ]; then
  echo -1000 > /proc/self/oom_score_adj 2>/dev/null
  echo "$$" > "$LOCK" 2>/dev/null
  trap 'RELOAD_REQ=1' USR1 HUP
  init_static
  load_config
  load_saved
  [ -r "$STOPPED_LIST" ] && STOPPED_SVCS=$(tr '\n' ' ' < "$STOPPED_LIST") && STOPPED_SVCS=${STOPPED_SVCS% }
  log "Khởi chạy $VER PID=$$ (bật màn: ${INTERVAL_ON}s | tắt màn: ${INTERVAL_OFF}s)"
  log "Mức xung đang giữ: $SAVED_SNAP"
  case "${CONF_SIG% boost_service=*}" in *=0*) log "Tính năng đang tắt:$(for kv in ${CONF_SIG% boost_service=*}; do case $kv in *=0) printf ' %s' "${kv%=0}";; esac; done)" ;; esac
  apply_disabled_features
  nap_init
  run_cycle
  WAS_OFF=0
  while :; do
    check_owner
    [ "$RELOAD_REQ" -eq 1 ] && handle_reload
    if is_screen_on; then
      [ "$WAS_OFF" -eq 1 ] && SVC_CHECK_NOW=1
      WAS_OFF=0
      run_cycle
      now_uptime
      if [ "$UP" -lt "$TUNER_UNTIL" ]; then
        nap "$INTERVAL_TUNER"
      else
        nap "$INTERVAL_ON"
      fi
    else
      WAS_OFF=1
      # Tắt màn hình: tạm thả bus (không hao pin khi để trong túi), bật màn hình khóa lại
      if [ "$BUS_HELD" -eq 1 ]; then release_bus; BUS_SCREEN_OFF=1; fi
      # Ngủ tối đa INTERVAL_OFF nhưng cứ 2 giây xem màn hình (đọc sysfs, không fork):
      # bật màn hình là khóa bus / áp lại xung ngay, không phải đợi hết 45 giây
      off_t=0
      while [ "$off_t" -lt "$INTERVAL_OFF" ]; do
        nap "$INTERVAL_OFF_POLL"
        off_t=$((off_t + INTERVAL_OFF_POLL))
        [ "$RELOAD_REQ" -eq 1 ] && break
        is_screen_on && break
      done
    fi
  done
fi

kill_duplicate_daemons
nohup sh "$0" --daemon-loop </dev/null >/dev/null 2>&1 &
NEWPID=$!
echo "$NEWPID" > "$LOCK"
log "Tiến trình nền $VER đang chạy PID=$NEWPID"
