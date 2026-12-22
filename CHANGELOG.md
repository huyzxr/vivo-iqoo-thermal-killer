# Lịch sử phiên bản (Changelog)

## v2.9.6-unlock (versionCode 35) — 2026-12-22

### Vá lỗi nghiêm trọng (tương thích hoàn toàn với 3C CPU Manager / Scene)
- **Vá báo giả khởi động lại mềm (`get_zygote_pid` / `is_init_zygote_pid`):**
  - Chỉ nhận tiến trình `zygote64`/`zygote` có `PPid == 1` (cha trực tiếp là `init`), kèm đường nhanh xác thực PID hiện tại trước khi quét `pidof`.
  - Dứt điểm tình trạng bắt nhầm tiến trình ứng dụng con vừa `fork` (ví dụ `com.vivo.gamecube:assistantui`) làm daemon tưởng soft reboot và tự reset `scaling_min_freq` / GPU `min_freq` về thấp nhất.
- **Vá nhận nhầm xung boost & `9999999` là PEM ghi đè (`init_valid_freqs` & `get_qos_oob_signature`):**
  - Bổ sung `scaling_boost_frequencies` (ví dụ `2803200` / `3014400` trên Snapdragon 8s Gen 3), `cpuinfo_max_freq` và `cpuinfo_min_freq` vào bảng tần số hợp lệ `VALID_FREQS`.
  - Chỉ đọc các dòng plist thực sự bắt đầu bằng `(` trong `/sys/rsc/fas/fla_freq_qos_req` (loại bỏ header `platform_maxfreq` và footer `cluster_num = 3`), lọc bỏ giá trị `9999999` của `msm_performance` và loại bỏ fork `awk` trong vòng lặp.
- **Chống lưu nhầm xung bị `thermal-engine` bóp vào `SAVED_CLOCKS`:**
  - Thêm cờ `COOLING_CLEARED` và kiểm tra trực tiếp `has_active_thermal_throttle()`.
  - Yêu cầu mức xung mới ổn định **2 chu kỳ sạch liên tiếp** mới lưu vào `/data/adb/.vivo_thermal_killer_clocks`, đồng thời tự khôi phục lại xung đã lưu ngay khi vừa dừng dịch vụ hoặc xóa cooling.

### Cải thiện hiệu năng & độ ổn định
- **Mở trần WALT `sched_fmax_cap` mỗi chu kỳ:** Tự động phát hiện và gỡ khi dịch vụ hệ thống (`vivosymphonyservice` / `gamewatch`) hạ `/proc/sys/walt/sched_fmax_cap` thấp hơn `cpuinfo_max_freq` (thuần shell builtin, 0 fork, chỉ ghi khi có cụm bị kìm).
- **Tách cờ mở khóa sàn/trần `msm_performance` (`MSM_MIN_UNLOCKED`):** Chỉ nhả `scaling_min_freq` khi sàn `cpu_min_freq` thực sự bị kẹt, không làm mất `min_freq` người dùng tự đặt nếu chỉ gỡ trần `cpu_max_freq`.
- **Tối ưu khởi chạy `kill_duplicate_daemons()`:** Dùng `.daemon.lock` + `ps -ef` thay cho vòng lặp `tr` qua toàn bộ `/proc/[0-9]*`, rút ngắn thời gian khởi động từ ~32 giây xuống dưới **1 giây** và loại bỏ lỗi stderr.
- **Hỗ trợ cập nhật trực tuyến (`updateJson`):** Tích hợp `update.json` chuẩn KernelSU / Magisk / APatch.

## v2.9.5-unlock (versionCode 34)
- Hỗ trợ gỡ khóa sàn/trần Qualcomm `msm_performance` trên cả kernel GKI 6.6+ (`/sys/kernel/msm_performance/parameters/cpu_{min,max}_freq`) lẫn kernel cũ (`/sys/module/msm_performance/parameters/...`).
- Tắt & khóa chỉ đọc (`0444`) `/sys/rsc/fas/enable`, `/sys/rsc/fas/fla_enable`, `/sys/rsc/fas/fla_min_cap_guarantee`.
- Chặn kép `com.vivo.pem` (bind-mount RAM `com.ueppp.misc.cpu.UtilPlugin` + lọc `fla_freq_qos_req`).
- Dừng dịch vụ nhiệt/hiệu năng hệ thống (`thermal-engine`, `poweropt-service`, `vivo-vperf-hal-1-0`, `vendor.perfservice`, `vendor.vivoperfservice`...), giữ nguyên cooling pin/sạc/BCL.
- 100% RAM runtime (`skip_mount`), tuần tra 4s khi bật màn hình / 45s khi tắt màn hình.
