<div align="center">

# vivo / iQOO Thermal Killer & Clock Unlocker

[🇺🇸 English](README.md) · [🇻🇳 Tiếng Việt](README.vi.md) · **🇨🇳 简体中文** · [🇷🇺 Русский](README.ru.md)

**适用于 vivo / iQOO（OriginOS · FuntouchOS · 骁龙）的 100% 纯内存运行 CPU/GPU 去温控与频率解锁模块**

[![Release](https://img.shields.io/github/v/release/huyzxr/vivo-iqoo-thermal-killer?style=for-the-badge&color=007aff&label=版本)](https://github.com/huyzxr/vivo-iqoo-thermal-killer/releases/latest)
[![Downloads](https://img.shields.io/github/downloads/huyzxr/vivo-iqoo-thermal-killer/total?style=for-the-badge&color=34c759&label=下载量)](https://github.com/huyzxr/vivo-iqoo-thermal-killer/releases)
[![Pages](https://img.shields.io/badge/GitHub%20Pages-项目主页-5856d6?style=for-the-badge)](https://huyzxr.github.io/vivo-iqoo-thermal-killer/?lang=zh)
[![Runtime](https://img.shields.io/badge/100%25%20RAM-skip__mount-af52de?style=for-the-badge)](#工作原理)
[![License](https://img.shields.io/badge/License-MIT-636366?style=for-the-badge)](LICENSE)

**[🌐 项目主页 (GitHub Pages)](https://huyzxr.github.io/vivo-iqoo-thermal-killer/?lang=zh)** ·
**[⬇️ 下载模块 (.zip) v2.9.19-unlock](https://github.com/huyzxr/vivo-iqoo-thermal-killer/releases/download/v2.9.19-unlock/vivo_iqoo_thermal_killer_v2.9.19-unlock.zip)** ·
**[📜 更新日志](CHANGELOG.md)**

</div>

---

## 简介

**vivo/iQOO Thermal Killer (`v2.9.19-unlock`)** 是一款适用于 **KernelSU / KernelSU Next / APatch / Magisk** 的模块，用于移除 CPU/GPU 温控降频，并阻止 OriginOS / FuntouchOS 系统组件（`thermal-engine`、`PEM`、`GameWatch RSC FAS`、`msm_performance`、`WALT fmax_cap`）擅自限频或覆写频率，让 **OriginManager**、**3C CPU Manager**、**Scene**、**FKM** 能够自由、稳定地调整频率。

- **100% 纯内存运行（`skip_mount`）：** 不修改 `/system` 或 `/vendor` 分区，保持 **Play Integrity** 干净，兼容 **TempRoot**，卸载后重启即可 100% 恢复原厂状态。
- **完整保留充电与电池保护：** 自动跳过所有与 `*chg*`、`*charger*`、`*battery*`、`*usb*`、`*bcl*` 相关的 `cooling_device`。
- **低功耗待机：** 亮屏每 **4 秒**巡检一次（打开调频软件时为 2 秒），息屏最长休眠 **45 秒**（期间每 2 秒零 fork 检测屏幕状态），几乎不产生子进程。

---

## `v2.9.19-unlock` 核心亮点（含 v2.9.18 → v2.9.6）

| 项目 | 旧版问题 | 修复 / 改进 |
| :--- | :--- | :--- |
| **后台进程不再随应用被杀（v2.9.19）** | 从 WebUI / 操作按钮启动时，后台进程与 root 管理器应用处于同一进程组；vivo 清理该应用时（rms_ams / ActivityManager，游戏时常见）整组被 SIGKILL → 不再有人清除 cooling device、保持频率 | 启动时后台进程自动移到根 cgroup。已在 V2352A 上测试：从 SukiSU 内启动后强制停止 SukiSU → 后台进程仍然存活 |
| **移除加速服务开关（v2.9.18）** | *保留 vivo 加速服务* 开关（v2.9.16、v2.9.17）会提高空闲频率；在 V2352A 上测量关闭应用时，第一帧并没有更快 | 开关已移除；`vivo-vperf-hal-1-0` 重新与温控服务一起停止，最低频率保持您保存的值 |
| **开关说明更清楚（v2.9.17）** | WebUI 开关说明简短且术语多 | 每个开关都写明作用以及关闭后的效果（4 种语言）。 |
| **亮屏即刻重新锁频（v2.9.15）** | 息屏后模块一口气休眠 45 秒，中途亮屏时内存总线可能低频长达 45 秒 | 息屏期间每 2 秒读取 sysfs 检测屏幕（0 fork）；亮屏瞬间立刻重新锁总线并恢复频率 |
| **内存总线锁定（v2.9.14）** | 轻负载时 DDR / LLCC / L3 自动降速，负载突增时 CPU/GPU 等待数据 | OriginManager 开关（`--bus-lock 1`）将总线保持在最高档；息屏及省电模式自动释放 |
| **OriginManager / 误存最低频（v2.9.14）** | 打开 3C/Scene 时恰逢 vivo 触控临时拉高最低频 → 模块可能误存错误下限 | `--save-clocks` 让 OriginManager 精准保存所选频率；其他调频应用需稳定保持约 4 秒才保存 |
| **快速模式切换（v2.9.13）** | 想省电需要逐个关闭功能 | WebUI 新增**快速模式**：🎮 **游戏**（全开）/ 🔋 **省电**（允许 vivo PEM/FAS 轻载降频，**仍保持关闭温控限制**）；命令行 `service.sh --profile game\|save` |
| **取消屏蔽 PEM 不生效（v2.9.13）** | TempRoot 下后台位于独立挂载命名空间，关闭*屏蔽 PEM*仅卸载副本，系统仍被屏蔽 | 在 init 命名空间执行挂载/卸载（`nsenter -t 1 -m`），按 `/proc/1/mounts` 校验；按真实进程名 `com.pemPieProcess` 重启 PEM |
| **WebUI 多语言（v2.9.12）** | 界面仅有越南语 | 顶栏 🌐 按钮即时切换 **Tiếng Việt / English / 简体中文 / Русский**，无需重载；首次自动匹配系统语言并记住选择 |
| **后台进程重复运行（v2.9.11）** | TempRoot（adb 执行 `ksud late-load`）导致后台忽略 SIGTERM；随后 `ksud soft-reboot` 再次启动时杀不掉旧进程 → 双进程并存 | 使用 **SIGKILL** + **所有权锁**（旧进程检测到新进程即自动退出）；精确匹配后台命令行 |
| **WebUI 来源与作者（v2.9.10）** | 界面缺少作者信息和项目链接 | 新增 @huyzxr 卡片：**GitHub 头像实时同步**、拉取名称与简介、源码 / 发行版 / 主页 / 更新日志直达，并**自动提示新版本** |
| **可视化 WebUI（v2.9.9）** | 关闭单项功能需手动改文件或卸载模块 | 在 root 管理器中点击**打开**：查看实时温度、频率、温控状态并**即时开关 7 项功能**；关闭后自动撤销对应更改 |
| **发热游戏掉帧（v2.9.8）** | `vendor.thermal-hal` 在 95°C 附近每秒变档约 39 次 → Android 频繁向游戏与游戏魔盒发送 **CRITICAL** 导致主动降帧 | 通过 `cmd thermalservice override-status 0` 锁定框架温控状态为 0（创建 `no_thermal_lock` 文件可关闭） |
| **3C / Scene 降频后弹回** | 每次清零 cooling 或停止服务都会强制恢复旧快照（通常为最高频）→ 刚调低的频率几秒后被覆写 | 频率**仅在调频应用前台打开时更改**（3C、Scene、FKM、SmartPack、Kernel Adiutor；退出后宽限 12 秒）。其他覆写全部拉回你的设定——包括**降频** |
| **GPU 上限被清零（`thermal_pwrlevel`）** | 每周期写入 `thermal_pwrlevel = 0`，而 kgsl 正用它保存 `max_clock_mhz` → GPU 总被拉回 1100 MHz | 不再写入 `thermal_pwrlevel`；内核 GPU 降频改为通过 `devfreq`/`gpu` 冷却设备解除 |
| **清零 cooling 触发多余“恢复”** | 清零 cooling 被误判为温控介入 → 覆写全部频率 | `cur_state = 0` 后内核会自动释放 QoS 上限，模块不再多余写入 |
| **最低频保持与开机自启** | 仅保存 `scaling_max_freq`；每次开机 `scaling_min_freq` 都会重置为最低 | 同时保存并维持**各集群 CPU 最高/最低频及 GPU 最高/最低频**，开机/软重启自动应用（3C 无需开启开机自启） |
| **后台 CPU 占用** | 每 4 秒调用约 11 次 `getprop` 及多次 `cat`/`sleep`（约 1.8 秒 CPU/分钟） | 使用内置 `read` 读 sysfs、FIFO `read -t` 替代 `sleep`、每 60 秒检一次服务 → **约 0.5 秒 CPU/分钟** |
| **状态查看** | 需 root 手动读日志 | KernelSU / SukiSU / APatch / Magisk 中的 **Action (▶)** 按钮一键展示频率、服务、温度与日志 |
| **软重启误判（`get_zygote_pid`）** | `pidof zygote64 \| awk '{print $1}'` 误抓刚 `fork` 的应用进程 → 误报软重启并清除最低频 | 仅匹配 **`PPid == 1`** 的 `zygote64`/`zygote` + 旧 PID 快速校验 |
| **`freq_qos` 过滤（`init_valid_freqs`）** | 漏加载 `scaling_boost_frequencies`（`2.80 / 3.01 GHz`），未过滤 `9999999` 与 `cluster_num = 3` → 误判 PEM 覆写 | 完整加载可用频率 + 加速频率 + `cpuinfo_{min,max}_freq`，仅读取 plist `(` 行并忽略 `9999999` |
| **安全保存频率（`SAVED_CLOCKS`）** | `thermal-engine` 刚重启限频时可能误存被限制的频率 | 检查 `COOLING_CLEARED` / `has_active_thermal_throttle` + **连续 2 个干净周期稳定确认**后再保存 |
| **WALT `sched_fmax_cap`** | 仅开机解除，易被 `vivosymphonyservice` / `gamewatch` 重新压低 | **每周期**轻量检查（0 fork，仅在任意集群 `< cpuinfo_max_freq` 时写入） |
| **后台启动耗时** | 用 `tr` 扫描全部 `/proc/[0-9]*` 耗时约 32 秒且报 stderr 错误 | 改用 `.daemon.lock` + `ps -ef` → **< 1 秒**启动，0 报错 |

---

## 工作原理

1. **停止系统温控与性能服务：** `thermal-engine`、`thermal-engine-v2`、`poweropt-service`、`vivo-vperf-hal-1-0`、`vendor.perfservice`、`vendor.vivoperfservice`、`perf2-hal-1-0`（不循环查杀 `vendor.thermal-hal` 以避免反复拉起死循环）。
2. **清零 CPU/GPU `cooling_device` 状态：** 将 CPU/GPU（含 `devfreq-kgsl` / `gpu`）的 `cur_state` 置为 `0`，将 `kgsl-3d0` 的 `throttling` 置为 `0`（不写 `thermal_pwrlevel` 以保留用户 GPU 上限），**绝不触碰**充电/电池/USB/BCL 冷却设备。
3. **多内核 `msm_performance` 解锁：** 同时兼容 `/sys/kernel/msm_performance/parameters`（GKI 6.1/6.6+）与 `/sys/module/msm_performance/parameters`（旧版内核）。
4. **双重拦截 `com.vivo.pem` 与 `RSC FAS`：**
   - 使用内存空 XML bind-mount 覆盖 `com.ueppp.misc.cpu.UtilPlugin/*.xml`。
   - 关闭并只读锁定（`0444`）`/sys/rsc/fas/enable`、`/sys/rsc/fas/fla_enable`、`/sys/rsc/fas/fla_min_cap_guarantee`。
   - 按完整频率表（含加速频点）监控 `/sys/rsc/fas/fla_freq_qos_req`。
5. **保持完整 WALT 上限：** 设置 `/proc/sys/walt/sched_sbt_pause_cpus = 0`，并在每周期解除 `/proc/sys/walt/sched_fmax_cap` 限制。
6. **维持用户自定频率（`/data/adb/.vivo_thermal_killer_clocks`）：** 保存各集群 CPU 最高/最低频 + GPU 最高/最低频。仅在调频应用前台可见（`oom_score_adj <= 100`，退出后宽限 12 秒）或通过 `--save-clocks` 时更新；其他所有系统改写每周期自动拉回。若无保存记录，则默认开放硬件全范围。
7. **锁定 Android 温控状态：** 执行 `cmd thermalservice override-status 0`（每 60 秒及软重启后复查），防止游戏 / 游戏魔盒收到温控警告后主动降帧。在模块目录新建 `no_thermal_lock` 文件即可关闭。

---

## 安装方法

1. 下载最新发行版 ZIP：**[vivo_iqoo_thermal_killer_v2.9.19-unlock.zip](https://github.com/huyzxr/vivo-iqoo-thermal-killer/releases/download/v2.9.19-unlock/vivo_iqoo_thermal_killer_v2.9.19-unlock.zip)**。
2. 打开 **KernelSU / KernelSU Next / APatch / Magisk** → **模块** → **从本地安装** → 选择下载的 ZIP。
3. 重启手机。

### 查看运行日志（Root）
```sh
cat /data/adb/modules/vivo_iqoo_thermal_killer/thermal_killer.log
```

### 从源码重新打包
```sh
./build.sh
```
生成的 ZIP 位于 `dist/vivo_iqoo_thermal_killer_v2.9.19-unlock.zip`。

---

## 温控安全警告

> [!WARNING]
> 本模块**关闭软件层 CPU/GPU 温控限制**以维持极限性能。
> - 无外置散热器（散热背夹）时，**请勿在 3C CPU Manager / Scene 中长期锁死 `min = max`**，否则 CPU 温度极易突破 80–85°C，导致电池与 AMOLED 屏幕过热。
> - 建议仅调高 **`scaling_max_freq`**，并将 **`scaling_min_freq`** 保持在默认低频（`364 / 480 MHz`，GPU `min` 为 `255 MHz`），让设备在轻负载时自然降频降温。

---

## 作者与致谢

- 原始基础：**酷安: 怎又心存妄想** · **OriginHooks**
- 修复、优化（`v2.9.19-unlock`）、打包与发布：**[@huyzxr](https://github.com/huyzxr)**
- 开源协议：[MIT License](LICENSE)
