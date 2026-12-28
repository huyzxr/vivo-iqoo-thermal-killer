<div align="center">

# vivo / iQOO Thermal Killer & Clock Unlocker

**🇺🇸 English** · [🇻🇳 Tiếng Việt](README.vi.md) · [🇨🇳 简体中文](README.zh.md) · [🇷🇺 Русский](README.ru.md)

**Disable CPU/GPU Thermal Throttling & Unlock 100% RAM-Runtime Clock Tuning for vivo / iQOO (OriginOS · FuntouchOS · Snapdragon)**

[![Release](https://img.shields.io/github/v/release/huyzxr/vivo-iqoo-thermal-killer?style=for-the-badge&color=007aff&label=Release)](https://github.com/huyzxr/vivo-iqoo-thermal-killer/releases/latest)
[![Downloads](https://img.shields.io/github/downloads/huyzxr/vivo-iqoo-thermal-killer/total?style=for-the-badge&color=34c759&label=Downloads)](https://github.com/huyzxr/vivo-iqoo-thermal-killer/releases)
[![Pages](https://img.shields.io/badge/GitHub%20Pages-Project%20Site-5856d6?style=for-the-badge)](https://huyzxr.github.io/vivo-iqoo-thermal-killer/)
[![Runtime](https://img.shields.io/badge/100%25%20RAM-skip__mount-af52de?style=for-the-badge)](#how-it-works)
[![License](https://img.shields.io/badge/License-MIT-636366?style=for-the-badge)](LICENSE)

**[🌐 Project Page (GitHub Pages)](https://huyzxr.github.io/vivo-iqoo-thermal-killer/)** ·
**[⬇️ Download Module (.zip) v2.9.19-unlock](https://github.com/huyzxr/vivo-iqoo-thermal-killer/releases/download/v2.9.19-unlock/vivo_iqoo_thermal_killer_v2.9.19-unlock.zip)** ·
**[📜 Changelog](CHANGELOG.md)**

</div>

---

## Overview

**vivo/iQOO Thermal Killer (`v2.9.19-unlock`)** is a **KernelSU / KernelSU Next / APatch / Magisk** module that removes CPU/GPU thermal throttling and stops OriginOS/FuntouchOS (`thermal-engine`, `PEM`, `GameWatch RSC FAS`, `msm_performance`, `WALT fmax_cap`) from capping or overwriting your clocks, allowing **OriginManager**, **3C CPU Manager**, **Scene**, and **FKM** to tune frequencies freely and reliably.

- **100% RAM Runtime (`skip_mount`):** Zero modifications to `/system` or `/vendor`, clean **Play Integrity**, safe for **TempRoot**, and removing the module + rebooting restores stock 100%.
- **Battery & Charging Protection Kept Intact:** Automatically skips every `cooling_device` related to `*chg*`, `*charger*`, `*battery*`, `*usb*`, and `*bcl*`.
- **Battery-Friendly Standby:** Patrols every **4 seconds** while screen-on (2 seconds while a clock tuner is open), sleeps up to **45 seconds** while screen-off (with 0-fork 2s screen checks), with near-zero child process spawns.

---

## Highlights in `v2.9.19-unlock` (including v2.9.18 → v2.9.6)

| Feature / Area | Previous Issue | Fix / Improvement |
| :--- | :--- | :--- |
| **Daemon no longer killed with apps (v2.9.19)** | Started from the WebUI / Action button, the background daemon sat in the manager app's process group; when vivo cleaned that app (rms_ams / ActivityManager, common while gaming) the whole group got SIGKILL, so cooling devices and saved clocks were no longer re-applied | On start the daemon moves itself to the root cgroup. Tested on V2352A: started from inside SukiSU, then force-stopped SukiSU → daemon stays alive |
| **Boost switch removed (v2.9.18)** | The *Keep vivo boost service* switch (v2.9.16, v2.9.17) raised idle clocks; when closing apps on a V2352A, the first frame was no faster with it | Switch removed; `vivo-vperf-hal-1-0` is stopped together with the thermal services again, minimum clocks stay at your saved values |
| **Clear switch notes (v2.9.17)** | WebUI switch descriptions were short and technical | Every switch explains what it does and what turning it off does (4 languages). |
| **Instant Re-lock on Screen-On (v2.9.15)** | During 45s screen-off sleep, waking the screen mid-cycle left the memory bus low for up to 45s | Polls screen state every 2s via sysfs (0 forks) during screen-off; re-locks bus and re-applies clocks the moment the screen turns on |
| **Memory Bus Lock (v2.9.14)** | DDR / LLCC / L3 drop speed under light load, causing CPU/GPU stalls on sudden bursts | OriginManager toggle (`--bus-lock 1`) keeps the memory bus at max speed; auto-releases on screen-off and in Power Saving mode |
| **OriginManager / Mis-saved Min (v2.9.14)** | Opening 3C/Scene during vivo's touch-boost min bump could save the wrong floor and lock it | `--save-clocks` lets OriginManager save the exact chosen clocks; other tuner apps must remain steady for ~4s before saving |
| **Quick Modes (v2.9.13)** | Saving battery required toggling individual features one by one | **Quick Mode** in WebUI: 🎮 **Gaming** (all on) / 🔋 **Power Saving** (lets vivo PEM/FAS downclock on light use, **keeps thermal limits off**); CLI `service.sh --profile game\|save` |
| **PEM Unblock Fix (v2.9.13)** | Under TempRoot, the daemon runs in a private mount namespace so disabling *Block PEM* only unmounted its copy | Mounts/unmounts in init's namespace (`nsenter -t 1 -m`), verifies via `/proc/1/mounts`; restarts PEM using the actual process name `com.pemPieProcess` |
| **4-Language WebUI (v2.9.12)** | WebUI was Vietnamese-only | 🌐 button in header switches between **Tiếng Việt / English / 简体中文 / Русский** instantly without reload; auto-detects device language and saves preference |
| **Duplicate Daemon Fix (v2.9.11)** | TempRoot (`ksud late-load` via adb) made scripts ignore SIGTERM; `ksud soft-reboot` spawned a second daemon alongside the old one | Terminates old instances with **SIGKILL** + **ownership lock** (older daemon self-exits when superseded); matches exact daemon cmdline |
| **Author & Update Card (v2.9.10)** | No author info or source links inside WebUI | @huyzxr card with **live-synced GitHub avatar**, name & bio from GitHub API, source/releases/site/changelog links, and **new-version alerts** |
| **Interactive WebUI (v2.9.9)** | Disabling a feature required editing files or removing the module | Tap **Open** in your root manager to view live temps, clocks, thermal status, and **toggle 7 features** instantly; disabling immediately reverts changes |
| **Anti-FPS Drop When Hot (v2.9.8)** | `vendor.thermal-hal` oscillated ~39 times/sec around 95°C → Android spammed **CRITICAL** to games & GameCube, forcing FPS drops | Locks framework thermal status = 0 via `cmd thermalservice override-status 0` (disable by creating `no_thermal_lock`) |
| **Underclocking Snapped Back** | Clearing cooling or stopping daemons forced all CPU/GPU clocks back to saved max, overwriting lowered clocks | Clocks **only update while a tuner app is open** (3C, Scene, FKM, SmartPack, Kernel Adiutor; +12s grace window). All other overrides are reverted — even when **underclocking** |
| **GPU Max Cleared (`thermal_pwrlevel`)** | Writing `thermal_pwrlevel = 0` every cycle wiped kgsl's `max_clock_mhz`, pushing GPU back to 1100 MHz | Stopped touching `thermal_pwrlevel`; kernel GPU throttling is cleared cleanly via `devfreq`/`gpu` cooling devices |
| **Redundant Restore After Cooling Clear** | Clearing cooling was treated as thermal interference and overwrote all clocks | Kernel releases QoS caps automatically once `cur_state = 0`; no extra writes needed |
| **Min Clocks & Boot Auto-Apply** | Only `scaling_max_freq` was saved; `scaling_min_freq` reset to lowest on every boot | Saves & enforces both **per-cluster CPU min/max and GPU min/max**, auto-applied after boot / soft reboot (no need for "apply on boot" in 3C) |
| **Background CPU Usage** | ~11 `getprop` calls + multiple `cat` / `sleep` forks every 4s (~1.8 s CPU/min) | Reads sysfs with builtin `read`, sleeps via `read -t` on FIFO, checks services every 60s → **~0.5 s CPU/min** |
| **Status Inspection** | Required manually reading logs with root | **Action (▶)** button in KernelSU / SukiSU / APatch / Magisk prints clocks, services, temps & recent log |
| **Soft Reboot Detection (`get_zygote_pid`)** | `pidof zygote64 \| awk '{print $1}'` matched freshly forked app processes → false soft reboot & wiped min clocks | Matches only `zygote64`/`zygote` with **`PPid == 1`** + fast-path check on previous PID |
| **`freq_qos` Filtering (`init_valid_freqs`)** | Missed `scaling_boost_frequencies` (`2.80 / 3.01 GHz`), didn't filter `9999999` or `cluster_num = 3` → false PEM trigger | Loads `scaling_available_frequencies` + `scaling_boost_frequencies` + `cpuinfo_{min,max}_freq`, reads only plist `(` lines, ignores `9999999` |
| **Safe Clock Saving (`SAVED_CLOCKS`)** | Could mis-save throttled clocks right as `thermal-engine` respawned | Checks `COOLING_CLEARED` / `has_active_thermal_throttle` + requires **2 clean stable cycles** before saving |
| **WALT `sched_fmax_cap`** | Only unlocked at boot; easily re-capped by `vivosymphonyservice` / `gamewatch` | Lightweight check **every cycle** (0 forks, writes only if any cluster `< cpuinfo_max_freq`) |
| **Daemon Startup Speed** | Scanning all `/proc/[0-9]*` with `tr` took ~32s and emitted stderr noise | Uses `.daemon.lock` + `ps -ef` → starts in **< 1 second**, zero errors |

---

## How It Works

1. **Stops System Thermal & Perf Services:** `thermal-engine`, `thermal-engine-v2`, `poweropt-service`, `vivo-vperf-hal-1-0`, `vendor.perfservice`, `vendor.vivoperfservice`, `perf2-hal-1-0` (does not repeatedly kill `vendor.thermal-hal` to avoid respawn loops).
2. **Clears CPU/GPU `cooling_device` States:** Sets `cur_state = 0` for CPU/GPU (including `devfreq-kgsl` / `gpu`) and `throttling = 0` on `kgsl-3d0` (without writing `thermal_pwrlevel` so your GPU max is preserved), while **never touching** charging/battery/USB/BCL cooling.
3. **Cross-Kernel `msm_performance` Unlock:** Supports both `/sys/kernel/msm_performance/parameters` (GKI 6.1/6.6+) and `/sys/module/msm_performance/parameters` (older kernels).
4. **Dual Block on `com.vivo.pem` & `RSC FAS`:**
   - RAM bind-mounts empty XMLs over `com.ueppp.misc.cpu.UtilPlugin/*.xml`.
   - Disables and read-only locks (`0444`) `/sys/rsc/fas/enable`, `/sys/rsc/fas/fla_enable`, and `/sys/rsc/fas/fla_min_cap_guarantee`.
   - Monitors `/sys/rsc/fas/fla_freq_qos_req` against the full frequency table (including boost frequencies).
5. **Preserves Full WALT Ceiling:** Sets `/proc/sys/walt/sched_sbt_pause_cpus = 0` and unlocks `/proc/sys/walt/sched_fmax_cap` every cycle.
6. **Enforces Your Saved Clocks (`/data/adb/.vivo_thermal_killer_clocks`):** Stores per-cluster CPU min/max + GPU min/max. Accepts updates only when a tuner app is visible (`oom_score_adj <= 100`, +12s grace) or via `--save-clocks`; all other overrides (thermal, PEM, GameWatch, perf HAL, soft reboot) are reverted every cycle. If no saved profile exists, defaults to full hardware min/max.
7. **Locks Android Thermal Status:** Runs `cmd thermalservice override-status 0` (re-verified every 60s and after soft reboot) so games / GameCube never receive thermal warnings and drop FPS. Create `no_thermal_lock` in the module directory to disable.

---

## Installation

1. Download the latest release ZIP: **[vivo_iqoo_thermal_killer_v2.9.19-unlock.zip](https://github.com/huyzxr/vivo-iqoo-thermal-killer/releases/download/v2.9.19-unlock/vivo_iqoo_thermal_killer_v2.9.19-unlock.zip)**.
2. Open **KernelSU / KernelSU Next / APatch / Magisk** → **Modules** → **Install from storage** → select the downloaded ZIP.
3. Reboot your device.

### View Activity Log (Root)
```sh
cat /data/adb/modules/vivo_iqoo_thermal_killer/thermal_killer.log
```

### Build from Source
```sh
./build.sh
```
The output ZIP is written to `dist/vivo_iqoo_thermal_killer_v2.9.19-unlock.zip`.

---

## Thermal Safety Warning

> [!WARNING]
> This module **disables software CPU/GPU thermal throttling** for maximum performance.
> - **Do not continuously lock `min = max`** in 3C CPU Manager / Scene without an external cooler, as CPU temperatures can quickly exceed 80–85°C and heat up the battery / AMOLED display.
> - It is recommended to raise only **`scaling_max_freq`** and leave **`scaling_min_freq`** at stock defaults (`364 / 480 MHz`, GPU `min` at `255 MHz`) so the device scales down and stays cool under light loads.

---

## Author & Credits

- Original foundation: **酷安: 怎又心存妄想** · **OriginHooks**
- Bug fixes, optimizations (`v2.9.19-unlock`), packaging & releases: **[@huyzxr](https://github.com/huyzxr)**
- License: [MIT License](LICENSE)
