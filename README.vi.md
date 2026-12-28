<div align="center">

# vivo / iQOO Thermal Killer & Clock Unlocker

[🇺🇸 English](README.md) · **🇻🇳 Tiếng Việt** · [🇨🇳 简体中文](README.zh.md) · [🇷🇺 Русский](README.ru.md)

**Tắt điều khiển nhiệt độ CPU/GPU & Mở khóa tùy chỉnh xung nhịp 100% RAM Runtime cho vivo / iQOO (OriginOS · FuntouchOS · Snapdragon)**

[![Release](https://img.shields.io/github/v/release/huyzxr/vivo-iqoo-thermal-killer?style=for-the-badge&color=007aff&label=Phiên%20bản)](https://github.com/huyzxr/vivo-iqoo-thermal-killer/releases/latest)
[![Downloads](https://img.shields.io/github/downloads/huyzxr/vivo-iqoo-thermal-killer/total?style=for-the-badge&color=34c759&label=Lượt%20tải)](https://github.com/huyzxr/vivo-iqoo-thermal-killer/releases)
[![Pages](https://img.shields.io/badge/GitHub%20Pages-Trang%20giới%20thiệu-5856d6?style=for-the-badge)](https://huyzxr.github.io/vivo-iqoo-thermal-killer/?lang=vi)
[![Runtime](https://img.shields.io/badge/100%25%20RAM-skip__mount-af52de?style=for-the-badge)](#cơ-chế-hoạt-động)
[![License](https://img.shields.io/badge/License-MIT-636366?style=for-the-badge)](LICENSE)

**[🌐 Trang Giới Thiệu (GitHub Pages)](https://huyzxr.github.io/vivo-iqoo-thermal-killer/?lang=vi)** ·
**[⬇️ Tải Module (.zip) v2.9.19-unlock](https://github.com/huyzxr/vivo-iqoo-thermal-killer/releases/download/v2.9.19-unlock/vivo_iqoo_thermal_killer_v2.9.19-unlock.zip)** ·
**[📜 Changelog](CHANGELOG.md)**

</div>

---

## Giới thiệu

**vivo/iQOO Thermal Killer (`v2.9.19-unlock`)** là module **KernelSU / KernelSU Next / APatch / Magisk** giúp gỡ giới hạn nhiệt CPU/GPU và ngăn hệ thống OriginOS/FuntouchOS (`thermal-engine`, `PEM`, `GameWatch RSC FAS`, `msm_performance`, `WALT fmax_cap`) tự ý bóp hoặc ghi đè xung nhịp, giúp **3C CPU Manager**, **Scene**, **FKM** tùy chỉnh tần số tự do và ổn định.

- **100% RAM Runtime (`skip_mount`):** Không chỉnh sửa phân vùng `/system` hay `/vendor`, sạch **Play Integrity**, an toàn cho **TempRoot**, khởi động lại sau khi gỡ là về nguyên bản 100%.
- **Giữ nguyên bảo vệ sạc & pin:** Tự động bỏ qua toàn bộ `cooling_device` liên quan đến `*chg*`, `*charger*`, `*battery*`, `*usb*`, `*bcl*`.
- **Tiết kiệm pin chờ:** Tuần tra mỗi **4 giây** khi bật màn hình (2 giây khi đang mở app chỉnh xung), ngủ **45 giây** khi tắt màn hình, gần như không tạo tiến trình con.

---

## Điểm mới nổi bật trong `v2.9.19-unlock` (gồm cả v2.9.18 → v2.9.7)

| Hạng mục | Lỗi ở bản trước | Đã sửa |
| :--- | :--- | :--- |
| **Tiến trình nền không còn bị giết theo app (v2.9.19)** | Chạy từ WebUI / nút Hành động thì tiến trình nền nằm chung nhóm tiến trình với app quản lý root; vivo dọn app đó (rms_ams / ActivityManager, hay xảy ra khi chơi game) là cả nhóm bị SIGKILL → không còn ai gỡ cooling device và giữ mức xung | Khi khởi động, tiến trình nền tự chuyển về nhóm gốc. Đã thử trên V2352A: chạy từ trong SukiSU rồi đóng hẳn SukiSU → tiến trình nền vẫn sống |
| **Bỏ công tắc dịch vụ tăng tốc (v2.9.18)** | Công tắc *Giữ dịch vụ tăng tốc của vivo* (v2.9.16, v2.9.17) làm xung lúc nghỉ cao hơn; đo lúc đóng app trên V2352A, khung hình đầu tiên không nhanh hơn | Bỏ công tắc; `vivo-vperf-hal-1-0` lại bị dừng cùng các dịch vụ nhiệt, xung tối thiểu giữ đúng mức bạn đã lưu |
| **Ghi chú rõ cho từng công tắc (v2.9.17)** | Mô tả công tắc trong WebUI ngắn và nhiều thuật ngữ | Mỗi công tắc ghi rõ làm gì và tắt thì sao (4 ngôn ngữ). |
| **Khóa lại ngay khi bật màn hình (v2.9.15)** | Tắt màn hình module ngủ 45 giây, bật màn hình giữa chừng thì bus bộ nhớ ở mức thấp tới 45 giây | Khi tắt màn hình vẫn xem màn hình mỗi 2 giây (không fork); bật màn hình là khóa bus / áp xung lại ngay |
| **Khóa bus bộ nhớ (v2.9.14)** | DDR / LLCC / L3 tự hạ tốc khi tải nhẹ, lúc tải tăng đột ngột CPU/GPU phải chờ dữ liệu | Công tắc trong OriginManager (`--bus-lock 1`) giữ bus ở mức cao nhất; tự thả khi tắt màn hình và ở chế độ Tiết kiệm |
| **App OriginManager / lưu nhầm min (v2.9.14)** | Mở 3C/Scene lúc vivo nâng tạm sàn min khi chạm → module có thể lưu nhầm và ép giữ mức sai | Lệnh `--save-clocks` để app OriginManager lưu đúng mức đã chọn; app chỉnh xung khác phải giữ nguyên ~4 giây mới lưu |
| **Chuyển nhanh chế độ (v2.9.13)** | Muốn tiết kiệm pin phải tắt lẻ từng tính năng | Mục **Chế độ nhanh** trên WebUI: 🎮 **Chơi game** (bật hết) / 🔋 **Tiết kiệm** (cho vivo PEM/FAS hạ xung khi dùng nhẹ, **vẫn tắt giới hạn nhiệt**); dòng lệnh `service.sh --profile game\|save` |
| **Gỡ chặn PEM không ăn (v2.9.13)** | Root TempRoot: tiến trình nền ở namespace mount riêng, tắt *Chặn PEM* chỉ gỡ bản sao — hệ thống vẫn bị chặn | Chặn/gỡ chặn trong namespace của init (`nsenter -t 1 -m`), kiểm tra theo `/proc/1/mounts`; khởi động lại PEM theo đúng tên tiến trình `com.pemPieProcess` (trước đây tìm `com.vivo.pem` nên không bao giờ khởi động lại được) |
| **WebUI đa ngôn ngữ (v2.9.12)** | Giao diện chỉ có tiếng Việt | Nút 🌐 trên thanh tiêu đề: **Tiếng Việt / English / 中文 / Русский**, đổi ngay không cần tải lại; lần đầu tự chọn theo ngôn ngữ máy và ghi nhớ lựa chọn |
| **Chạy trùng tiến trình nền (v2.9.11)** | Root TempRoot (`ksud late-load` qua adb) làm tiến trình nền bỏ qua SIGTERM; ngay sau đó `ksud soft-reboot` chạy lại `service.sh` nhưng không diệt được bản cũ → 2 bản chạy song song, tắt tính năng trên WebUI có thể không ăn | Diệt bản cũ bằng **SIGKILL** + **khóa sở hữu** (bản cũ tự thoát khi thấy bản mới hơn); chỉ khớp đúng dòng lệnh tiến trình nền khi quét |
| **Nguồn & tác giả trong WebUI (v2.9.10)** | Không có thông tin tác giả / liên kết nguồn trong giao diện module | Thẻ tác giả @huyzxr với **avatar GitHub tự đồng bộ** (5 phút / mỗi lần mở lại), tên & bio từ GitHub API, liên kết mã nguồn / bản phát hành / trang giới thiệu / changelog, **tự báo khi có bản mới** |
| **Giao diện WebUI (v2.9.9)** | Muốn tắt một tính năng phải sửa file / gỡ module | Nút **Mở** trong trình quản lý root: xem nhiệt độ, xung, trạng thái nhiệt và **bật/tắt 7 tính năng** ngay lập tức; tắt tính năng nào module hoàn tác phần đó |
| **Game tụt FPS khi nóng (v2.9.8)** | `vendor.thermal-hal` đổi severity ~39 lần/giây quanh 95°C → Android báo **CRITICAL** dồn dập cho game & GameCube, chúng tự hạ FPS | Khóa trạng thái nhiệt framework = 0 bằng `cmd thermalservice override-status 0` (tắt bằng file `no_thermal_lock`) |
| **Hạ xung trong 3C / Scene bị nhảy lại** | Mỗi lần xóa cooling / dừng daemon, module ép toàn bộ CPU/GPU về bản lưu cũ (thường là mức max) → mức bạn vừa hạ bị ghi đè sau vài giây | Mức xung **chỉ thay đổi khi app chỉnh xung đang mở** (3C, Scene, FKM, SmartPack, Kernel Adiutor; +12s sau khi rời app). Mọi ghi đè khác bị kéo về đúng mức bạn đặt — kể cả khi bạn **hạ** xung |
| **GPU max bị xóa (`thermal_pwrlevel`)** | Ghi `thermal_pwrlevel = 0` mỗi chu kỳ, trong khi kgsl dùng chính nó để lưu `max_clock_mhz` → GPU luôn bị đẩy về 1100 MHz | Không ghi `thermal_pwrlevel` nữa; bóp GPU của kernel được gỡ qua cooling device `devfreq`/`gpu` |
| **Xóa cooling → "khôi phục" thừa** | Xóa cooling bị coi là thermal can thiệp → ghi đè toàn bộ xung | Kernel tự nhả trần QoS sau khi `cur_state = 0`, module không ghi gì thêm |
| **Mức min & áp khi khởi động** | Chỉ lưu `scaling_max_freq`; `scaling_min_freq` bị reset về thấp nhất mỗi lần khởi chạy | Lưu & giữ cả **CPU min/max từng cụm và GPU min/max**, tự áp lại sau boot / soft reboot (3C không cần bật "áp khi khởi động") |
| **Tốn CPU nền** | ~11 lần `getprop` + nhiều `cat` / `sleep` mỗi 4s (~1,8 s CPU/phút) | Đọc sysfs bằng builtin `read`, ngủ bằng `read -t` trên FIFO, kiểm tra dịch vụ mỗi 60s → **~0,5 s CPU/phút** |
| **Xem trạng thái** | Phải đọc log bằng root | Nút **Hành động (▶)** trong KernelSU / SukiSU / APatch / Magisk hiển thị xung, dịch vụ, nhiệt độ & log |
| **Nhận diện soft reboot (`get_zygote_pid`)** | `pidof zygote64 \| awk '{print $1}'` bắt nhầm tiến trình app vừa `fork` → báo giả soft reboot & tự xóa `scaling_min_freq` / GPU `min_freq` | Chỉ nhận tiến trình `zygote64`/`zygote` có **`PPid == 1`** + đường nhanh kiểm tra PID cũ |
| **Lọc `freq_qos` (`init_valid_freqs`)** | Quên nạp `scaling_boost_frequencies` (`2.80 / 3.01 GHz`), không lọc `9999999` và dòng `cluster_num = 3` → báo giả PEM ghi đè & kéo ngược xung của 3C | Nạp đủ `scaling_available_frequencies` + `scaling_boost_frequencies` + `cpuinfo_{min,max}_freq`, chỉ đọc dòng plist `(` và bỏ `9999999` |
| **Lưu xung tự chỉnh (`SAVED_CLOCKS`)** | Có thể lưu nhầm mức xung đang bị `thermal-engine` bóp lúc mới respawn | Kiểm tra cờ `COOLING_CLEARED` / `has_active_thermal_throttle` + **xác nhận ổn định 2 chu kỳ sạch** trước khi lưu; tự khôi phục ngay sau khi chặn thermal |
| **WALT `sched_fmax_cap`** | Chỉ gỡ lúc khởi chạy, dễ bị `vivosymphonyservice` / `gamewatch` hạ lại (vd. 2.61 / 2.80 GHz) | Kiểm tra nhẹ **mỗi chu kỳ** (0 fork, chỉ ghi khi có cụm `< cpuinfo_max_freq`) |
| **Khởi chạy daemon** | Quét `tr` qua toàn bộ `/proc/[0-9]*` tốn ~32 giây & báo lỗi stderr | Dùng `.daemon.lock` + `ps -ef` → khởi chạy **< 1 giây**, 0 lỗi |

---

## Cơ chế hoạt động

1. **Dừng dịch vụ nhiệt & ép xung hệ thống:** `thermal-engine`, `thermal-engine-v2`, `poweropt-service`, `vivo-vperf-hal-1-0`, `vendor.perfservice`, `vendor.vivoperfservice`, `perf2-hal-1-0` (không lặp dừng `vendor.thermal-hal` để tránh vòng lặp spawn-kill).
2. **Xóa trạng thái `cooling_device` CPU/GPU:** Đặt `cur_state = 0` cho CPU/GPU (gồm `devfreq-kgsl` / `gpu`) và `throttling = 0` trên `kgsl-3d0` (không ghi `thermal_pwrlevel` để giữ GPU max người dùng đặt), **không đụng** tới cooling của sạc/pin/USB/BCL.
3. **Gỡ khóa `msm_performance` đa nhân kernel:** Hỗ trợ đồng thời `/sys/kernel/msm_performance/parameters` (GKI 6.1/6.6+) và `/sys/module/msm_performance/parameters` (kernel cũ).
4. **Chặn kép `com.vivo.pem` & `RSC FAS`:**
   - Bind-mount XML rỗng trên RAM đè lên `com.ueppp.misc.cpu.UtilPlugin/*.xml`.
   - Tắt & khóa chỉ đọc (`0444`) `/sys/rsc/fas/enable`, `/sys/rsc/fas/fla_enable`, `/sys/rsc/fas/fla_min_cap_guarantee`.
   - Theo dõi `/sys/rsc/fas/fla_freq_qos_req` chuẩn bảng tần số (gồm cả tần số boost).
5. **Giữ trọn trần WALT:** Đặt `/proc/sys/walt/sched_sbt_pause_cpus = 0` và mở khóa `/proc/sys/walt/sched_fmax_cap` mỗi chu kỳ.
6. **Giữ đúng mức xung người dùng (`/data/adb/.vivo_thermal_killer_clocks`):** Lưu CPU min/max từng cụm + GPU min/max. Chỉ nhận mức mới khi app chỉnh xung đang hiển thị (`oom_score_adj <= 100`) hoặc trong 12s sau khi rời app; ngoài ra mọi thay đổi (thermal, PEM, GameWatch, perf HAL, soft reboot) đều bị kéo về mỗi chu kỳ. Chưa có bản lưu → mặc định mở hết (hw min / hw max).
7. **Khóa trạng thái nhiệt Android:** `cmd thermalservice override-status 0` (kiểm tra lại mỗi 60s và sau soft reboot) để game / GameCube không nhận cảnh báo nhiệt rồi tự hạ FPS. Tạo file `no_thermal_lock` trong thư mục module để tắt.

---

## Cài đặt

1. Tải file ZIP phát hành mới nhất: **[vivo_iqoo_thermal_killer_v2.9.19-unlock.zip](https://github.com/huyzxr/vivo-iqoo-thermal-killer/releases/download/v2.9.19-unlock/vivo_iqoo_thermal_killer_v2.9.19-unlock.zip)**.
2. Mở **KernelSU / KernelSU Next / APatch / Magisk** → mục **Mô-đun** → **Cài đặt từ bộ nhớ** → chọn file ZIP vừa tải.
3. Khởi động lại thiết bị.

### Kiểm tra log hoạt động (Root)
```sh
cat /data/adb/modules/vivo_iqoo_thermal_killer/thermal_killer.log
```

### Đóng gói lại từ mã nguồn
```sh
./build.sh
```
File ZIP đầu ra nằm tại `dist/vivo_iqoo_thermal_killer_v2.9.19-unlock.zip`.

---

## Cảnh báo an toàn nhiệt độ

> [!WARNING]
> Module này **tắt giới hạn nhiệt CPU/GPU bằng phần mềm** để giữ hiệu năng tối đa.
> - **Không nên khóa cứng `min = max` liên tục** trong 3C CPU Manager / Scene khi không dùng tản nhiệt ngoài (sò lạnh), vì CPU có thể dễ dàng vượt 80–85°C và làm nóng pin/màn hình AMOLED.
> - Khuyến nghị chỉ nâng trần **`scaling_max_freq`** và để **`scaling_min_freq`** ở mức thấp mặc định (`364 / 480 MHz`, GPU `min` ở `255 MHz`) để máy tự hạ xung mát mẻ khi tải nhẹ.

---

## Tác giả & Ghi công

- Nền tảng gốc: **酷安: 怎又心存妄想** · **OriginHooks**
- Vá lỗi, tối ưu hóa (`v2.9.19-unlock`), đóng gói & phát hành: **[@huyzxr](https://github.com/huyzxr)**
- Giấy phép: [MIT License](LICENSE)
