# Lịch sử phiên bản (Changelog)

## v2.9.19-unlock (versionCode 48) — 2026-12-29

### Sửa lỗi tiến trình nền bị vivo giết theo app
- **Vấn đề:** chạy từ WebUI (nút Khởi động lại) hoặc nút Hành động, tiến trình nền nằm chung nhóm tiến trình (cgroup `apps/uid_X/pid_Y`) với app quản lý root. Khi vivo dọn app đó (`rms_ams` / `ActivityManager` trong system_server, hay xảy ra lúc chơi game vì thiếu RAM) cả nhóm bị SIGKILL, kể cả tiến trình nền có `oom_score_adj -1000`. Đo trên V2352A: tiến trình nền chết khoảng 20 giây sau khi khởi động. Từ đó không còn ai gỡ cooling device khi máy nóng hay giữ mức xung đã lưu → dễ lag khi chơi lâu.
- **Sửa:** khi khởi động, tiến trình nền tự chuyển về nhóm gốc (`/sys/fs/cgroup`) và ghi vào nhật ký "Đã tách tiến trình nền khỏi nhóm tiến trình của app …".
- **Đã thử trên V2352A:** chạy tiến trình nền từ bên trong nhóm của SukiSU, rồi đóng hẳn SukiSU (force-stop) → tiến trình nền vẫn sống, không nhận tín hiệu giết nào.

## v2.9.18-unlock (versionCode 47) — 2026-12-28

### Bỏ công tắc dịch vụ tăng tốc của vivo
- Bỏ công tắc **Giữ dịch vụ tăng tốc của vivo** (có ở 2.9.16 và 2.9.17). `vivo-vperf-hal-1-0` lại bị dừng cùng các dịch vụ nhiệt như bản 2.9.15.
- **Lý do:** đo trên V2352A lúc đóng app, dù công tắc bật và CPU ở xung cao nhất, khung hình đầu tiên vẫn mất 29, 36 và 126 ms (3 lần), so với 26–40 ms khi tắt (5 lần). Đổi lại, xung lúc nghỉ cao hơn.
- Đang bật công tắc này ở bản cũ thì không phải làm gì: khóa `boost_service` còn sót trong cấu hình được bỏ qua, xung tối thiểu trở về đúng mức đã lưu.
- Ghi chú cho từng công tắc của bản 2.9.17 vẫn giữ nguyên.

## v2.9.17-unlock (versionCode 46) — 2026-12-28

### WebUI: ghi chú rõ cho từng công tắc
- Mỗi công tắc giờ có 2 dòng: **làm gì** và **tắt thì sao** (Tiếng Việt / English / 中文 / Русский). Ví dụ *Giữ mức xung đã chỉnh* ghi rõ cần bật để khóa bus bộ nhớ hoạt động; *Gỡ bóp xung của kernel* ghi rõ luôn giữ bảo vệ sạc / pin / BCL.
- Công tắc **Giữ dịch vụ tăng tốc của vivo** chuyển xuống **cuối danh sách**, vẫn **mặc định tắt** (thiếu khóa `boost_service` trong cấu hình = tắt).
- Sửa mô tả công tắc này cho đúng thực tế: đo trên V2352A, khi bật thì vperf giữ sàn cụm tiết kiệm ở 902 MHz liên tục (hơn 30 giây, màn hình bật, chỉ mở một app), không chỉ nâng xung trong chốc lát. Trần xung vẫn giữ nguyên; tắt lại thì module trả sàn Tối thiểu về đúng mức đã lưu ngay.

## v2.9.16-unlock (versionCode 45) — 2026-12-27

### Công tắc riêng cho dịch vụ tăng tốc của vivo
- **Trước đây:** công tắc *Dừng dịch vụ nhiệt hệ thống* dừng luôn `vivo-vperf-hal-1-0`, dịch vụ nâng xung trong chốc lát khi mở app và cuộn.
- **Mới:** công tắc **Giữ dịch vụ tăng tốc của vivo** (`boost_service`, mặc định **tắt**, tức là như bản cũ). Bật lên thì dịch vụ này được chạy, còn các dịch vụ nhiệt vẫn bị dừng. Chỉ có tác dụng khi công tắc đầu tiên đang bật.
- Đo trên V2352A (~20 giây, chỉ chạy riêng dịch vụ này): trần xung giữ ở mức cao nhất trong 169/170 mẫu, cooling bằng 0. Chưa đo mức độ mượt.
- Khi công tắc bật, module không kéo xuống **sàn xung** cao hơn mức đã lưu và không lưu sàn đó thành mức của người dùng; trần xung vẫn được giữ như cũ. Vì vậy, muốn đổi sàn min trong 3C / Scene thì tắt công tắc này trước.
- Đổi chế độ 🎮 / 🔋 không làm thay đổi công tắc này.

## v2.9.15-unlock (versionCode 44) — 2026-12-26

### Sửa lỗi bus bộ nhớ chưa khóa lại sau khi bật màn hình
- **Vấn đề:** tắt màn hình thì module thả khóa bus rồi ngủ một mạch 45 giây. Bật màn hình giữa chừng thì DDR / LLCC / L3 vẫn ở mức thấp nhất (vd. 547 / 300 / 614 MHz) tới 45 giây dù đã bật "Khóa ở mức cao nhất"; xung CPU/GPU cũng áp lại chậm.
- **Sửa:** khi tắt màn hình vẫn ngủ tối đa 45 giây nhưng cứ 2 giây xem màn hình (đọc sysfs, không fork) → bật màn hình là khóa bus và áp lại xung ngay.

## v2.9.14-unlock (versionCode 43) — 2026-12-26

### Hỗ trợ app OriginManager
- Lệnh mới `service.sh --save-clocks "policy0=… policy0_min=… … gpu_max_mhz=… gpu_min_mhz=…"`: lưu **đúng** mức xung người dùng chọn rồi báo tiến trình nền nạp lại. Khóa/giá trị sai bị từ chối; giá trị ngoài dải phần cứng được chuẩn hóa.
- App **OriginManager** (chỉnh xung CPU/GPU đơn giản) gọi lệnh này khi bấm Áp dụng, nên module giữ đúng mức đã chọn.

### Khóa bus bộ nhớ (DDR / LLCC / L3) ở mức cao nhất
- Công tắc mới trong OriginManager; lệnh `service.sh --bus-lock 0|1` (lưu ở `/data/adb/.vivo_thermal_killer_bus`), `--status` có `bus_lock=`.
- Đặt sàn `boost_freq` của DDR / LLCC / L3 bằng mức tối đa phần cứng (trên máy thử: DDR 4224 · LLCC 1066 · L3 1594 MHz) → khung hình đều hơn khi tải đổi liên tục. Không ép xung: vẫn trong dải chip cho phép, 100% RAM.
- **Tự thả khi tắt màn hình** (không hao pin khi để trong túi) và ở chế độ 🔋 Tiết kiệm; bật màn hình / về 🎮 Chơi game là khóa lại. `uninstall.sh` trả bus về mặc định.

### Sửa lỗi lưu nhầm sàn min bị vivo nâng tạm
- **Vấn đề:** khi app chỉnh xung (3C, Scene…) đang mở, module lưu bất kỳ mức nào ổn định 1 chu kỳ (~2 giây). vivo nâng tạm sàn min khi chạm màn hình (vd. cụm nhỏ 364 → 1113 MHz) nên đôi khi bị lưu thành mức của người dùng, sau đó module còn ép giữ mức sai này.
- **Sửa:** phải giữ nguyên **2 chu kỳ liên tiếp (~4 giây)** mới lưu.

## v2.9.13-unlock (versionCode 42) — 2026-12-26

### Chuyển nhanh chế độ 🎮 Chơi game / 🔋 Tiết kiệm
- WebUI có mục **Chế độ nhanh** phía trên danh sách tính năng: một lần bấm là đổi cả nhóm tính năng; chế độ đang dùng được tô sáng; bật/tắt lẻ từng tính năng thì hiện **Tuỳ chỉnh**.
- **🎮 Chơi game:** bật tất cả (chặn PEM, khoá RSC FAS, giữ mức xung đã chỉnh).
- **🔋 Tiết kiệm:** tắt *Chặn PEM*, *Khoá RSC FAS*, *Giữ mức xung* để vivo được hạ xung khi dùng nhẹ. **Vẫn giữ tắt** thermal-engine, cooling, khoá trạng thái nhiệt và trần xung kernel — không bật lại giới hạn nhiệt.
- Dòng lệnh: `service.sh --profile game|save`; `--status` có thêm `profile=game|save|custom`.
- Có đủ 4 ngôn ngữ (vi / en / zh / ru).

### Sửa lỗi tắt "Chặn com.vivo.pem" không có tác dụng (root TempRoot)
- **Vấn đề:** tiến trình nền chạy qua `ksud late-load` nằm trong **namespace mount riêng**. Khi tắt tính năng, lệnh `umount` chỉ gỡ bản sao trong namespace đó; init, zygote và system_server vẫn giữ bind-mount, nên PEM **vẫn bị chặn** dù nhật ký báo đã gỡ.
- **Sửa:** mọi thao tác chặn/gỡ chặn PEM chạy trong namespace của init (`nsenter -t 1 -m`) và kiểm tra theo `/proc/1/mounts`; gỡ hết mọi lớp nếu bị mount chồng. `uninstall.sh` cũng gỡ theo cách này.

### Sửa lỗi không khởi động lại được PEM
- Trên OriginOS mới, app `com.vivo.pem` chạy dưới tên tiến trình **`com.pemPieProcess`**, nên lệnh `pidof com.vivo.pem` không tìm thấy gì: PEM **chưa từng được khởi động lại** sau khi chặn/gỡ chặn và giữ nguyên cấu hình đã nạp từ lúc khởi động.
- Nay tìm theo cả hai tên rồi khởi động lại (tiến trình thường trực, Android tự mở lại ngay) để PEM nạp đúng cấu hình của chế độ hiện tại. `uninstall.sh` cũng khởi động lại PEM để trả cấu hình gốc.

## v2.9.12-unlock (versionCode 41) — 2026-12-26

### WebUI đa ngôn ngữ
- Thêm nút 🌐 trên thanh tiêu đề để chọn ngôn ngữ giao diện: **Tiếng Việt, English, 中文（简体）, Русский**.
- Đổi ngôn ngữ có hiệu lực ngay (không tải lại trang), kể cả dữ liệu đang hiển thị: trạng thái nhiệt, tên cụm CPU, thông báo, hộp xác nhận, thông tin GitHub; ngày và dấu thập phân theo từng ngôn ngữ.
- Lần đầu mở tự chọn theo ngôn ngữ của máy (không phải vi / zh / ru thì dùng tiếng Anh) và ghi nhớ lựa chọn.
- Nhật ký vẫn do tiến trình nền ghi bằng tiếng Việt (có ghi chú ở các ngôn ngữ khác).
- Màn hình hẹp (< 380px): nhãn trạng thái chỉ hiện chấm màu để tiêu đề không bị cắt.

## v2.9.11-unlock (versionCode 40) — 2026-12-25

### Sửa lỗi chạy trùng tiến trình nền (root TempRoot / `ksud late-load`)
- **Vấn đề:** khi root bằng `ksud late-load` (TempRoot qua adb), các script module chạy trong môi trường **bỏ qua SIGTERM**, và shell không thể gỡ lại trạng thái này cho tiến trình nền. Ngay sau đó SukiSU gọi `ksud soft-reboot` để kích hoạt Zygisk → `service.sh` chạy lần 2, lệnh `kill` (SIGTERM) không diệt được bản cũ → **2 tiến trình nền chạy song song** (gặp thực tế trên iQOO Z9 Turbo). WebUI chỉ báo nạp lại cho 1 bản nên tắt tính năng có thể không có tác dụng.
- **Sửa:**
  - Thay tiến trình nền cũ bằng **SIGKILL** (không thể bị bỏ qua).
  - **Khóa sở hữu:** mỗi tiến trình nền tự ghi PID vào `.daemon.lock` và kiểm tra lại mỗi chu kỳ (builtin, không fork); có bản mới hơn còn sống → tự thoát; khóa mất/hỏng → giành lại.
  - Khi quét, chỉ khớp đúng dòng lệnh `sh …/vivo_iqoo_thermal_killer/service.sh --daemon-loop` để không diệt nhầm tiến trình khác.
  - `uninstall.sh` dừng tiến trình nền bằng SIGKILL và quét mọi bản còn sót.

## v2.9.10-unlock (versionCode 39) — 2026-12-24

### WebUI: Nguồn & tác giả
- Thêm mục **Nguồn & tác giả** cuối giao diện module.
- Thẻ tác giả **@huyzxr**: avatar lấy trực tiếp từ GitHub, **tự đồng bộ theo thời gian thực** (làm mới mỗi 5 phút và mỗi lần mở lại WebUI); tên, bio, số repo & người theo dõi lấy từ GitHub API (lưu tạm 30 phút, vẫn hiện bản lưu khi mất mạng).
- Ghi công nền tảng gốc: **酷安: 怎又心存妄想 · OriginHooks**.
- Liên kết mở bằng trình duyệt: GitHub @huyzxr, mã nguồn (★ sao / fork / giấy phép), bản phát hành, trang giới thiệu, lịch sử thay đổi.
- **Tự báo bản mới:** so phiên bản đang cài với bản phát hành mới nhất trên GitHub, hiện nhãn "Có bản mới" khi cần.

## v2.9.9-unlock (versionCode 38) — 2026-12-24

### Giao diện WebUI bật/tắt tính năng
- Thêm `webroot/index.html` (nút **Mở** trong KernelSU / SukiSU / APatch): giao diện kiểu iOS, tự sáng/tối, tiếng Việt.
- Hiển thị: nhiệt độ CPU / GPU / vỏ máy / pin, trạng thái nhiệt Android, dịch vụ nhiệt hệ thống, xung hiện tại · đang áp · đã lưu của từng cụm CPU và GPU; tự làm mới mỗi 4s.
- **7 công tắc tính năng**, có hiệu lực ngay, không cần khởi động lại:
  `stop_services` (dừng dịch vụ nhiệt), `clear_cooling` (gỡ bóp xung kernel), `thermal_lock` (khóa trạng thái nhiệt), `clock_keep` (giữ mức xung đã chỉnh), `block_pem` (chặn vivo PEM), `lock_fas` (khóa vivo RSC FAS), `unlock_kernel` (gỡ trần msm_performance / WALT / sched_boost).
- **Tắt tính năng nào thì hoàn tác luôn phần đó:** bật lại các dịch vụ đã dừng, `cmd thermalservice reset`, gỡ bind-mount UtilPlugin, trả quyền & giá trị gốc cho node FAS.
- Nút: làm mới, khởi động lại tiến trình nền, đặt lại mức xung đã lưu, xem / xóa nhật ký.

### Tiến trình nền
- Cấu hình lưu ở `/data/adb/.vivo_thermal_killer.conf`; WebUI gửi `SIGUSR1` để tiến trình nền nạp lại ngay (~1–2s).
- CLI mới: `service.sh --status`, `--set <tính_năng> <0|1>`, `--reset-clocks`, `--clear-log`.
- Ghi lại danh sách dịch vụ đã dừng và giá trị gốc của FAS để hoàn tác chính xác.
- Ẩn cảnh báo lặp lại khi boost chạm của vivo tạm nâng mức min cụm nhỏ (không còn spam log).
- File `no_thermal_lock` vẫn được hỗ trợ (tương đương `thermal_lock=0`).

## v2.9.8-unlock (versionCode 37) — 2026-12-24

### Khóa trạng thái nhiệt Android (chống tụt FPS khi chơi game)
- **Vấn đề:** `vendor.thermal-hal` (giữ lại để tránh vòng lặp spawn-kill) vẫn báo severity cho framework. Khi CPU dao động quanh ngưỡng 95°C, nó đổi qua lại `NONE ↔ SEVERE` khoảng **39 lần/giây** (đo trên iQOO Z9 Turbo khi chơi Free Fire). Android báo trạng thái **CRITICAL** dồn dập cho game và `com.vivo.gamecube`, khiến chúng tự hạ FPS / giảm tải.
- **Sửa:** chạy `cmd thermalservice override-status 0` để khóa trạng thái nhiệt framework ở `NONE`. Lệnh được gọi lúc khởi chạy, sau soft reboot và kiểm tra lại mỗi 60s (tự thử lại nếu `system_server` chưa sẵn sàng lúc boot).
- Chỉ là trạng thái phần mềm trong `system_server`, mất khi khởi động lại; **không** ảnh hưởng LMh hay ngưỡng tự tắt máy của phần cứng.
- Tắt tính năng: tạo file `/data/adb/modules/vivo_iqoo_thermal_killer/no_thermal_lock` (module tự `cmd thermalservice reset`).
- Nút Hành động hiển thị trạng thái khóa; `uninstall.sh` chạy `cmd thermalservice reset`.

## v2.9.7-unlock (versionCode 36) — 2026-12-23

### Giữ đúng mức xung bạn chỉnh (3C CPU Manager / Scene / FKM)
- **Sửa lỗi hạ xung tối đa trong 3C bị nhảy lại max:** bỏ cơ chế "khôi phục toàn bộ xung đã lưu" mỗi khi xóa cooling / dừng daemon. Bản lưu cũ cập nhật chậm (cần 2 chu kỳ sạch) nên mức bạn vừa hạ luôn bị ghi đè bằng mức max.
- **Mô hình mới:** bản lưu chỉ thay đổi khi app chỉnh xung (`ccc71.st.cpu`, `ccc71.at*`, `com.omarea.vtools`, `com.franco.kernel`, `com.smartpack.kernelmanager`, `com.grarak.kerneladiutor`) đang hiển thị (`oom_score_adj <= 100`) hoặc trong 12s sau khi rời app. Ngoài ra, mọi thay đổi từ thermal / PEM / GameWatch / perf HAL / soft reboot đều bị kéo về đúng bản lưu mỗi chu kỳ.
- **Sửa lỗi GPU max bị xóa:** trên kgsl, ghi `max_clock_mhz` chính là đặt `thermal_pwrlevel`; bản cũ ghi `thermal_pwrlevel = 0` mỗi chu kỳ nên GPU luôn về 1100 MHz. Nay chỉ xóa cooling device `devfreq-kgsl` / `gpu`; nếu có tiến trình ghi thẳng `thermal_pwrlevel` thì đặt đúng mức người dùng (không phải 0).
- **Lưu & áp lại cả mức min:** CPU `scaling_min_freq` từng cụm và GPU `min_clock_mhz`; thay chức năng "áp khi khởi động" của 3C. Bỏ `release_stuck_min_boost` (từng reset min người dùng về thấp nhất).
- Tự chuyển file lưu định dạng cũ sang định dạng mới (`policyN`, `policyN_min`, `gpu_max_mhz`, `gpu_min_mhz`); thiếu khóa → mặc định mở hết (hw min / hw max).
- Bỏ lớp nhận diện `fla_freq_qos_req` (PEM): việc giữ xung mỗi chu kỳ đã bao phủ.
- Chống spam log: nếu một nguồn khác giữ trần không ghi đè được, cảnh báo 1 lần rồi chỉ thử lại mỗi 8 chu kỳ.

### Hiệu năng
- Đọc sysfs bằng builtin `read` (0 fork), cache danh sách cooling device, ngủ bằng `read -t` trên FIFO thay cho `sleep`.
- Gộp ~11 lệnh `getprop` thành 1; kiểm tra dịch vụ nhiệt mỗi 60s, ngay khi vừa bật màn hình hoặc khi vừa phải kéo xung về.
- CPU nền đo trên iQOO Z9 Turbo: **~1,8 s → ~0,5 s CPU/phút** (gồm tiến trình con).

### Khác
- Thêm `action.sh`: nút Hành động hiển thị xung hiện tại / đang áp / đã lưu, dịch vụ nhiệt, nhiệt độ & log; tự khởi động lại tiến trình nền nếu bị dừng.
- `uninstall.sh` dừng tiến trình nền trước khi dọn dẹp.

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
