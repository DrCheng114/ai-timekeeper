# SPEC — 问记（ai_timekeeper）

> 本文件是本项目唯一的规格文档，不参与代码统计，不计入「固定 10 个 .dart 文件」。
> 每完成一个批次同步更新一次。最后一次更新：2026-11-29（v1.3：图标嵌入 + 卸载残留清理 + 自启值名收尾）。

## 一、项目定位

Flutter Windows 桌面工具，统计在**本地 AI 桌面软件**里产生的「输入」与「等待」时长。只按进程名识别，不读聊天内容，数据全部留在本机。

| 项 | 值 |
| --- | --- |
| 工程路径 | `C:\Users\hp\dev\ai_timekeeper`（程序名「问记」，exe 仍是 ai_timekeeper.exe） |
| 工具链 | Flutter 3.50.1 / Dart 3.14.0（`environment.sdk: ^3.14.0`） |
| UI 依赖 | `material_ui`（Flutter 官方独立包，与 `package:flutter/material.dart` 同源），**保持现有 import 不改** |
| 第三方依赖 | `ffi`、`path_provider`、`window_manager 0.7.1`、`tray_manager 0.9.0`，**不再新增** |
| 原生侧 | **不修改 `windows/` 下任何文件**（唯一例外：覆盖构建资源 `windows\runner\resources\app_icon.ico`） |
| 程序图标 | 源图 `tools\icon_src.png` → 去背生成 `tools\app.ico`（256/128/64/48/32/16 六档）→ 同时作为 exe 图标与安装包图标；详见 12.9 |
| 平台 | Windows 10/11 x64，通知区常驻 |

## 二、文件清单（固定 10 个 .dart，不增不减）

工程清单文件 `pubspec.yaml` 另行存在（声明依赖与 `assets/tray_icon.ico`），不计入这 10 个代码文件。

| # | 路径 | 职责 |
| --- | --- | --- |
| 1 | `lib/main.dart` | 启动编排：单实例锁 → 支持目录 → RecordStore/Recorder → 托盘 → 窗口 → `runApp`；退出时 `await recorder.close()` |
| 2 | `lib/models.dart` | 常量、内置名单、`classifyTick`/`statusFor` 纯函数、数据结构与 JSON 编解码 |
| 3 | `lib/services/win32_ffi.dart` | 全部 Win32 调用（窗口、进程名、窗口标题、键盘按下、光标、进程存活、空闲、消息框、注册表、托盘速览弹窗 `SummaryPopup`） |
| 4 | `lib/services/ai_detector.dart` | 进程名 → appKey 命中判定，读 AppConfig 的允许/排除名单 |
| 5 | `lib/services/record_store.dart` | 日记录与 config.json 的读写、区间聚合（loadRange）、90 天清理，全工程唯一碰文件的地方 |
| 6 | `lib/services/recorder.dart` | 16ms 输入轮询 + 1000ms 采样（含小时桶累加）+ 15s 落盘 + 区间聚合 + CSV 导出 + 快照通知 |
| 7 | `lib/services/window_service.dart` | 主窗口尺寸/居中/显隐、关闭到托盘 |
| 8 | `lib/services/tray_service.dart` | 托盘图标、右键菜单（显示/暂停/退出）、失败降级 |
| 9 | `lib/services/single_instance.dart` | 进程级文件锁，保证单实例 |
| 10 | `lib/ui/home_page.dart` | 界面：形象区（240px，按状态淡入）、今日/本周/本月切换、概览、当前状态、时段分布图、分项列表、隐私与设置（操作对象 + 三按钮 + 主题三选一 + 两个阈值滑块 + CSV 导出）；`AppPalette` 浅/深两套语义色也在这里 |

`windows\runner\resources\app_icon.ico` 是唯一被覆盖的 `windows/` 文件：内容与 `tools\app.ico` 逐字节一致（SHA-256 `425B2644…C7DE7E`，43,152 字节），只作为 exe 构建资源，不属于代码改动。

## 三、阈值常量

全部定义在 `lib/models.dart`，行号以本次更新时为准。

| 常量 | 值 | 行号 | 含义 |
| --- | --- | --- | --- |
| `kSampleIntervalMs` | 1000 | models.dart:32 | 采样周期，一个 tick 结算 1000ms |
| `kTypingThresholdMs` | 2000 | models.dart:35 | 键盘距现在 ≤ 2 秒算「输入」 |
| `kAwayThresholdMs` | 120000 | models.dart:38 | 键盘距现在 > 2 分钟算「已离开」 |
| `kKeyPollIntervalMs` | 16 | models.dart:41 | 键盘按下状态轮询周期 |
| `kPointerWindowMs` | 1000 | models.dart:44 | 指针位移统计窗口 |
| `kPointerMinFramePx` | 3 | models.dart:47 | 单帧位移 < 3px 丢弃（滤抖） |
| `kPointerActivityPx` | 30 | models.dart:50 | 1 秒窗口累计 ≥ 30px 才算一次指针活动 |
| `kSaveIntervalMs` | 15000 | models.dart:57 | 有脏数据时最多 15 秒落盘一次 |
| `kSaveFailureNotice` | 3 | models.dart:60 | 连续写盘失败 3 次，界面提示「保存失败」 |
| `kRetentionDays` | 90 | models.dart:63 | 只保留今天与之前 89 天 |

说明：原计划的「指针累计 20px、单帧不过滤」已于 2026-11-29 落地为 **30px + 单帧 3px 过滤**，上表为当前实际值。

可调配置（写在 `config.json`，不是常量）：`typingThresholdMs` 500~5000（默认 2000）、`awayThresholdMs` 30000~600000（默认 120000）、`themeMode` 取 `system`/`light`/`dark`（默认 `system`）。三者缺字段时启动补默认值并回写一次。

## 四、判定规则

### 4.1 classifyTick（models.dart，累加归类）

按优先级从高到低，先命中先返回：

1. `paused` 为真 → `none`
2. `selfForeground` 为真（前台是本程序）→ `none`
3. `inWhitelist` 为假 → `none`
4. `nowMs - lastKeyDownMs <= typingThresholdMs`（默认 2000）→ `input`
5. `nowMs - lastKeyDownMs > awayThresholdMs`（默认 120000）或 `nowMs - max(lastKeyDownMs, lastPointerActivityMs) > awayThresholdMs` → `none`
6. 否则 → `wait`

两个阈值来自 `AppConfig.typingThresholdMs` / `AppConfig.awayThresholdMs`，通过参数传入 `classifyTick`，函数本身不读配置、不读全局常量。

第 5 条的两个条件中，第二个被第一个完全覆盖（`max` 不小于 `lastKeyDownMs`），保留只为把规则写全；实际语义是**键盘说了算**：2 分钟没有按键即判离开，指针活动不能把状态拉回等待。

### 4.2 statusFor（models.dart，界面状态）

| 状态 | 界面文案 | 触发条件 |
| --- | --- | --- |
| `paused` | 已暂停 | `paused` 为真 |
| `away` | 已离开 | 键盘距现在 > `awayThresholdMs`（默认 120000ms） |
| `typing` | 输入中 | 键盘距现在 ≤ `typingThresholdMs`（默认 2000ms） |
| `waiting` | 等待中 | 键盘 ≤ `awayThresholdMs`，且未命中上面两条 |
| `outOfScope` | 不计时 | `selfForeground` 为真，或不在白名单 |

判定优先级（以代码为准）：`paused` > `outOfScope` > `typing` > `away` > `waiting`；上表按状态枚举顺序展示，不是优先级顺序。

`outOfScope` 而 `selfForeground` 为真时，界面把文案换成「查看统计」（本程序在前台）。

### 4.3 三条硬约定

1. **category 与 status 互不推导**：`classifyTick` 决定 1000ms 进哪个桶，`statusFor` 决定界面文字，两个独立函数、各自实现，同吃一组时间戳。
2. **排除优先于允许**：`AppConfig.isTracked` 先看 `excludelist`，命中即不计；再看内置名单与 `allowlist`。

签名（v1.1）：`classifyTick({required nowMs, lastKeyDownMs, lastPointerActivityMs, paused, selfForeground, inWhitelist, required int typingThresholdMs, required int awayThresholdMs})`，`statusFor` 同参数；阈值可调范围 500~5000ms 与 30~600 秒，配置里越界会被夹到区间。
3. **同一个 1000ms 只进一个桶**：`TickCategory` 单值，`_accumulate` 只加 `inputMilli` 或 `waitMillis` 之一。
4. **主题与形象不影响判定**：`themeMode`、`avatars` 只改显示，不参与 `classifyTick` / `statusFor`。

## 五、数据落盘

根目录：`%APPDATA%\com.example\ai_timekeeper\`（`getApplicationSupportDirectory()` 的返回值，实测 `C:\Users\hp\AppData\Roaming\com.example\ai_timekeeper`）。

```
com.example\ai_timekeeper\
├─ app.lock                    单实例锁（JSON）
├─ config.json                 名单 + 阈值 + 主题
├─ avatars\                    可选形象图（typing/waiting/away/paused/idle.png，不内置）
├─ logs\app-YYYY-MM-DD.log     运行日志，保留 90 天，单文件 5MB 上限
└─ records\
   └─ YYYY-MM-DD.json          每日记录（保留 90 天）
```

真实样例（`records/2026-11-29.json`，原文为单行压缩，此处格式化展示）：

```json
{
  "version": 2,
  "date": "2026-11-29",
  "inputMillis": 34000,
  "waitMillis": 184000,
  "hourlyInput": [0, 0, 0, …共 24 个数, ],
  "hourlyWait": [0, 0, 0, …共 24 个数, ],
  "apps": {
    "doubao": {
      "process": "doubao",
      "name": "豆包",
      "inputMillis": 34000,
      "waitMillis": 184000
    }
  }
}
```

`hourlyInput` / `hourlyWait` 是长度固定 24 的整数数组（毫秒），索引即小时，供「时段分布」使用；`toJson` 一律写 `version: 2`，`fromJson` 遇到 `version: 1` 的文件按缺失处理（数组全 0），不抛异常也不丢原有总量。

config.json 样例：

```json
{"version":2,"allowlist":[],"excludelist":[],"typingThresholdMs":2000,"awayThresholdMs":120000,"themeMode":"system"}
```

落盘约定：

- **顶层 inputMillis / waitMillis 由分项求和得出**：`DailyRecord.toJson()` 遍历 `apps` 累加后再写，内存字段不参与序列化，避免两个来源漂移。
- **原子写**：先写同目录 `*.tmp`，`flush: true` 后 `rename`，失败清理临时文件并抛出，不会留下半个 JSON。
- **跨零点**：`_buildSnapshot` 发现日期变化时，先把旧记录落盘（若脏），再换当天空记录。
- **AppUsage.process 存小写 exe 基名**（如 `doubao`），来自 `Win32Ffi.processKey`。
- **进程名只在空时补写**：`AppUsage.mergeTick` 中 `this.processName.isEmpty ? processName : this.processName`。
- **卸载策略不变**：数据目录在 `%APPDATA%` 下、与安装目录分离，静默卸载保留，交互式卸载询问且默认「否」；卸载器额外清理的残留清单见 12.7。

## 六、内置名单

唯一来源：`lib/models.dart` 的 `kBuiltInAiApps`（`Map<String, BuiltInApp>`），别名反查表 `_exeBaseIndex` 由它派生，别处不得再建第二份。

| appKey | 显示名 | exe 别名 |
| --- | --- | --- |
| `doubao` | 豆包 | doubao |
| `kimi` | Kimi | kimi |
| `qwenwork` | 通义千问 | qwenwork, qianwen |
| `ernie` | 文心一言 | ernie, wenxin |
| `yuanbao` | 腾讯元宝 | yuanbao |
| `chatglm` | 智谱清言 | chatglm |
| `metaso` | 秘塔 | metaso |
| `yuewen` | 跃问 | yuewen |
| `hailuo` | 海螺 | hailuo |
| `cherry studio` | Cherry Studio | cherry studio |
| `chatbox` | Chatbox | chatbox |
| `lm studio` | LM Studio | lm studio, lmstudio |
| `ollama` | Ollama | ollama, ollama app |
| `dsh` | DeepSeek Harness | deepseek harness |

共 14 项。名单不含 ChatGPT、Claude、Cursor、Windsurf、Trae。

## 七、原生读取清单（Win32Ffi）

| 签名 | 用途 |
| --- | --- |
| `static void showInfoMessage(String message, {String caption = kAppName})` | 第二实例启动时的原生提示框 |
| `static int foregroundWindow()` | 前台窗口句柄，0 表示没有 |
| `static int windowProcessId(int hwnd)` | 句柄 → PID，0 表示未知 |
| `static String? windowTitle(int hwnd)` | 窗口标题，只在本程序获得焦点的那一刻读一次 |
| `static String? processKey(int pid)` | 进程 exe 基名（小写、去掉 .exe） |
| `static bool isAlive(int pid)` | 进程是否存活；pid ≤ 0 直接 false，不对 0 调 CloseHandle |
| `static bool isAnyKeyDown()` | 是否有被追踪的键按下（`GetAsyncKeyState & 0x8000`，不含鼠标 VK） |
| `static (int vk, int ret)? anyKeyDownHit()` | 同上但带命中的 VK 与原始返回值，仅供定位日志 |
| `static (int dx, int dy)? cursorPosition()` | 光标屏幕坐标 |
| `static int? idleMillis()` | 系统空闲毫秒。**已被 `isAnyKeyDown` + `cursorPosition` 取代，Recorder 不再调用，保留用于排查** |

OpenProcess 只用 `PROCESS_QUERY_LIMITED_INFORMATION`；所有 `calloc` 指针与进程句柄都在 `finally` 释放；任一读取失败返回 0/null/空串，不向采样循环抛异常。

## 八、已修复缺陷记录

按时间顺序：

1. **AppUsage JSON 键错位**：`toJson` 写 `name`、`fromJson` 读 `displayName`，往返后显示名全变「未知应用」；改为读 `name`。
2. **顶层数值双来源**：`toJson` 直接写内存里的 `inputMillis/waitMillis`，与分项求和可能漂移；改为保存时一律由分项求和。
3. **initialize 未落默认配置**：首次运行只读不写，`config.json` 永不存在；改为 `loadConfig` 返回默认值时立即 `saveConfig`。
4. **dispose 异步竞态**：`dispose()` 里 `unawaited(_flush())` 后立刻销毁，可能对已销毁的 notifier 发通知；改为 `Future<void> close()`（停表 → 等落盘（30 秒上限）→ 释放），`exitApp` 里 `await`。
5. **写盘失败无告警**：连续失败被静默吞掉；改为计数，连续 3 次在快照 note 写「保存失败」，成功一次清零。
6. **exclude 顺带摘除 allowlist**：导致「排除 → 取消排除」回不到原状；改为两个名单互不影响。
7. **_exeBaseIndex 未归一化**：别名表直接用手写字面量，大小写/空格不一致就查不到；改为建表时过 `normalizeAppKey`。
8. **操作对象范围过窄**：原先只认白名单进程；改为任一非本程序的前台进程都能成为操作对象（不看白名单），标题只在本程序获得焦点时读一次。

## 九、未完成事项

1. **微动防锁屏的全自动验证** — 未做。需要在不打扰用户的前提下模拟长时间无输入，并确认系统不休眠/不锁屏时本工具仍能判「已离开」。
2. **系统关机写盘** — 未做。Dart 侧拿不到 `WM_ENDSESSION`，Windows 关机只给约 5 秒，当前只能依赖 15 秒周期落盘，最坏丢最后不到 15 秒的数据。
3. **托盘「今日速览」** — 未做。菜单只有打开主窗口、暂停/继续、开机自启、打开数据目录、退出。
4. **任务管理器强杀** — 无法处理。`TerminateProcess` 不给任何回调，最多丢最后一次成功落盘之后的数据（≤15 秒）。
5. **管理员权限下的安装/卸载实测** — 本轮未做。自动化会话是 Medium 完整性，UAC 同意框无人值守无法通过；已用 per-user 镜像包验证同一套脚本逻辑，管理员路径与公共快捷方式两处仍缺运行证据，见 12.7。

## 十、验收方式

- 验证脚本一律放 `%TEMP%`，用 `D:/flutter/flutter/bin/cache/dart-sdk/bin/dart.exe --packages=.dart_tool/package_config.json <脚本>` 运行，跑完删除；**不新增项目文件**。
- 可自动验证（脚本断言，失败 `exit(非 0)`）：落盘往返与毫秒精度、跨零点翻页、90 天清理边界、配置往返与损坏容忍、`isAlive`、`classifyTick`/`statusFor` 各分支、指针过滤前后 `ptrAgeMs` 走势。
- 必须人工看界面：状态文案是否与规则一致（输入中/等待中/已离开/已暂停/查看统计）、三个按钮的可用性与 SnackBar 文案、操作对象行格式、分项列表排序与占比条、托盘菜单与关闭到托盘。
- 每次改完必须 `flutter analyze` 结果为 `No issues found!`。
## 十一、日志与清理

日志实现：`lib/models.dart` 的 `Logger`（不新建文件）。

| 项 | 规则 |
| --- | --- |
| 目录 | `%APPDATA%\com.example\ai_timekeeper\logs\`，与 `records\` 平级 |
| 文件名 | `app-YYYY-MM-DD.log`（本地日期），追加写入，不覆盖 |
| 级别 | 文件只写 WARN/ERROR；调试模式把全部级别打到 stdout，release 不写 stdout |
| 行格式 | `YYYY-MM-DD HH:mm:ss.SSS 级别 模块 内容`，便于 grep |
| 异常 | 必须带 `runtimeType`、message、`stackTrace`，不允许只写 message |
| 上限 | 单文件超过 5MB（`kLogMaxBytes`）停止写入并追加「本日日志超限，后续不再记录」 |
| 清理 | `pruneOlderThan(90)` 同时清 `records\*.json` 与 `logs\*.log`，共用 90 天窗口，分别计数返回 |

典型日志行：

```
2026-11-29 15:02:11.421 WARN autostart 清理失效自启项 target=C:\old\ai_timekeeper.exe removed=true
2026-11-29 15:02:12.007 ERROR recorder 写盘失败 第1次，保留脏标记 | FileSystemException: ...
```
## 十二、分发与部署

### 12.1 交付形态

最终交付是一个安装包：`dist\问记_v1.3_安装包.exe`（10,694,829 字节）。v1.2 的包（`dist\问记_v1.2_安装包.exe`，10,616,499 字节）保留作回滚；v1.3 改了程序图标、安装包图标、自启值名（`AI Timekeeper` → `问记`）与卸载残留清理，安装包内部结构不变。
便携 zip（`tools\package.ps1` 生成）保留为可选的备用分发方式，`dist\` 下目前不提供 zip。

### 12.2 release 产物构成

`flutter build windows --release` 产出在 `build\windows\x64\runner\Release\`，安装包会把该目录整体打进去（排除 `.pdb`）：

| 文件 | 大小（字节） | 说明 |
| --- | --- | --- |
| `ai_timekeeper.exe` | 99840 | 主程序（v1.3 起内嵌新图标） |
| `flutter_windows.dll` | 21332480 | Flutter Windows 引擎 |
| `cnativeapi.dll` | 1609728 | 托盘/窗口插件原生库 |
| `data\app.so` | 4752344 | AOT 编译产物 |
| `data\icudtl.dat` | 864880 | ICU 数据 |
| `data\flutter_assets\` | — | 资源目录，含 `assets/tray_icon.ico`、字体、manifest、`NOTICES.Z`、shader |

Release 目录整体 28,861,545 字节；安装后 `{app}` 共 17 个文件（加 `unins000.exe` / `unins000.dat`），约 31.72 MB。

单拷 `ai_timekeeper.exe` 无法运行，必须与 `flutter_windows.dll`、`cnativeapi.dll`、`data\` 同级。

### 12.3 安装包生成方式

- 编译器：Inno Setup 6.7.4，`ISCC.exe` 实际路径 `C:\Users\hp\AppData\Local\InnoSetup6\ISCC.exe`（静默安装到用户目录，未写 Program Files）。
- 脚本：`tools\setup.iss`；`SetupIconFile=tools\app.ico`（由 `tools\icon_src.png` 去背生成，见 12.9），卸载项图标为 `{app}\ai_timekeeper.exe`。
- 编译命令：`ISCC.exe /Q tools\setup.iss`，退出码 0，输出 `dist\问记_v1.3_安装包.exe`（10,694,829 字节）。
- 脚本里额外加了一行 `SourceDir=..`：Inno 默认把相对路径算在脚本所在目录，不加这一行 `tools\app.ico`、`tools\ChineseSimplified.isl`、`OutputDir=dist` 都会指到 `tools\` 下面而报「系统找不到指定的路径」。
- `[Files]` 的 Source 指向实测路径 `C:\Users\hp\dev\ai_timekeeper\build\windows\x64\runner\Release\*`。
- 安装到 `{autopf}\AITimekeeper`，`PrivilegesRequired=admin`，AppName / AppVerName / DefaultGroupName / UninstallDisplayName / 两处 [Icons] / [Run] 描述均为「问记」，版本 1.3。

### 12.4 语言文件来源

- 文件：`tools\ChineseSimplified.isl`，21,516 字节。
- 首行：`; *** Inno Setup version 6.5.0+ Chinese Simplified messages ***`
- 任务里给的 `raw.githubusercontent.com/.../Languages/Unofficial/ChineseSimplified.isl` 在本机不可达（GitHub 直连超时），且该文件已从 Unofficial 移到 `Files/Languages/`；实际取自 `jrsoftware/issrc` 仓库的 `Files/Languages/ChineseSimplified.isl`（通过镜像取得仓库压缩包后提取）。

### 12.5 自启注册表位置

```
HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Run
  值名：问记
  值  ："<安装目录>\ai_timekeeper.exe"（路径含空格时带双引号）
```

只写 HKCU，不需要管理员权限；托盘「开机自启」操作的就是这个值。Dart 侧常量 `kAutostartValueName = '问记'`，旧名 `kLegacyAutostartValueName = 'AI Timekeeper'` 只用于启动早期的一次性迁移（`Autostart.migrateLegacy()`，先写新值、再删旧值，失败只记 WARN）。

### 12.6 数据目录

```
%APPDATA%\com.example\ai_timekeeper\
├─ app.lock                    单实例锁（JSON）
├─ config.json                 允许/排除名单
├─ records\YYYY-MM-DD.json     每日记录，保留 90 天
└─ logs\app-YYYY-MM-DD.log     运行日志，保留 90 天，单文件 5MB 上限
```

### 12.7 卸载与数据目录行为

- 卸载入口：设置 → 应用 → 「问记」，或 `{app}\unins000.exe`。卸载键里的 `UninstallString` 为 `"C:\Program Files\AITimekeeper\unins000.exe"`，`QuietUninstallString` 为同路径加 `/SILENT`（Inno 自动生成）。
- v1.3 起 `usPostUninstall` 的第一件事是 `CleanupResidue()`（在数据目录询问之前），三项全部 try 包裹、失败只 `Log`，不影响卸载结果：
  1. 删 HKCU Run 的两个值名：`问记` 与 `AI Timekeeper`（`RegDeleteValue`，旧名兜底）。
  2. 删四处快捷方式中的新旧两个名字：`{commondesktop}`、`{autodesktop}`、`{commonprograms}`、`{autoprograms}` × `问记.lnk`、`AI 时间记录.lnk`，共 8 个路径，不存在则记日志跳过。
  3. 删 `%ProgramData%\问记`、`%ProgramData%\AI 时间记录` 两个目录，`RemoveDir` 失败（非空）则保留并记日志。
- `[InstallDelete]` 在安装时先清掉旧名快捷方式（四处 `AI 时间记录.lnk`），避免升级后新旧快捷方式并存。
- 判定顺序（`tools\setup.iss` 的 `CurUninstallStepChanged`，仅 `usPostUninstall` 触发）：
  1. `DirExists('{userappdata}\com.example\ai_timekeeper')` 为假 → 直接 `Exit`，不做任何提示。
  2. `UninstallSilent()` 为真（`/SILENT` 与 `/VERYSILENT` 都返回真）→ 写 `Log('静默卸载：保留数据目录 ...')` 后退出，**不弹框、不删数据**。
  3. 否则弹框「是否同时删除本机的计时记录与配置？」+数据目录完整路径，`MB_YESNO or MB_DEFBUTTON2`：**默认按钮为「否」**，直接回车/直接关框都保留数据；只有主动选「是」才 `DelTree(DataDir, True, True, True)`。选「否」写 `Log('保留数据目录 ...')`。
- 由此得到的行为矩阵：

  | 路径 | 是否询问 | 数据目录 |
  | --- | --- | --- |
  | `/VERYSILENT /SUPPRESSMSGBOXES` | 不询问 | 保留 |
  | `/SILENT`（含卸载键的 `QuietUninstallString`） | 不询问 | 保留 |
  | 交互式（双击 `unins000.exe` / 设置→应用→卸载） | 询问，默认「否」 | 选「是」删除，选「否」（或直接回车）保留 |

  静默路径保留数据是刻意设计：静默卸载常见于静默升级与批量清理，不应顺带清空 90 天的计时记录；要清数据由用户在交互式卸载里显式勾选「是」。旧版 `MB_YESNO`（默认「是」）导致的「静默卸载静默删库」缺陷已于 2026-11-29 修复。
- **v1.3 询问框已完成端到端验证**：2026-11-29 用 pywinauto（UIA）点击向导首屏「是(Y)」，`usPostUninstall` 的 MsgBox 正常弹出，截图确认「否(N)」带默认焦点框；直接回车后数据目录与预置的 `interactive_marker.txt` 均保留，安装目录已删除。至此「默认按钮为否」与「回车即保留」有运行证据；「选是则删除」分支仍是代码依据（未主动删测试数据）。
- **v1.3 管理员会话限制**：本轮自动化会话为 Medium 完整性（用户在 Administrators 组但未提权），`Start-Process -Verb RunAs` 会拉起 `consent.exe` 并停在 UAC，无人值守无法点击，因此**没有用 `PrivilegesRequired=admin` 的正式安装包做安装/卸载实测**。改用同一份 `[Code]`/`[Icons]`/`[InstallDelete]`（仅 `PrivilegesRequired=lowest`、`DefaultDirName={localappdata}`）编译的镜像包完成全流程验证，见下方 v1.3 记录。正式包已编译并校验图标，但管理员安装路径 `C:\Program Files\AITimekeeper` 与 `{commondesktop}` / `{commonprograms}` 两处清理未实际跑到。
- 兼容性注意：交互式卸载向导停在首屏时若强行杀掉进程，`unins000.exe` 派生的 `_unins.tmp`（位于 `%TEMP%\is-*.tmp`）会残留并持有卸载互斥量，此时再跑卸载器会以退出码 **1** 立即失败；结束该 `_unins.tmp` 进程后恢复正常。
- 2026-11-29 管理员会话实测，安装包 `dist\AI时间记录_v1.0_安装包.exe`：
  - 静默安装 `/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /SP- /TASKS=desktopicon`，退出码 **0**。
  - `C:\Program Files\AITimekeeper` 共 **17 个文件、31.38 MB**，`ai_timekeeper.exe`（90,624 字节）就位。`[Files]` 的 `Release\*` 通配未带入任何 `.pdb`（Release 产物本身不含 pdb），实际清单与 12.3 一致：`ai_timekeeper.exe`、`cnativeapi.dll`、`flutter_windows.dll`、`data\`（`app.so`、`icudtl.dat`、`flutter_assets\` 全部资源）及卸载器 `unins000.exe/.dat`。
  - 桌面快捷方式落在 **Public Desktop**：`C:\Users\Public\Desktop\AI 时间记录.lnk`（913 字节）。安装进程以管理员身份运行，`{autodesktop}` 解析到公共桌面，当前用户桌面无同名 lnk；开始菜单项在 `%ProgramData%\Microsoft\Windows\Start Menu\Programs\AI 时间记录.lnk`。
  - 卸载键只有一处：`HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\{8F3C1A72-5B4E-4D21-9C7A-6E2B8D4F1A03}_is1`，`DisplayName=AI 时间记录`、`DisplayVersion=1.0`、`InstallLocation=C:\Program Files\AITimekeeper\`。`HKLM\SOFTWARE\WOW6432Node\...\Uninstall` 与 `HKCU\...\Uninstall` 均无对应项——`ArchitecturesInstallIn64BitMode=x64compatible` 使 Inno 写入 64 位视图，而非 WOW6432Node。
  - 启动 `{app}\ai_timekeeper.exe`（先清掉旧实例），5 秒后进程存活（Responding=True，工作集约 111 MB），`logs\app-2026-11-29.log` 中 ERROR 计数为 0，随后结束进程。
  - 静默卸载 `unins000.exe /VERYSILENT /SUPPRESSMSGBOXES`，退出码 **0**；程序目录、桌面与开始菜单快捷方式、三处 Uninstall 键全部消失。
- 2026-11-29 16:10 后修复轮实测（新包 10,522,649 字节，管理员会话，先装包再手造假数据 `config.json` 与 `records\2099-01-01.json`）：
  - 静默卸载 `/VERYSILENT /SUPPRESSMSGBOXES`：退出码 **0**，安装目录已删除，两个假数据文件**原样存在**。
  - 静默卸载 `/SILENT /SUPPRESSMSGBOXES`：退出码 **0**，安装目录已删除，两个假数据文件**原样存在**。
  - 交互式卸载（`Start-Process unins000.exe` 不带参数）：向导首屏正常弹出（截图确认标题「AI 时间记录 卸载」、正文「您确认要完全移除 AI 时间记录 及其所有组件吗？」、按钮「是(Y)/否(N)」）；当轮无法自动点击，未到达询问框（v1.3 用 UIA 补完，见下方 19:00 记录）。
  - 全部测试结束后已回到测试前状态：`C:\Program Files\AITimekeeper`、`%APPDATA%\com.example`、Public Desktop 与开始菜单快捷方式、卸载键均不存在，测试用的假数据目录已删除，遗留的 `%TEMP%\is-*.tmp` 已清理。
- 2026-11-29 19:00 v1.3 全流程实测（Medium 会话，镜像包 `build\test_dist\问记_v1.3_persuser_test.exe`，与正式脚本只差安装范围）：
  - 静默安装 `/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /TASKS="desktopicon"`，退出码 **0**；`%LOCALAPPDATA%\AITimekeeper` **17 个文件、31.72 MB**，`ai_timekeeper.exe` 99,840 字节。
  - 安装前预置 `%APPDATA%\…\Programs\AI 时间记录.lnk`、桌面同名 lnk 与 HKCU Run 旧值 `AI Timekeeper`；安装后旧 lnk 被 `[InstallDelete]` 清掉，只剩 `问记.lnk` 两处。
  - 卸载键：`HKCU\…\Uninstall\{8F3C1A72-…}_is1`，`DisplayName=问记`、`DisplayVersion=1.3`、`InstallLocation=…\AITimekeeper\`。
  - `ExtractIconExW` 取安装后的 exe：返回 2 个图标（large/small 均非空），渲染确认为月牙新图标。
  - 托盘右键「开机自启」勾选后：HKCU Run 值名 **问记**，值 `C:\Users\hp\AppData\Local\AITimekeeper\ai_timekeeper.exe`（该路径无空格，未加引号；管理员安装路径含空格时会加）。
  - 静默卸载 `/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /LOG=…`，退出码 **0**；安装目录删除、数据目录保留；Run 的 `问记` 与 `AI Timekeeper` 均删除；用户桌面/开始菜单 4 个 lnk 清零；`C:\ProgramData\问记`（预置 `keep.txt`，非空）保留、`C:\ProgramData\AI 时间记录`（空）删除；卸载键消失。日志逐条记录了 8 个 lnk 路径、2 个 Run 值和 2 个 ProgramData 目录的处理结果。
  - 交互式卸载：向导首屏点「是(Y)」→ 弹出数据询问框，截图确认默认焦点在「否(N)」→ 回车 → 数据目录与 `interactive_marker.txt` 保留、安装目录删除。
  - 未跑到：公共桌面与公共开始菜单的 lnk 删除（Medium 会话对 `C:\Users\Public\Desktop` 与 `C:\ProgramData\Microsoft\Windows\Start Menu\Programs` 无写权限，无法预置文件；日志中这两个路径记为「快捷方式不存在」）。
  - 测试结束后已回到测试前状态：安装目录、`%APPDATA%\com.example\ai_timekeeper`、`C:\ProgramData\问记`、两处 Run 值、卸载键均不存在。
- **桌面快捷方式落在公共桌面的原因**（结论：正常行为，不改配置）：`DefaultDirName={autopf}` + `PrivilegesRequired=admin` 使安装进程以管理员身份运行，Inno 处于「管理员安装模式」，`{autodesktop}` 即 `{commondesktop}`，解析到 `C:\Users\Public\Desktop`。2026-11-29 复核：`C:\Users\Public\Desktop\AI 时间记录.lnk`（913 字节）存在，lnk 内嵌目标为 `C:\Program Files\AITimekeeper\ai_timekeeper.exe`，`%USERPROFILE%\Desktop` 下无同名 lnk。若改为仅当前用户可见，需要 `PrivilegesRequired=lowest` 并放弃 `{autopf}`（改 `{localappdata}`），属于分发策略变更，本轮不做。

### 12.8 便携 zip（可选）

`tools\package.ps1` 仍可用：清空重建 `dist\AI Timekeeper\`、复制 Release 产物（排除 `.pdb`）、生成 `启动.bat` / `安装自启.ps1` / `卸载自启.ps1` / `使用说明.md`、压缩成 `dist\ai_timekeeper_v1.0_win64.zip`。脚本可重复执行。

### 12.9 程序图标（v1.3）

- 源图：`tools\icon_src.png`（1280×1280，浅蓝紫月牙 + 4 颗星，白底带浅灰网格，右下角有灰色水印）。
- 去背方法：**Pillow 阈值法**。`rembg` 在本机不可用——Python 3.15 没有 `onnxruntime` 轮子（`pip` 报 `No matching distribution found`），因此没有走模型分割。
  - 三通道均 > 240 的像素 alpha=0；
  - 近白且无彩度的灰色像素（`max-min <= 10` 且 `max > 150`）也判为背景，用于清掉网格与右下角水印；
  - 余下像素按亮度线性过渡（`min` 通道 242→224 映射 alpha 0→1），过渡带内做反预乘 `C=(obs-(1-a)*255)/a` 消除白边；
  - 按 alpha≥200 的内容外接框裁切，四周留 8% 透明边距，缩到 256 母版后再 LANCZOS 缩出各档。
- 产物：`tools\app.ico`，43,152 字节，目录条目顺序 256/128/64/48/32/16（各档 23,245 / 10,020 / 4,285 / 2,945 / 1,829 / 726 字节），六档齐全；同一文件覆盖 `windows\runner\resources\app_icon.ico`，并被 `setup.iss` 的 `SetupIconFile` 引用。
- 去白边佐证（256 母版月牙左缘三点，RGBA）：`y=120` → `(161,172,217,68)`、`(87,104,204,255)`、`(70,90,214,253)`；`y=128` → `(142,151,202,111)`、`(87,105,218,255)`、`(72,90,220,251)`；`y=136` → `(193,200,231,33)`、`(94,108,202,252)`、`(69,91,218,255)`。过渡像素是「淡蓝」而不是「白」，说明白边已消除。
- 星点：源图实际是月牙 + **4 颗星**（蓝色连通域 5 个，含月牙；未找到第 5 颗）。256/128/64/48 四档 4 颗星全部保留；32 档 3 颗较大星点仍可辨（连通域面积 2/1/1 像素），16 档星点不可辨、只剩月牙轮廓。
- 托盘图标仍是 `assets\tray_icon.ico`，本轮未改（任务只要求程序与安装包图标）。