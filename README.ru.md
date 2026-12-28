<div align="center">

# vivo / iQOO Thermal Killer & Clock Unlocker

[🇺🇸 English](README.md) · [🇻🇳 Tiếng Việt](README.vi.md) · [🇨🇳 简体中文](README.zh.md) · **🇷🇺 Русский**

**Отключение термоконтроля CPU/GPU и разблокировка управления частотами (100% RAM Runtime) для vivo / iQOO (OriginOS · FuntouchOS · Snapdragon)**

[![Release](https://img.shields.io/github/v/release/huyzxr/vivo-iqoo-thermal-killer?style=for-the-badge&color=007aff&label=Версия)](https://github.com/huyzxr/vivo-iqoo-thermal-killer/releases/latest)
[![Downloads](https://img.shields.io/github/downloads/huyzxr/vivo-iqoo-thermal-killer/total?style=for-the-badge&color=34c759&label=Загрузки)](https://github.com/huyzxr/vivo-iqoo-thermal-killer/releases)
[![Pages](https://img.shields.io/badge/GitHub%20Pages-Страница%20проекта-5856d6?style=for-the-badge)](https://huyzxr.github.io/vivo-iqoo-thermal-killer/?lang=ru)
[![Runtime](https://img.shields.io/badge/100%25%20RAM-skip__mount-af52de?style=for-the-badge)](#принцип-работы)
[![License](https://img.shields.io/badge/License-MIT-636366?style=for-the-badge)](LICENSE)

**[🌐 Страница проекта (GitHub Pages)](https://huyzxr.github.io/vivo-iqoo-thermal-killer/?lang=ru)** ·
**[⬇️ Скачать модуль (.zip) v2.9.19-unlock](https://github.com/huyzxr/vivo-iqoo-thermal-killer/releases/download/v2.9.19-unlock/vivo_iqoo_thermal_killer_v2.9.19-unlock.zip)** ·
**[📜 Список изменений](CHANGELOG.md)**

</div>

---

## Описание

**vivo/iQOO Thermal Killer (`v2.9.19-unlock`)** — модуль для **KernelSU / KernelSU Next / APatch / Magisk**, который снимает тепловые ограничения CPU/GPU и не даёт системным механизмам OriginOS/FuntouchOS (`thermal-engine`, `PEM`, `GameWatch RSC FAS`, `msm_performance`, `WALT fmax_cap`) занижать или перезаписывать частоты, позволяя **OriginManager**, **3C CPU Manager**, **Scene** и **FKM** свободно и стабильно настраивать частоты.

- **100% RAM Runtime (`skip_mount`):** Не изменяет разделы `/system` и `/vendor`, не портит **Play Integrity**, безопасен для **TempRoot**; после удаления и перезагрузки система полностью возвращается в сток.
- **Защита зарядки и батареи сохранена:** Автоматически пропускает все `cooling_device`, связанные с `*chg*`, `*charger*`, `*battery*`, `*usb*` и `*bcl*`.
- **Экономичность в простое:** Проверка каждые **4 секунды** при включённом экране (2 секунды, пока открыт тюнер частот), сон до **45 секунд** при выключенном экране (с проверкой экрана каждые 2 с без fork) — минимум фоновой нагрузки.

---

## Основные новшества `v2.9.19-unlock` (включая v2.9.18 → v2.9.6)

| Пункт | Проблема ранее | Что исправлено / добавлено |
| :--- | :--- | :--- |
| **Фоновый процесс больше не убивается вместе с приложениями (v2.9.19)** | При запуске из WebUI / кнопки «Действие» фоновый процесс был в группе процессов root-менеджера; когда vivo выгружал это приложение (rms_ams / ActivityManager, часто во время игр), вся группа получала SIGKILL → cooling device и частоты больше не восстанавливались | При старте фоновый процесс переносит себя в корневую cgroup. Проверено на V2352A: запуск изнутри SukiSU, затем принудительная остановка SukiSU → процесс жив |
| **Переключатель службы ускорения удалён (v2.9.18)** | *Оставить службу ускорения vivo* (v2.9.16, v2.9.17) повышал частоты в простое; при закрытии приложений на V2352A первый кадр не стал быстрее | Переключатель удалён; `vivo-vperf-hal-1-0` снова останавливается вместе с термосервисами, минимальные частоты остаются сохранёнными вами |
| **Понятные описания переключателей (v2.9.17)** | Описания в WebUI были короткими и техническими | У каждого переключателя написано, что он делает и что будет при выключении (4 языка). |
| **Мгновенный возврат при включении экрана (v2.9.15)** | При выключенном экране служба спала 45 с целиком, и после пробуждения шина памяти могла оставаться на низкой частоте до 45 с | Во сне каждые 2 с проверяется состояние экрана через sysfs (0 fork); при включении экрана шина и частоты применяются мгновенно |
| **Блокировка шины памяти (v2.9.14)** | DDR / LLCC / L3 снижают скорость при лёгкой нагрузке, из-за чего CPU/GPU ждут данные при резких скачках | Переключатель в OriginManager (`--bus-lock 1`) держит шину на максимуме; автоматически отпускается при выключении экрана и в режиме «Экономия» |
| **OriginManager / ошибочное сохранение min (v2.9.14)** | При открытии 3C/Scene во время временного touch-boost от vivo мог сохраниться завышенный минимум | Команда `--save-clocks` для OriginManager сохраняет точные значения; для других тюнеров требуется ~4 с стабильности перед сохранением |
| **Быстрые режимы (v2.9.13)** | Для экономии заряда приходилось отключать функции по одной | Раздел **Быстрый режим** в WebUI: 🎮 **Игры** (всё включено) / 🔋 **Экономия** (vivo PEM/FAS снижают частоты в простое, **термолимиты остаются выключены**); CLI `service.sh --profile game\|save` |
| **Отключение блока PEM (v2.9.13)** | При TempRoot служба работала в своём mount namespace, поэтому отключение *Блокировать PEM* размонтировало только копию | Монтирование/размонтирование в namespace init (`nsenter -t 1 -m`), проверка по `/proc/1/mounts`; перезапуск PEM по настоящему имени процесса `com.pemPieProcess` |
| **WebUI на 4 языках (v2.9.12)** | Интерфейс был только на вьетнамском | Кнопка 🌐 в шапке мгновенно переключает **Tiếng Việt / English / 简体中文 / Русский** без перезагрузки; автоопределение языка системы и сохранение выбора |
| **Дублирование фоновой службы (v2.9.11)** | TempRoot (`ksud late-load` через adb) заставлял скрипт игнорировать SIGTERM; `ksud soft-reboot` запускал вторую копию рядом со старой | Завершение старой копии через **SIGKILL** + **блокировка владения** (старый процесс завершается сам при появлении нового); точный поиск по командной строке |
| **Автор и обновления в WebUI (v2.9.10)** | В интерфейсе не было данных об авторе и ссылок | Карточка @huyzxr с **живой синхронизацией аватара GitHub**, именем и био из GitHub API, ссылками на код/релизы/сайт/changelog и **проверкой обновлений** |
| **Интерактивный WebUI (v2.9.9)** | Чтобы отключить функцию, нужно было править файлы или удалять модуль | Кнопка **Открыть** в root-менеджере: температуры, частоты, термостатус и **включение/выключение 7 функций** без перезагрузки с мгновенным откатом |
| **Падение FPS при нагреве (v2.9.8)** | `vendor.thermal-hal` менял статус ~39 раз/с около 95°C → Android засыпал игры и GameCube сигналами **CRITICAL**, снижая FPS | Фиксация термостатуса фреймворка = 0 через `cmd thermalservice override-status 0` (отключается файлом `no_thermal_lock`) |
| **Откат сниженных частот в 3C / Scene** | После очистки cooling или остановки демонов модуль возвращал старый снимок (обычно максимум), сбрасывая сниженные частоты | Частоты **сохраняются только пока открыт тюнер** (3C, Scene, FKM, SmartPack, Kernel Adiutor; +12 с после выхода). Любые внешние правки откатываются — даже при **понижении** частот |
| **Сброс макс. частоты GPU (`thermal_pwrlevel`)** | Запись `thermal_pwrlevel = 0` каждый цикл стирала `max_clock_mhz` в kgsl → GPU всегда уходил на 1100 МГц | Больше не трогает `thermal_pwrlevel`; троттлинг GPU в ядре снимается через cooling device `devfreq`/`gpu` |
| **Лишнее «восстановление» после очистки cooling** | Очистка cooling воспринималась как вмешательство термоконтроля и перезаписывала частоты | После `cur_state = 0` ядро само снимает потолок QoS, лишняя запись убрана |
| **Сохранение минимумов и автоприменение** | Сохранялся только `scaling_max_freq`; `scaling_min_freq` сбрасывался при каждой загрузке | Сохраняет и держит **min/max CPU по кластерам и min/max GPU**, применяя их после загрузки и soft reboot (автозапуск в 3C не нужен) |
| **Фоновая нагрузка на CPU** | ~11 вызовов `getprop` + частые `cat`/`sleep` каждые 4 с (~1,8 с CPU/мин) | Чтение sysfs через встроенный `read`, сон через `read -t` по FIFO, проверка служб раз в 60 с → **~0,5 с CPU/мин** |
| **Просмотр статуса** | Приходилось читать лог вручную с root | Кнопка **Action (▶)** в KernelSU / SukiSU / APatch / Magisk показывает частоты, службы, температуры и лог |
| **Ложный soft reboot (`get_zygote_pid`)** | `pidof zygote64 \| awk '{print $1}'` ловил свежие процессы приложений → ложный soft reboot и сброс минимальных частот | Проверка только процессов `zygote64`/`zygote` с **`PPid == 1`** + быстрая проверка прежнего PID |
| **Фильтрация `freq_qos` (`init_valid_freqs`)** | Не загружались `scaling_boost_frequencies` (`2.80 / 3.01 ГГц`), не отсекались `9999999` и `cluster_num = 3` → ложное срабатывание PEM | Загружаются все доступные частоты + boost + `cpuinfo_{min,max}_freq`, читаются только строки plist `(` без `9999999` |
| **Безопасное сохранение (`SAVED_CLOCKS`)** | Могла сохраниться заниженная частота в момент перезапуска `thermal-engine` | Проверка `COOLING_CLEARED` / `has_active_thermal_throttle` + **подтверждение 2 чистых циклов стабильности** |
| **WALT `sched_fmax_cap`** | Снимался только при старте, легко возвращался `vivosymphonyservice` / `gamewatch` | Лёгкая проверка **каждый цикл** (0 fork, запись только если кластер `< cpuinfo_max_freq`) |
| **Время запуска службы** | Сканирование всех `/proc/[0-9]*` через `tr` занимало ~32 с и сыпало ошибками stderr | Используются `.daemon.lock` + `ps -ef` → старт **< 1 секунды**, 0 ошибок |

---

## Принцип работы

1. **Остановка системных термо- и perf-служб:** `thermal-engine`, `thermal-engine-v2`, `poweropt-service`, `vivo-vperf-hal-1-0`, `vendor.perfservice`, `vendor.vivoperfservice`, `perf2-hal-1-0` (`vendor.thermal-hal` не убивается в цикле во избежание бесконечного перезапуска).
2. **Сброс `cooling_device` для CPU/GPU:** Устанавливает `cur_state = 0` для CPU/GPU (включая `devfreq-kgsl` / `gpu`) и `throttling = 0` на `kgsl-3d0` (не трогая `thermal_pwrlevel`, чтобы сохранить лимит GPU пользователя), **не затрагивая** защиту зарядки, батареи, USB и BCL.
3. **Разблокировка `msm_performance` на разных ядрах:** Поддерживает одновременно `/sys/kernel/msm_performance/parameters` (GKI 6.1/6.6+) и `/sys/module/msm_performance/parameters` (старые ядра).
4. **Двойная блокировка `com.vivo.pem` и `RSC FAS`:**
   - RAM bind-mount пустых XML поверх `com.ueppp.misc.cpu.UtilPlugin/*.xml`.
   - Отключение и блокировка только для чтения (`0444`) на `/sys/rsc/fas/enable`, `/sys/rsc/fas/fla_enable`, `/sys/rsc/fas/fla_min_cap_guarantee`.
   - Контроль `/sys/rsc/fas/fla_freq_qos_req` по полной таблице частот (включая boost).
5. **Снятие потолка WALT:** Задаёт `/proc/sys/walt/sched_sbt_pause_cpus = 0` и открывает `/proc/sys/walt/sched_fmax_cap` каждый цикл.
6. **Удержание пользовательских частот (`/data/adb/.vivo_thermal_killer_clocks`):** Хранит min/max CPU по кластерам и min/max GPU. Принимает изменения только при открытом тюнере (`oom_score_adj <= 100`, +12 с после выхода) или по `--save-clocks`; любые другие вмешательства откатываются каждый цикл. Без сохранённого профиля открыт весь аппаратный диапазон.
7. **Блокировка термостатуса Android:** `cmd thermalservice override-status 0` (проверка каждые 60 с и после soft reboot), чтобы игры и GameCube не снижали FPS по тепловому сигналу. Для отключения создайте файл `no_thermal_lock` в папке модуля.

---

## Установка

1. Скачайте последний ZIP-релиз: **[vivo_iqoo_thermal_killer_v2.9.19-unlock.zip](https://github.com/huyzxr/vivo-iqoo-thermal-killer/releases/download/v2.9.19-unlock/vivo_iqoo_thermal_killer_v2.9.19-unlock.zip)**.
2. Откройте **KernelSU / KernelSU Next / APatch / Magisk** → **Модули** → **Установить из хранилища** → выберите скачанный ZIP.
3. Перезагрузите устройство.

### Просмотр журнала работы (Root)
```sh
cat /data/adb/modules/vivo_iqoo_thermal_killer/thermal_killer.log
```

### Сборка из исходников
```sh
./build.sh
```
Готовый ZIP появится в `dist/vivo_iqoo_thermal_killer_v2.9.19-unlock.zip`.

---

## Предупреждение о безопасности и нагреве

> [!WARNING]
> Модуль **отключает программный троттлинг CPU/GPU** ради максимальной производительности.
> - **Не фиксируйте `min = max` на длительное время** в 3C CPU Manager / Scene без внешнего кулера: CPU легко превысит 80–85°C и перегреет батарею и AMOLED-экран.
> - Рекомендуется поднимать только **`scaling_max_freq`**, оставляя **`scaling_min_freq`** на стоковых значениях (`364 / 480 МГц`, GPU `min` — `255 МГц`), чтобы устройство снижало частоты и оставалось холодным при лёгкой нагрузке.

---

## Автор и благодарности

- Исходная основа: **酷安: 怎又心存妄想** · **OriginHooks**
- Исправления, оптимизация (`v2.9.19-unlock`), сборка и релизы: **[@huyzxr](https://github.com/huyzxr)**
- Лицензия: [MIT License](LICENSE)
