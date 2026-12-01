/// 共享常量、AI 应用名单与本地数据结构。
///
/// 所有时长在内存和磁盘上都是**整数毫秒**，只有显示时才换算成秒。
/// AI 应用只按进程名识别：appKey 就是小写 exe 基名去掉 `.exe`
/// （例如 `Doubao.exe` -> `doubao`）。名单之外的进程一律不计时。
library;

import 'dart:convert';
import 'dart:io';

// ---------------------------------------------------------------------------
// 应用信息
// ---------------------------------------------------------------------------

const String kAppName = '问记';
const String kAppVersion = '2.8.0';
const String kAppAuthor = 'DrCheng114';

/// 全局数据根目录单例。
///
/// main 在最早处调用一次 [AppPaths.initialize]，其余模块一律只读 [dataRoot]，
/// 不得各自拼接。便携模式由 exe 同级的 portable.txt 决定：数据落在 `<exe目录>\data`，
/// 且不写注册表自启；非便携模式固定在 %APPDATA%\DrCheng114\ai_timekeeper。
class AppPaths {
  AppPaths._();

  static Directory? _root;
  static bool _portable = false;

  /// 只在启动早期调用一次；重复调用返回同一结果。
  static Future<Directory> initialize() async {
    final root = _root;
    if (root != null) return root;

    final exeDir = File(Platform.resolvedExecutable).parent;
    var portable = false;
    try {
      portable = await File(
        '${exeDir.path}${Platform.pathSeparator}portable.txt',
      ).exists();
    } catch (_) {
      // 标记读不到就按非便携处理，不阻断启动。
    }
    _portable = portable;

    late final Directory resolved;
    if (portable) {
      resolved = Directory('${exeDir.path}${Platform.pathSeparator}data');
    } else {
      final appData = Platform.environment['APPDATA'];
      final base = (appData == null || appData.isEmpty)
          ? Directory.systemTemp.path
          : appData;
      resolved = Directory(
        '$base${Platform.pathSeparator}DrCheng114'
        '${Platform.pathSeparator}ai_timekeeper',
      );
    }
    _root = resolved;
    return resolved;
  }

  /// 启动前兜底；正常路径下 main 已先调用 [initialize]。
  static Directory get dataRoot =>
      _root ?? Directory(Directory.systemTemp.path);

  static bool get isPortable => _portable;
}

/// 24 个小时桶的空值，供 DailyRecord 默认使用。
const List<int> kEmptyHours = <int>[
  0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
  0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
];

// ---------------------------------------------------------------------------
// 窗口
// ---------------------------------------------------------------------------

const double kWindowWidth = 460;
const double kWindowHeight = 780;
const double kWindowMinWidth = 380;
const double kWindowMinHeight = 620;

/// 横版（宽屏双栏）布局的窗口尺寸。切换布局时由 WindowService 应用。
const double kLandscapeWindowWidth = 980;
const double kLandscapeWindowHeight = 680;
const double kLandscapeWindowMinWidth = 760;
const double kLandscapeWindowMinHeight = 560;

// ---------------------------------------------------------------------------
// 计时阈值（毫秒）
// ---------------------------------------------------------------------------

/// 采样周期。每个 tick 最多累加这么多毫秒。
const int kSampleIntervalMs = 1000;

/// 最后一次键鼠输入在这个范围内，算“正在输入”。
const int kTypingThresholdMs = 2000;

/// 超过这个时长没有任何键鼠输入，算“已离开”，输入和等待都停止累加。
const int kAwayThresholdMs = 120000;

/// 键盘按下状态的轮询周期。
const int kKeyPollIntervalMs = 16;

/// 指针位移的统计窗口。
const int kPointerWindowMs = 1000;

/// 单帧位移低于这个像素数就丢弃，不参与累计（滤掉触控板/鼠标抖动）。
const int kPointerMinFramePx = 3;

/// 窗口内累计位移达到这个像素数，才算一次“指针活动”。
const int kPointerActivityPx = 30;

// ---------------------------------------------------------------------------
// 落盘
// ---------------------------------------------------------------------------

/// 有改动时，最多这么久落盘一次。
///
/// 设为 5 秒而非更早的 15 秒：系统关机/注销时进程会被直接终止，拿不到
/// WM_ENDSESSION，最坏会丢掉上次落盘之后的数据。缩短间隔把丢失窗口压到
/// 5 秒内；单条日记录很小、原子写开销低，这个频率对磁盘无实质影响。
/// 关窗到托盘、主动退出仍会额外强制 flush（见 recorder.flushNow / close）。
const int kSaveIntervalMs = 5000;

/// 自动快照：每 5 分钟检查一次，距上次落盘的输入增量超过 60 秒就立即落盘。
const int kSnapshotCheckMs = 5 * 60 * 1000;
const int kSnapshotInputDeltaMs = 60 * 1000;

/// 启动日志清理：删除 mtime 早于 30 天的 app-*.log，单次最多 20 个。
const int kLogCleanupDays = 30;
const int kLogCleanupMaxFiles = 20;

/// 打字判定阈值可调区间（毫秒）。
const int kTypingMinMs = 500;
const int kTypingMaxMs = 5000;

/// 离开判定阈值可调区间（毫秒）：30 秒 ~ 10 分钟。
const int kAwayMinMs = 30000;
const int kAwayMaxMs = 600000;

/// 使用小贴士轮播间隔：默认 8 秒，可调 3~60 秒。
const int kTipRotationDefaultSec = 8;
const int kTipRotationMinSec = 3;
const int kTipRotationMaxSec = 60;

/// 连续写盘失败到这个次数，界面提示「保存失败」。
const int kSaveFailureNotice = 3;

/// 保留今天和之前 89 天，共 90 天。
const int kRetentionDays = 90;

/// 每日记录文件所在目录名，位于应用数据目录下。
const String kRecordsDirName = 'records';

/// 自定义名单等配置，放在 records 目录之外，不会被 90 天清理误删。
const String kConfigFileName = 'config.json';

/// 单实例锁文件，同样放在 records 之外。
const String kLockFileName = 'app.lock';

/// 托盘图标只用 PNG（Flutter 图片解码不支持 ICO）。
/// 100% 缩放用 16，150% 及以上用 32。
const String kTrayIconAsset16 = 'assets/tray_16.png';
const String kTrayIconAsset32 = 'assets/tray_32.png';

/// 安装器的 AppId（不带 Inno 的外层花括号），用于反查安装目录。
const String kUninstallAppId = '{8F3C1A72-5B4E-4D21-9C7A-6E2B8D4F1A03}';

/// 卸载器与唤醒事件名。
const String kUninstallerFileName = 'unins000.exe';
const String kUninstallLaunchFileName = 'uninstall_launch.cmd';
const String kShowWindowEventName = 'AiTimekeeper_ShowWindow_8F3C1A72';

/// 重新打开主窗口的本机回环端口：47615 起，被占用则顺延。
const int kShowServerBasePort = 47615;
const int kShowServerPortScan = 32;
const String kShowCommand = 'show';

/// 首个实例持有该命名互斥量，并据此发布实际监听端口。
const String kPortMutexName = r'Local\AiTimekeeper_Port_8F3C1A72';
const String kPortFileName = 'app.port';

/// 日志目录名，与 records 平级。
const String kLogDirName = 'logs';

/// 日志文件名前缀，完整形如 app-2026-11-29.log。
const String kLogFilePrefix = 'app-';

/// 单个日志文件上限，超过就不再写，避免把磁盘占满。
const int kLogMaxBytes = 5 * 1024 * 1024;

/// 开机自启在 HKCU Run 下的值名。
const String kAutostartValueName = '问记';

/// 旧版自启值名，只用于启动早期的一次性迁移。
const String kLegacyAutostartValueName = 'AI Timekeeper';

/// 界面主题：跟随系统 / 浅色 / 深色。
///
/// v2.4 起外观由 [AppSkin] 决定，这个字段只为兼容旧 config.json 保留，
/// 不再驱动 MaterialApp 的亮度；旧值仍会被正常读写，不会造成解析失败。
enum AppThemeMode { system, light, dark }

extension AppThemeModeLabel on AppThemeMode {
  String get label => switch (this) {
    AppThemeMode.system => '跟随系统',
    AppThemeMode.light => '浅色',
    AppThemeMode.dark => '深色',
  };

  String get id => name;

  static AppThemeMode fromId(Object? value) {
    return switch (value) {
      'light' => AppThemeMode.light,
      'dark' => AppThemeMode.dark,
      _ => AppThemeMode.system,
    };
  }
}

/// 界面皮肤：每套都有自己的渐变背景、语义色与装饰图案。
///
/// aurora / rose 是浅色系，starry / pureBlack 是深色系，pureWhite 是浅色。
/// 纯黑与纯白刻意不加任何装饰，留给喜欢极简的用户。
enum AppSkin { aurora, rose, starry, pureBlack, pureWhite }

extension AppSkinId on AppSkin {
  String get id => name;

  bool get isDark => switch (this) {
    AppSkin.aurora || AppSkin.rose || AppSkin.pureWhite => false,
    AppSkin.starry || AppSkin.pureBlack => true,
  };

  static AppSkin fromId(Object? value) => switch (value) {
    'rose' => AppSkin.rose,
    'starry' => AppSkin.starry,
    'pureBlack' => AppSkin.pureBlack,
    'pureWhite' => AppSkin.pureWhite,
    _ => AppSkin.aurora,
  };
}

/// 主界面排布：横版双栏（默认）或竖版单栏。
enum AppLayout { landscape, portrait }

extension AppLayoutId on AppLayout {
  String get id => name;

  bool get isLandscape => this == AppLayout.landscape;

  /// 切换布局时窗口要用的初始/最小尺寸。
  (double, double) get size => switch (this) {
    AppLayout.landscape => (kLandscapeWindowWidth, kLandscapeWindowHeight),
    AppLayout.portrait => (kWindowWidth, kWindowHeight),
  };

  (double, double) get minSize => switch (this) {
    AppLayout.landscape =>
      (kLandscapeWindowMinWidth, kLandscapeWindowMinHeight),
    AppLayout.portrait => (kWindowMinWidth, kWindowMinHeight),
  };

  static AppLayout fromId(Object? value) =>
      value == 'portrait' ? AppLayout.portrait : AppLayout.landscape;
}

/// AI 娘形象画风：Q 版（大头）或正常比例端庄立绘。
///
/// 两套都是本项目原创立绘，用户也可为本机某个 AI 娘放自定义图片覆盖；
/// 问记娘（[kCompanionHostId]）永远只用内置形象，不接受覆盖。
enum CompanionArtStyle { chibi, adult }

extension CompanionArtStyleId on CompanionArtStyle {
  String get id => name;

  static CompanionArtStyle fromId(Object? value) =>
      value == 'adult' ? CompanionArtStyle.adult : CompanionArtStyle.chibi;
}

/// 问记娘的固定 id；她不是任何一个 AI 产品，永远排在首位、不可替换。
const String kCompanionHostId = 'wenji';

/// AI 娘自定义形象目录名，位于数据目录下，与 avatars 平级。
/// 项目不内置、不分发、不上传这里的任何图片，只在本机读取。
const String kCompanionsDirName = 'companions';

/// 集卡解锁记录文件名，位于数据根目录下（不在 records/ 里，不会被 90 天清理误删）。
/// 内容是已解锁的 appKey 字符串数组；问记娘不写入，永远默认解锁。
const String kCompanionUnlockFileName = 'companions_unlocked.json';

// ---------------------------------------------------------------------------
// 桌宠（v2.8.0 试行）
// ---------------------------------------------------------------------------

/// 桌宠动作模板资源目录（assets/ 下）。帧序列是 AI 视频模型生成的原创素材，
/// 项目代码只负责切帧播放，不生成任何动作。
const String kPetMotionsDirName = 'pet_motions';

/// 「自动触发」动作模板的 id：由桌宠按角色人设与当前状态自行挑选动作。
const String kPetMotionAuto = 'auto';

/// 同名桌宠最多同时存在几只，防止无限添加拖慢界面。
const int kPetMaxCount = 4;

/// 自动触发动作的间隔区间（秒），每次在区间内随机取值，避免几只同时动像机器人。
const int kPetAutoMinSec = 18;
const int kPetAutoMaxSec = 42;

/// 自定义形象支持的扩展名，按优先级找第一个存在的文件。
const List<String> kCompanionImageExts = <String>[
  '.png', '.jpg', '.jpeg', '.webp', '.bmp',
];

/// 自定义形象单文件上限 8MB，超过就不加载，避免大图拖慢界面。
const int kCompanionImageMaxBytes = 8 * 1024 * 1024;

/// appKey -> 文件名里安全使用的 slug（'cherry studio' -> 'cherry_studio'）。
String companionSlug(String appKey) {
  final buf = StringBuffer();
  var lastUnderscore = false;
  for (final codeUnit in appKey.toLowerCase().codeUnits) {
    final isLower = codeUnit >= 97 && codeUnit <= 122;
    final isDigit = codeUnit >= 48 && codeUnit <= 57;
    if (isLower || isDigit) {
      buf.writeCharCode(codeUnit);
      lastUnderscore = false;
    } else if (!lastUnderscore) {
      buf.write('_');
      lastUnderscore = true;
    }
  }
  final result = buf.toString().replaceAll(RegExp(r'^_+|_+$'), '');
  return result.isEmpty ? 'unknown' : result;
}

/// 某个 AI 娘某套画风的自定义图片基名（不含扩展名）。
/// 例：companionFileName('deepseek', chibi) -> 'deepseek_chibi'
String companionFileName(String appKey, CompanionArtStyle style) =>
    '${companionSlug(appKey)}_${style.id}';

/// 形象目录名，位于数据目录下。
const String kAvatarsDirName = 'avatars';

/// 五态对应的形象文件名。
const Map<String, String> kAvatarFiles = <String, String>{
  'idle': 'idle.png',
  'typing': 'typing.png',
  'waiting': 'waiting.png',
  'away': 'away.png',
  'paused': 'paused.png',
};

/// 界面上的统计范围。
enum StatsRange { today, week, month }

extension StatsRangeLabel on StatsRange {
  String get label => switch (this) {
    StatsRange.today => '今日',
    StatsRange.week => '本周',
    StatsRange.month => '本月',
  };
}

/// 毫秒转 mm:ss，给托盘气泡这种窄地方用。
String formatMinuteSecond(int millis) {
  final safe = millis < 0 ? 0 : millis;
  final seconds = (safe + 500) ~/ 1000;
  final minutes = seconds ~/ 60;
  final rest = seconds % 60;
  return '${minutes.toString().padLeft(2, '0')}:${rest.toString().padLeft(2, '0')}';
}

// ---------------------------------------------------------------------------
// 日志
// ---------------------------------------------------------------------------

enum LogLevel { debug, info, warn, error }

/// 统一日志出口。
///
/// - 文件：只写 WARN/ERROR，按本地日期追加到 logs/app-YYYY-MM-DD.log；
/// - 标准输出：仅调试模式下全级别打印，release 不写 stdout；
/// - 单文件超过 [kLogMaxBytes] 后停止写入，并补一行超限提示。
class Logger {
  Logger._();

  static Directory? _dir;
  static bool _verbose = false;
  static String? _day;
  static int _bytes = 0;
  static bool _capped = false;

  /// [root] 是应用支持目录；[verbose] 在调试模式下传 true。
  static void init({required Directory root, required bool verbose}) {
    _dir = Directory('${root.path}${Platform.pathSeparator}$kLogDirName');
    _verbose = verbose;
  }

  static void debug(String module, String message) =>
      _write(LogLevel.debug, module, message);

  static void info(String module, String message) =>
      _write(LogLevel.info, module, message);

  static void warn(String module, String message) =>
      _write(LogLevel.warn, module, message);

  /// 异常必须带 runtimeType、message 与 stackTrace，禁止只写 message。
  static void error(
    String module,
    String message, [
    Object? error,
    StackTrace? stackTrace,
  ]) {
    final buffer = StringBuffer(message);
    if (error != null) buffer.write(' | ${error.runtimeType}: $error');
    if (stackTrace != null) buffer.write('\n$stackTrace');
    _write(LogLevel.error, module, buffer.toString());
  }

  static String get logFilePath {
    final dir = _dir;
    if (dir == null) return '';
    return '${dir.path}${Platform.pathSeparator}$kLogFilePrefix${formatDateKey(DateTime.now())}.log';
  }

  static void _write(LogLevel level, String module, String message) {
    final line = '${_stamp()} ${level.name.toUpperCase()} $module $message';
    if (_verbose) debugPrintLine(line);
    if (level == LogLevel.debug || level == LogLevel.info) return;
    _append(line);
  }

  static void _append(String line) {
    final dir = _dir;
    if (dir == null) return;
    try {
      final day = formatDateKey(DateTime.now());
      if (_day != day) {
        _day = day;
        final file = _fileFor(dir, day);
        _bytes = file.existsSync() ? file.lengthSync() : 0;
        _capped = _bytes >= kLogMaxBytes;
      }
      if (_capped) return;
      if (!dir.existsSync()) dir.createSync(recursive: true);

      final file = _fileFor(dir, day);
      final payload = '$line\n';
      file.writeAsStringSync(
        payload,
        mode: FileMode.append,
        flush: true,
        encoding: utf8,
      );
      _bytes += utf8.encode(payload).length;

      if (_bytes >= kLogMaxBytes) {
        _capped = true;
        file.writeAsStringSync(
          '${_stamp()} WARN logger 本日日志超限，后续不再记录\n',
          mode: FileMode.append,
          flush: true,
          encoding: utf8,
        );
      }
    } catch (error, stackTrace) {
      // 日志失败绝不能影响主流程，但也不能静默：调试模式打出去。
      if (_verbose) {
        debugPrintLine('LOGGER FAILED ${error.runtimeType}: $error\n$stackTrace');
      }
    }
  }

  static File _fileFor(Directory dir, String day) => File(
    '${dir.path}${Platform.pathSeparator}$kLogFilePrefix$day.log',
  );

  static String _stamp() {
    final now = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    String three(int v) => v.toString().padLeft(3, '0');
    return '${formatDateKey(now)} ${two(now.hour)}:${two(now.minute)}:'
        '${two(now.second)}.${three(now.millisecond)}';
  }
}

/// 调试模式下的标准输出；单独包一层，方便以后换成 debugPrint。
void debugPrintLine(String line) => stdout.writeln(line);

// ---------------------------------------------------------------------------
// 内置 AI 应用名单
// ---------------------------------------------------------------------------

/// 一个内置产品：展示名 + 它的全部 exe 基名。
class BuiltInApp {
  const BuiltInApp({required this.displayName, required this.exeBases});

  /// 界面和统计里的产品名。
  final String displayName;

  /// 该产品出现过的 exe 基名（小写、不含 `.exe`）。
  ///
  /// 同一产品不同版本可能换 exe 名，全部别名都归到同一个 appKey，只占一行
  /// 统计。第一个是主名，也用作 appKey。
  final List<String> exeBases;
}

/// 免翻墙即可使用的国内 AI 桌面客户端：appKey -> 展示名与 exe 别名。
///
/// appKey 就是主 exe 基名，名单之外的进程一律不计时。名单收录国内常用 AI
/// 客户端与 AI 原生 IDE（Trae），以及几个没有桌面端、只在网页识别里用到的
/// appKey（见 [kWebAiTitleRules]）——它们的 exeBases 为空，不会被进程名命中。
/// 别名来自各产品的实际 Windows 可执行文件名，会随版本变化，发现新别名直接
/// 往对应 exeBases 里加即可，反查表会自动派生。
const Map<String, BuiltInApp> kBuiltInAiApps = <String, BuiltInApp>{
  'doubao': BuiltInApp(displayName: '豆包', exeBases: <String>['doubao']),
  'kimi': BuiltInApp(
    displayName: 'Kimi',
    exeBases: <String>['kimi', 'kimi智能助手'],
  ),
  'qwenwork': BuiltInApp(
    displayName: '通义千问',
    exeBases: <String>['qwenwork', 'qianwen', 'qwen'],
  ),
  'ernie': BuiltInApp(
    displayName: '文心一言',
    exeBases: <String>['ernie', 'wenxin'],
  ),
  'yuanbao': BuiltInApp(displayName: '腾讯元宝', exeBases: <String>['yuanbao']),
  'chatglm': BuiltInApp(
    displayName: '智谱清言',
    exeBases: <String>['chatglm', 'glm', 'glmpc', 'zhipu'],
  ),
  // 智谱开放平台控制台（bigmodel.cn）只有网页端，独立成一行统计。
  'bigmodel': BuiltInApp(displayName: '智谱开放平台', exeBases: <String>[]),
  'metaso': BuiltInApp(displayName: '秘塔', exeBases: <String>['metaso']),
  'yuewen': BuiltInApp(displayName: '跃问', exeBases: <String>['yuewen']),
  'hailuo': BuiltInApp(displayName: '海螺', exeBases: <String>['hailuo']),
  'cherry studio': BuiltInApp(
    displayName: 'Cherry Studio',
    exeBases: <String>['cherry studio'],
  ),
  'chatbox': BuiltInApp(displayName: 'Chatbox', exeBases: <String>['chatbox']),
  'lm studio': BuiltInApp(
    displayName: 'LM Studio',
    exeBases: <String>['lm studio', 'lmstudio'],
  ),
  'ollama': BuiltInApp(
    displayName: 'Ollama',
    exeBases: <String>['ollama', 'ollama app'],
  ),
  'workbuddy': BuiltInApp(
    displayName: 'WorkBuddy',
    exeBases: <String>['workbuddy'],
  ),
  'trae': BuiltInApp(
    displayName: 'Trae',
    exeBases: <String>[
      'trae',
      'traecode',
      'trae cn',
      'traecode cn',
      'trae solo',
      'trae work',
      'traework',
      'trae solo cn',
      'trae work cn',
      'traework cn',
    ],
  ),
  // DeepSeek Harness
  'dsh': BuiltInApp(
    displayName: 'DeepSeek Harness',
    exeBases: <String>['deepseek harness'],
  ),
  // 以下无桌面端，只在网页标题匹配时用到；exeBases 为空不会被进程名命中。
  'deepseek': BuiltInApp(displayName: 'DeepSeek', exeBases: <String>[]),
  'chatgpt': BuiltInApp(displayName: 'ChatGPT', exeBases: <String>[]),
  'claude': BuiltInApp(displayName: 'Claude', exeBases: <String>[]),
  'gemini': BuiltInApp(displayName: 'Gemini', exeBases: <String>[]),
};

/// exe 基名 -> appKey 的反查表，全部由 [kBuiltInAiApps] 派生，不单独维护。
final Map<String, String> _exeBaseIndex = _buildExeBaseIndex();

Map<String, String> _buildExeBaseIndex() {
  final index = <String, String>{};
  for (final entry in kBuiltInAiApps.entries) {
    for (final exeBase in entry.value.exeBases) {
      // 名单是手写的，建表时再归一化一次：trim + 去 .exe + 转小写，
      // 和进程名走同一套规则，避免大小写或首尾空格导致查不到。
      final key = normalizeAppKey(exeBase);
      if (key != null) index[key] = entry.key;
    }
  }
  return Map<String, String>.unmodifiable(index);
}

/// 内置产品里有没有这个 exe 基名；有就返回它归属的 appKey。
String? builtInAppKeyForExe(String exeBase) => _exeBaseIndex[exeBase];

/// 同一个进程内部的产品细分。
///
/// 外层键是 appKey，内层键是小写窗口标题片段。只有进程本身已经在名单里
/// 命中，才会去读标题，而且标题只改显示名，不会新增统计行。
const Map<String, Map<String, String>> kTitleDisplayNames =
    <String, Map<String, String>>{
      'doubao': <String, String>{
        'ai 编程': '豆包 · AI 编程',
        'ai 搜索': '豆包 · AI 搜索',
      },
      'kimi': <String, String>{'kimi+': 'Kimi+'},
      'qwenwork': <String, String>{'deep research': '通义千问 · 深度研究'},
    };

// ---------------------------------------------------------------------------
// 网页端 AI 识别
// ---------------------------------------------------------------------------

/// 常见浏览器的 exe 基名。命中这些进程时直接允许按窗口标题识别网页版 AI。
///
/// 这份名单只是「快速通道」：v2.4 起改成以窗口类名为主判定（见
/// [isBrowserWindowClass]），任何基于 Chromium / Gecko 的浏览器——包括
/// Tabbit、夸克、Arc 等小众分支——都不需要预先列进名单。
const Set<String> kWebBrowsers = <String>{
  'chrome', 'msedge', 'firefox', 'brave', 'opera', 'vivaldi',
  'chrome_canary', 'chrome beta', 'chrome dev', 'chromium',
  'msedge beta', 'msedge dev', 'msedge canary',
  '360chrome', '360se', '360browser', 'qqbrowser', 'sogouexplorer',
  'tabbit', 'quark', 'ucbrowser', 'uc', 'liebao', 'maxthon',
  'baidubrowser', 'yandex', 'yandexbrowser', 'arc', 'thorium',
  'supermium', 'centbrowser', 'waterfox', 'librewolf', 'palemoon',
  'seamonkey', 'floorp', 'zen', 'whale', 'kiwi',
};

/// 进程名里出现这些片段时，也当成浏览器外壳。
///
/// 判定放得很宽，但只是「允许读标题」：最终是否计时仍要看标题能不能命中
/// [kWebAiTitleRules]；不读网页内容、不落盘、不进日志。
const Set<String> kBrowserNameHints = <String>{
  'chrome', 'chromium', 'edge', 'browser', 'firefox', 'gecko',
  'webkit', 'tabbit', 'quark', 'ucbrowser', 'sogou', 'liebao',
  'maxthon', 'yandex', 'vivaldi', 'brave', 'opera', 'tor',
  'waterfox', 'librewolf', 'supermium', 'thorium', 'centbrowser',
  'seamonkey', 'floorp', 'whale', 'arc',
};

/// 浏览器窗口类名（小写）。
///
/// Chromium 系（Chrome / Edge / Tabbit / 夸克 / Arc / Brave ...）统一用
/// `Chrome_WidgetWin_1`，Firefox 系用 `MozillaWindowClass`。这比枚举进程名
/// 可靠得多：换一个国产浏览器、换一个版本，都不用改名单。
const Set<String> kBrowserWindowClasses = <String>{
  'chrome_widgetwin_0',
  'chrome_widgetwin_1',
  'chrome_widgetwin_2',
  'mozillawindowclass',
  'mozilladialogclass',
};

/// 网页标题关键字 -> appKey。全部小写，按标题片段匹配（contains）。
///
/// 每条关键字必须足够独特，避免把普通网页误判成 AI。顺序无关：取最长匹配的
/// 一条，防止「通义千问」被更短的「千问」抢先命中。v2.4 补齐了智谱开放
/// 平台（bigmodel.cn 控制台标题里通常只有「智谱AI开放平台」，没有「清言」）
/// 以及各家产品的英文 / 别名写法。
const Map<String, String> kWebAiTitleRules = <String, String>{
  // 智谱开放平台 / BigModel / 智谱清言 / GLM。
  '智谱ai开放平台': 'bigmodel',
  '智谱开放平台': 'bigmodel',
  'zhipu ai': 'bigmodel',
  'bigmodel': 'bigmodel',
  '智谱ai': 'bigmodel',
  '智谱清言': 'chatglm',
  'chatglm': 'chatglm',
  'zhipu': 'chatglm',
  'glm': 'chatglm',
  '智谱': 'chatglm',
  // 阿里通义千问。
  '通义千问': 'qwenwork',
  'tongyi': 'qwenwork',
  'qwen': 'qwenwork',
  '通义': 'qwenwork',
  '千问': 'qwenwork',
  // DeepSeek。
  'deepseek harness': 'dsh',
  'deepseek': 'deepseek',
  '深度求索': 'deepseek',
  // 海外三家。
  'chatgpt': 'chatgpt',
  'openai': 'chatgpt',
  'claude': 'claude',
  'anthropic': 'claude',
  'gemini': 'gemini',
  'google bard': 'gemini',
  // 国内其它网页端。
  '豆包': 'doubao',
  'doubao': 'doubao',
  'kimi': 'kimi',
  'moonshot': 'kimi',
  '月之暗面': 'kimi',
  '腾讯元宝': 'yuanbao',
  'yuanbao': 'yuanbao',
  '元宝': 'yuanbao',
  '文心一言': 'ernie',
  'yiyan': 'ernie',
  'ernie': 'ernie',
  '文心': 'ernie',
  '秘塔': 'metaso',
  'metaso': 'metaso',
  '跃问': 'yuewen',
  'yuewen': 'yuewen',
  '海螺': 'hailuo',
  'hailuo': 'hailuo',
  'workbuddy': 'workbuddy',
  'trae': 'trae',
};

/// 进程 appKey 是否在已知浏览器名单，或名字里带浏览器内核片段。
bool isWebBrowser(String appKey) {
  if (kWebBrowsers.contains(appKey)) return true;
  for (final hint in kBrowserNameHints) {
    if (appKey.contains(hint)) return true;
  }
  return false;
}

/// 窗口类名是否是浏览器外壳。类名只是窗口类型标识，不含页面内容。
bool isBrowserWindowClass(String? windowClass) {
  if (windowClass == null || windowClass.isEmpty) return false;
  final lower = windowClass.toLowerCase();
  if (kBrowserWindowClasses.contains(lower)) return true;
  return lower.contains('chrome_widgetwin') || lower.contains('mozillawindow');
}

/// 从网页标题里识别 AI 产品；识别不到返回 null。
///
/// 纯函数：只看传入的字符串，不碰原生。用「最长关键字优先」匹配，命中后
/// 归一到内置 appKey，保证网页版与桌面端合并成同一行统计。
String? webAiKeyFromTitle(String? title) {
  if (title == null || title.isEmpty) return null;
  final lower = title.toLowerCase();
  String? best;
  var bestLen = 0;
  for (final entry in kWebAiTitleRules.entries) {
    if (lower.contains(entry.key) && entry.key.length > bestLen) {
      best = entry.value;
      bestLen = entry.key.length;
    }
  }
  return best;
}

/// 命中标题规则的那条关键字，仅用于「网页识别自检」展示，不落盘。
String? webAiMatchKeyword(String? title) {
  if (title == null || title.isEmpty) return null;
  final lower = title.toLowerCase();
  String? best;
  var bestLen = 0;
  for (final entry in kWebAiTitleRules.entries) {
    if (lower.contains(entry.key) && entry.key.length > bestLen) {
      best = entry.key;
      bestLen = entry.key.length;
    }
  }
  return best;
}

/// 内置名单的产品名，按声明顺序拼成一行，给界面说明文字用。
String get kBuiltInAppNames =>
    kBuiltInAiApps.values.map((app) => app.displayName).join('、');

const Map<String, String> _builtInAppNamesZhTW = <String, String>{
  'doubao': '豆包',
  'kimi': 'Kimi',
  'qwenwork': '通義千問',
  'ernie': '文心一言',
  'yuanbao': '騰訊元寶',
  'chatglm': '智譜清言',
  'bigmodel': '智譜開放平台',
  'metaso': '秘塔',
  'yuewen': '躍問',
  'hailuo': '海螺',
  'cherry studio': 'Cherry Studio',
  'chatbox': 'Chatbox',
  'lm studio': 'LM Studio',
  'ollama': 'Ollama',
  'workbuddy': 'WorkBuddy',
  'trae': 'Trae',
  'dsh': 'DeepSeek Harness',
  'deepseek': 'DeepSeek',
  'chatgpt': 'ChatGPT',
  'claude': 'Claude',
  'gemini': 'Gemini',
};

const Map<String, String> _builtInAppNamesEn = <String, String>{
  'doubao': 'Doubao',
  'kimi': 'Kimi',
  'qwenwork': 'Tongyi Qianwen',
  'ernie': 'Ernie Bot',
  'yuanbao': 'Tencent Yuanbao',
  'chatglm': 'Zhipu Qingyan',
  'bigmodel': 'Zhipu BigModel',
  'metaso': 'Mita',
  'yuewen': 'Yuewen',
  'hailuo': 'Hailuo',
  'cherry studio': 'Cherry Studio',
  'chatbox': 'Chatbox',
  'lm studio': 'LM Studio',
  'ollama': 'Ollama',
  'workbuddy': 'WorkBuddy',
  'trae': 'Trae',
  'dsh': 'DeepSeek Harness',
  'deepseek': 'DeepSeek',
  'chatgpt': 'ChatGPT',
  'claude': 'Claude',
  'gemini': 'Gemini',
};

/// 按界面语言返回内置名单的产品名，顺序与 [kBuiltInAiApps] 一致。
String builtInAppNamesFor(String lang) {
  final names = switch (lang) {
    'en' => _builtInAppNamesEn,
    'zhTW' => _builtInAppNamesZhTW,
    _ => <String, String>{},
  };
  return kBuiltInAiApps.entries
      .map((entry) => names[entry.key] ?? entry.value.displayName)
      .join(lang == 'en' ? ', ' : '、');
}

/// 单个内置应用按界面语言返回的产品名；未知 appKey 原样返回。
String builtInAppNameFor(String appKey, String lang) {
  final names = switch (lang) {
    'en' => _builtInAppNamesEn,
    'zhTW' => _builtInAppNamesZhTW,
    _ => <String, String>{},
  };
  return names[appKey] ?? kBuiltInAiApps[appKey]?.displayName ?? appKey;
}

/// 统计展示用名称：内置应用按界面语言取译名，其余回落到记录里保存的名称。
String localizedDisplayName(String appKey, String displayName, String lang) {
  if (isBuiltInAiApp(appKey)) return builtInAppNameFor(appKey, lang);
  return displayName;
}

// ---------------------------------------------------------------------------
// 状态
// ---------------------------------------------------------------------------

/// 显示优先级：已暂停 > 不在统计范围 > 已离开 > 输入 > 等待。
enum TrackingStatus { typing, waiting, away, paused, outOfScope }

extension TrackingStatusLabel on TrackingStatus {
  String get label => switch (this) {
    TrackingStatus.typing => '输入中',
    TrackingStatus.waiting => '等待中',
    TrackingStatus.away => '已离开',
    TrackingStatus.paused => '已暂停',
    TrackingStatus.outOfScope => '不计时',
  };
}

/// 界面状态推导，规则与顺序固定：
///
/// paused -> paused；selfForeground -> outOfScope；不在白名单 -> outOfScope；
/// 键盘 2000ms 内 -> typing；120000ms 内 -> waiting；否则 -> away。
///
/// 只做推导，不碰原生、不读配置；累加归类仍由 [classifyTick] 单独决定。
TrackingStatus statusFor({
  required int nowMs,
  required int lastKeyDownMs,
  required int lastPointerActivityMs,
  required bool paused,
  required bool selfForeground,
  required bool inWhitelist,
  required int typingThresholdMs,
  required int awayThresholdMs,
  List<WindowBinding> windowBindings = const <WindowBinding>[],
  String? processKey,
  String? windowTitle,
  Set<String> excludedAppKeys = const <String>{},
}) {
  if (paused) return TrackingStatus.paused;
  if (selfForeground) return TrackingStatus.outOfScope;
  final binding = matchWindowBinding(
    windowBindings,
    processKey: processKey,
    windowTitle: windowTitle,
  );
  final excluded =
      (processKey != null && excludedAppKeys.contains(processKey)) ||
      (binding != null && excludedAppKeys.contains(binding.appKey));
  if (excluded) return TrackingStatus.outOfScope;
  // 绑定命中视为在统计范围内；否则仍按内置/自定义名单判定。
  final tracked = binding != null || inWhitelist;
  if (!tracked) return TrackingStatus.outOfScope;
  if (nowMs - lastKeyDownMs <= typingThresholdMs) {
    return TrackingStatus.typing;
  }
  // 与 classifyTick 一致：键盘说了算，超过阈值没按键就是「已离开」。
  if (nowMs - lastKeyDownMs > awayThresholdMs) return TrackingStatus.away;
  final lastActivityMs = lastPointerActivityMs > lastKeyDownMs
      ? lastPointerActivityMs
      : lastKeyDownMs;
  if (nowMs - lastActivityMs > awayThresholdMs) return TrackingStatus.away;
  return TrackingStatus.waiting;
}

// ---------------------------------------------------------------------------
// 进程名 -> appKey
// ---------------------------------------------------------------------------

/// 把进程名规范成 appKey，空名返回 null。
String? normalizeAppKey(String processName) {
  var name = processName.trim();
  if (name.length > 4 && name.toLowerCase().endsWith('.exe')) {
    name = name.substring(0, name.length - 4);
  }
  name = name.trim().toLowerCase();
  return name.isEmpty ? null : name;
}

/// 该进程是否是内置的 AI 应用。
bool isBuiltInAiApp(String appKey) => kBuiltInAiApps.containsKey(appKey);

/// 从完整 exe 路径里取进程名（小写基名，去掉 `.exe`）；空路径返回 null。
///
/// 同时接受 `\\` 和 `/` 两种分隔符。processKey 和“自己的 exe 名”都走这里，
/// 保证路径到进程名只有一套规则。
String? processNameFromPath(String path) {
  final trimmed = path.trim();
  if (trimmed.isEmpty) return null;
  final separator = trimmed.lastIndexOf(RegExp(r'[\\/]'));
  final baseName = separator >= 0
      ? trimmed.substring(separator + 1)
      : trimmed;
  return normalizeAppKey(baseName);
}

/// 把任意进程名（可带 `.exe`、大小写随意）解析成 appKey；空名返回 null。
///
/// 内置别名优先（`Qianwen.exe` -> `qwenwork`），其次就是基名本身。识别和
/// 配置读写都走这一个入口，不另开第二套名字空间。
String? appKeyForProcess(String processName) {
  final exeBase = normalizeAppKey(processName);
  if (exeBase == null) return null;
  return builtInAppKeyForExe(exeBase) ?? exeBase;
}

/// 显示名。窗口标题只用于在已命中的进程内部细分，不会把陌生进程变成 AI。
String displayNameFor(String appKey, {String? windowTitle}) {
  final base =
      kBuiltInAiApps[appKey]?.displayName ?? _displayNameFromKey(appKey);
  if (windowTitle == null || windowTitle.isEmpty) return base;
  final rules = kTitleDisplayNames[appKey];
  if (rules == null) return base;
  final lowerTitle = windowTitle.toLowerCase();
  for (final entry in rules.entries) {
    if (lowerTitle.contains(entry.key)) return entry.value;
  }
  return base;
}

/// 统一成 `yyyy-MM-dd`，也是每日文件名。
String formatDateKey(DateTime date) {
  final year = date.year.toString().padLeft(4, '0');
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  return '$year-$month-$day';
}

String _displayNameFromKey(String appKey) {
  if (appKey.isEmpty) return '未知应用';
  return appKey
      .split(RegExp(r'[\s_-]+'))
      .where((part) => part.isNotEmpty)
      .map((part) => part[0].toUpperCase() + part.substring(1))
      .join(' ');
}

// ---------------------------------------------------------------------------
// 数据结构
// ---------------------------------------------------------------------------

/// 单个软件当天的累计。
class AppUsage {
  const AppUsage({
    required this.appKey,
    required this.displayName,
    this.processName = '',
    this.inputMillis = 0,
    this.waitMillis = 0,
  });

  factory AppUsage.fromJson(
    Map<String, dynamic> json, {
    String fallbackKey = '',
  }) {
    final rawKey = _stringValue(json['appKey']).toLowerCase();
    final appKey = rawKey.isEmpty ? fallbackKey.toLowerCase() : rawKey;
    // toJson 写的是 'name'，这里必须读同名键，否则显示名会静默退化成「未知应用」。
    final displayName = _stringValue(json['name']);
    return AppUsage(
      appKey: appKey,
      displayName: displayName.isEmpty ? displayNameFor(appKey) : displayName,
      processName: _stringValue(json['process']),
      inputMillis: _nonNegativeInt(json['inputMillis']),
      waitMillis: _nonNegativeInt(json['waitMillis']),
    );
  }

  final String appKey;
  final String displayName;

  /// 探测到的 exe 基名（小写、去掉 `.exe`，例如 `doubao`），来自 Win32Ffi.processKey。
  final String processName;

  final int inputMillis;
  final int waitMillis;

  int get totalMillis => inputMillis + waitMillis;

  AppUsage copyWith({
    String? appKey,
    String? displayName,
    String? processName,
    int? inputMillis,
    int? waitMillis,
  }) {
    return AppUsage(
      appKey: appKey ?? this.appKey,
      displayName: displayName ?? this.displayName,
      processName: processName ?? this.processName,
      inputMillis: inputMillis ?? this.inputMillis,
      waitMillis: waitMillis ?? this.waitMillis,
    );
  }

  /// 把一个 1000ms 片段并进来。
  ///
  /// 进程名只在原来为空时补写：首次探测到的 exe 基名会留下来，之后即使同名
  /// 应用换了别名也不会覆盖历史记录。
  AppUsage mergeTick({
    required int inputMillis,
    required int waitMillis,
    required String processName,
  }) {
    return AppUsage(
      appKey: appKey,
      displayName: displayName,
      processName: this.processName.isEmpty ? processName : this.processName,
      inputMillis: this.inputMillis + inputMillis,
      waitMillis: this.waitMillis + waitMillis,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'process': processName,
    'name': displayName,
    'inputMillis': inputMillis,
    'waitMillis': waitMillis,
  };
}

/// 一天的记录，对应 `records/yyyy-MM-dd.json`。
class DailyRecord {
  const DailyRecord({
    required this.date,
    this.inputMillis = 0,
    this.waitMillis = 0,
    this.apps = const <String, AppUsage>{},
    this.hourlyInput = kEmptyHours,
    this.hourlyWait = kEmptyHours,
  });

  factory DailyRecord.empty([DateTime? date]) {
    return DailyRecord(date: formatDateKey(date ?? DateTime.now()));
  }

  /// 读取时以各软件分项求和为准；顶层数字只用于人眼查看。
  factory DailyRecord.fromJson(Map<String, dynamic> json) {
    final apps = <String, AppUsage>{};
    var inputFromApps = 0;
    var waitFromApps = 0;

    final rawApps = json['apps'];
    if (rawApps is Map) {
      for (final entry in rawApps.entries) {
        final key = entry.key.toString();
        if (entry.value is! Map) continue;
        final usage = AppUsage.fromJson(
          _stringKeyedMap(entry.value),
          fallbackKey: key,
        );
        final resolvedKey = usage.appKey.isEmpty ? key : usage.appKey;
        apps[resolvedKey] = usage;
        inputFromApps += usage.inputMillis;
        waitFromApps += usage.waitMillis;
      }
    }

    final rawDate = _stringValue(json['date']);
    final hasApps = apps.isNotEmpty;

    return DailyRecord(
      date: rawDate.isEmpty ? formatDateKey(DateTime.now()) : rawDate,
      inputMillis: hasApps
          ? inputFromApps
          : _nonNegativeInt(json['inputMillis']),
      waitMillis: hasApps ? waitFromApps : _nonNegativeInt(json['waitMillis']),
      apps: Map<String, AppUsage>.unmodifiable(apps),
      // version 1 文件没有这两个字段，一律按全 0 处理，不抛异常。
      hourlyInput: _hourArray(json['hourlyInput']),
      hourlyWait: _hourArray(json['hourlyWait']),
    );
  }

  final String date;
  final int inputMillis;
  final int waitMillis;

  /// appKey -> 当天累计。
  final Map<String, AppUsage> apps;

  /// 按小时聚合的输入毫秒，长度固定 24，索引就是小时。
  final List<int> hourlyInput;

  /// 按小时聚合的等待毫秒，长度固定 24。
  final List<int> hourlyWait;

  int get totalMillis => inputMillis + waitMillis;

  bool get isEmpty => totalMillis == 0 && apps.isEmpty;

  /// 按总时长从大到小；相同时按显示名排序，保证列表顺序稳定。
  List<AppUsage> get sortedApps {
    final list = apps.values.toList(growable: false);
    final sorted = List<AppUsage>.of(list);
    sorted.sort((a, b) {
      final byTotal = b.totalMillis.compareTo(a.totalMillis);
      if (byTotal != 0) return byTotal;
      return a.displayName.compareTo(b.displayName);
    });
    return sorted;
  }

  /// 往某个小时的桶里加时长，越界小时直接忽略。
  DailyRecord addHour(int hour, {int input = 0, int wait = 0}) {
    if (hour < 0 || hour > 23) return this;
    final nextInput = List<int>.of(hourlyInput);
    final nextWait = List<int>.of(hourlyWait);
    nextInput[hour] += input;
    nextWait[hour] += wait;
    return copyWith(hourlyInput: nextInput, hourlyWait: nextWait);
  }

  /// 合并另一份记录：分项按 appKey 相加，小时桶逐格相加。
  DailyRecord merge(DailyRecord other) {
    final merged = <String, AppUsage>{...apps};
    for (final entry in other.apps.entries) {
      final existing = merged[entry.key];
      merged[entry.key] = existing == null
          ? entry.value
          : existing.copyWith(
              inputMillis: existing.inputMillis + entry.value.inputMillis,
              waitMillis: existing.waitMillis + entry.value.waitMillis,
            );
    }
    final nextInput = List<int>.generate(24, (i) => hourlyInput[i] + other.hourlyInput[i]);
    final nextWait = List<int>.generate(24, (i) => hourlyWait[i] + other.hourlyWait[i]);
    return copyWith(
      inputMillis: inputMillis + other.inputMillis,
      waitMillis: waitMillis + other.waitMillis,
      apps: merged,
      hourlyInput: nextInput,
      hourlyWait: nextWait,
    );
  }

  DailyRecord copyWith({
    String? date,
    int? inputMillis,
    int? waitMillis,
    Map<String, AppUsage>? apps,
    List<int>? hourlyInput,
    List<int>? hourlyWait,
  }) {
    return DailyRecord(
      date: date ?? this.date,
      inputMillis: inputMillis ?? this.inputMillis,
      waitMillis: waitMillis ?? this.waitMillis,
      apps: apps ?? this.apps,
      hourlyInput: hourlyInput ?? this.hourlyInput,
      hourlyWait: hourlyWait ?? this.hourlyWait,
    );
  }

  /// 顶层数字优先由分项求和，避免两个来源漂移。
  /// 唯一例外：apps 为空时（v1 老格式只有顶层值），保留顶层原值，
  /// 与 fromJson 的兼容分支对称，否则一次写盘就会把历史总量清零。
  Map<String, dynamic> toJson() {
    var inputTotal = 0;
    var waitTotal = 0;
    final appJson = <String, dynamic>{};
    for (final entry in apps.entries) {
      inputTotal += entry.value.inputMillis;
      waitTotal += entry.value.waitMillis;
      appJson[entry.key] = entry.value.toJson();
    }
    final hasApps = apps.isNotEmpty;
    return <String, dynamic>{
      'version': 2,
      'date': date,
      'inputMillis': hasApps ? inputTotal : inputMillis,
      'waitMillis': hasApps ? waitTotal : waitMillis,
      'hourlyInput': List<int>.of(hourlyInput),
      'hourlyWait': List<int>.of(hourlyWait),
      'apps': appJson,
    };
  }
}

/// 窗口绑定的匹配方式。
enum WindowBindingType { exe, title }

extension WindowBindingTypeLabel on WindowBindingType {
  String get label => switch (this) {
    WindowBindingType.exe => '按进程',
    WindowBindingType.title => '按标题关键字',
  };

  String get id => name;

  static WindowBindingType fromId(Object? value) {
    return value == 'title' ? WindowBindingType.title : WindowBindingType.exe;
  }
}

/// 一条用户手动建立的窗口绑定。
///
/// `exe` 类型比较 exe 基名（忽略大小写全等），`title` 类型判断窗口标题是否
/// 包含 pattern（忽略大小写）。窗口标题只在运行时用于匹配，绝不落盘。
class WindowBinding {
  const WindowBinding({
    required this.type,
    required this.pattern,
    required this.appKey,
    required this.name,
  });

  factory WindowBinding.fromJson(Map<String, dynamic> json) {
    final pattern = _stringValue(json['pattern']).trim();
    final rawKey = _stringValue(json['appKey']).trim();
    final name = _stringValue(json['name']).trim();
    return WindowBinding(
      type: WindowBindingTypeLabel.fromId(json['type']),
      pattern: pattern,
      appKey: normalizeAppKey(rawKey) ?? rawKey.toLowerCase(),
      name: name.isEmpty ? (rawKey.isEmpty ? pattern : rawKey) : name,
    );
  }

  final WindowBindingType type;

  /// exe 类型是基名（不带 .exe），title 类型是标题片段。
  final String pattern;

  /// 记录里使用的稳定标识。
  final String appKey;

  /// 记录和界面展示的名称。
  final String name;

  bool get isValid => pattern.isNotEmpty && appKey.isNotEmpty;

  WindowBinding copyWith({
    WindowBindingType? type,
    String? pattern,
    String? appKey,
    String? name,
  }) {
    return WindowBinding(
      type: type ?? this.type,
      pattern: pattern ?? this.pattern,
      appKey: appKey ?? this.appKey,
      name: name ?? this.name,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'type': type.id,
    'pattern': pattern,
    'appKey': appKey,
    'name': name,
  };
}

/// 遍历绑定列表，返回第一条命中的绑定；都不命中返回 null。
///
/// 纯函数：只看传入的进程名与窗口标题，不碰原生、不读配置。
WindowBinding? matchWindowBinding(
  List<WindowBinding> bindings, {
  String? processKey,
  String? windowTitle,
}) {
  if (bindings.isEmpty) return null;
  final process = processKey?.trim().toLowerCase();
  final title = windowTitle?.toLowerCase();
  for (final binding in bindings) {
    if (!binding.isValid) continue;
    switch (binding.type) {
      case WindowBindingType.exe:
        if (process != null && process == binding.pattern.toLowerCase()) {
          return binding;
        }
        break;
      case WindowBindingType.title:
        if (title != null &&
            title.contains(binding.pattern.toLowerCase())) {
          return binding;
        }
        break;
    }
  }
  return null;
}

/// 标题打码：只保留前两个字符，其余用省略号代替。
///
/// 只在调试日志里用；界面和记录都不写窗口标题。
String maskWindowTitle(String? title) {
  if (title == null || title.isEmpty) return '';
  if (title.length <= 2) return title;
  return '${title.substring(0, 2)}…';
}

/// `config.json` 的内容：自定义加入 / 排除的进程，以及暂停状态之外的偏好。
class AppConfig {
  const AppConfig({
    this.allowlist = const <String>{},
    this.excludelist = const <String>{},
    this.typingThresholdMs = kTypingThresholdMs,
    this.awayThresholdMs = kAwayThresholdMs,
    this.themeMode = AppThemeMode.system,
    this.skin = AppSkin.aurora,
    this.layout = AppLayout.landscape,
    this.windowBindings = const <WindowBinding>[],
    this.autostartEnabled = false,
    this.hasCompletedOnboarding = false,
    this.silentStart = false,
    this.hideTrayIcon = false,
    this.tipRotationSec = kTipRotationDefaultSec,
    this.lang = 'zhCN',
    this.eggSelfViewShown = false,
    this.launchCount = 0,
    this.settingsOpenCount = 0,
    this.tipsShownCount = 0,
    this.installAt = '',
    this.eggAuthorNoteShown = false,
    this.milestonesHit = const <String>[],
    this.eggFound = const <String>[],
    this.eggRevealed = const <String>[],
    this.eggNightOwlSeen = false,
    this.restRemindEnabled = true,
    this.restRemindMinutes = 50,
    this.pomodoroEnabled = false,
    this.pomodoroMinutes = 25,
    this.appAliases = const <String, String>{},
    this.dailyGoalMinutes = 120,
    this.webAiDetectionEnabled = true,
    this.companionEnabled = true,
    this.companionArtStyle = CompanionArtStyle.chibi,
    this.petTrialEnabled = false,
    this.petMotionId = kPetMotionAuto,
    this.petRoster = const <String>[kCompanionHostId],
  });

  /// 缺字段的老配置按默认值补齐；越界值夹到合法区间。
  factory AppConfig.fromJson(Map<String, dynamic> json) {
    return AppConfig(
      allowlist: _appKeySet(json['allowlist']),
      excludelist: _appKeySet(json['excludelist']),
      typingThresholdMs: _clampInt(
        json['typingThresholdMs'],
        kTypingThresholdMs,
        kTypingMinMs,
        kTypingMaxMs,
      ),
      awayThresholdMs: _clampInt(
        json['awayThresholdMs'],
        kAwayThresholdMs,
        kAwayMinMs,
        kAwayMaxMs,
      ),
      themeMode: AppThemeModeLabel.fromId(json['themeMode']),
      skin: AppSkinId.fromId(json['skin']),
      layout: AppLayoutId.fromId(json['layout']),
      windowBindings: _windowBindingList(json['windowBindings']),
      autostartEnabled: json['autostartEnabled'] == true,
      hasCompletedOnboarding: json['hasCompletedOnboarding'] == true,
      silentStart: json['silentStart'] == true,
      hideTrayIcon: json['hideTrayIcon'] == true,
      tipRotationSec: _clampInt(
        json['tipRotationSec'],
        kTipRotationDefaultSec,
        kTipRotationMinSec,
        kTipRotationMaxSec,
      ),
      lang: _normalizeLang(json['lang']),
      eggSelfViewShown: json['eggSelfViewShown'] == true,
      launchCount: _clampInt(json['launchCount'], 0, 0, 1 << 30),
      settingsOpenCount: _clampInt(json['settingsOpenCount'], 0, 0, 1 << 30),
      tipsShownCount: _clampInt(json['tipsShownCount'], 0, 0, 1 << 30),
      installAt: _stringValue(json['installAt']),
      eggAuthorNoteShown: json['eggAuthorNoteShown'] == true,
      milestonesHit: (json['milestonesHit'] is List)
          ? (json['milestonesHit'] as List)
              .map((item) => item.toString())
              .where((item) => const <String>['100', '500', '1000'].contains(item))
              .toList(growable: false)
          : const <String>[],
      eggFound: _eggIdList(json['eggFound']),
      eggRevealed: _eggIdList(json['eggRevealed']),
      eggNightOwlSeen: json['eggNightOwlSeen'] == true,
      restRemindEnabled: json['restRemindEnabled'] != false,
      restRemindMinutes: _clampInt(json['restRemindMinutes'], 50, 20, 120),
      pomodoroEnabled: json['pomodoroEnabled'] == true,
      pomodoroMinutes: _clampInt(json['pomodoroMinutes'], 25, 10, 60),
      appAliases: _aliasMap(json['appAliases']),
      dailyGoalMinutes: _clampInt(json['dailyGoalMinutes'], 120, 30, 600),
      webAiDetectionEnabled: json['webAiDetectionEnabled'] != false,
      companionEnabled: json['companionEnabled'] != false,
      companionArtStyle:
          CompanionArtStyleId.fromId(json['companionArtStyle']),
      petTrialEnabled: json['petTrialEnabled'] == true,
      petMotionId: _stringValue(json['petMotionId']).isEmpty
          ? kPetMotionAuto
          : _stringValue(json['petMotionId']),
      petRoster: _petRoster(json['petRoster']),
    );
  }

  /// 桌宠名册：只保留合法 appKey、去重、问记娘永远在首位，且不超过上限。
  static List<String> _petRoster(Object? value) {
    if (value is! List) return const <String>[kCompanionHostId];
    final seen = <String>{};
    final result = <String>[];
    for (final item in value) {
      final key = item.toString();
      if (key.isEmpty || seen.contains(key)) continue;
      // 客人必须是已定义的角色；问记娘单独处理，保证正主永不被挤掉。
      if (key != kCompanionHostId && !kBuiltInAiApps.containsKey(key)) continue;
      seen.add(key);
      result.add(key);
    }
    // 正主不但要存在，还必须排在首位（老配置或手工改动过 config.json 时
    // 顺序可能是乱的）。先移除再 insert(0)，且不受上限截断影响。
    result.remove(kCompanionHostId);
    result.insert(0, kCompanionHostId);
    return result.take(kPetMaxCount).toList(growable: false);
  }

  /// 用户手动加入名单的 appKey，和内置名单一起决定“算不算 AI 应用”。
  final Set<String> allowlist;

  /// 用户手动排除的 appKey。排除优先级最高：压过自定义加入和内置名单，
  /// 被排除的进程不产生任何新计时，但当天已经累计的历史数字保留。
  final Set<String> excludelist;

  /// 键盘距现在多久之内算「输入」，默认 2000ms。
  final int typingThresholdMs;

  /// 键盘距现在多久之后算「已离开」，默认 120000ms（2 分钟）。
  final int awayThresholdMs;

  /// 界面主题偏好，默认跟随系统。v2.4 起仅作旧配置兼容，外观由 [skin] 决定。
  final AppThemeMode themeMode;

  /// 界面皮肤（渐变配色 + 装饰），默认极光。
  final AppSkin skin;

  /// 主界面排布，默认横版双栏。
  final AppLayout layout;

  /// 用户手动建立的窗口绑定，按顺序匹配，先命中先用。
  final List<WindowBinding> windowBindings;

  /// 是否开机自启。默认关闭：只有用户主动打开才会写注册表。
  final bool autostartEnabled;

  /// 是否已经看完（或跳过）首次启动引导。
  final bool hasCompletedOnboarding;

  /// 静默启动：开机自启时只留托盘，不显示主窗口。需要 [autostartEnabled]。
  final bool silentStart;

  /// 隐藏托盘图标。需要 [silentStart]，否则无法恢复窗口。
  final bool hideTrayIcon;

  /// 使用小贴士轮播间隔（秒），3~60，默认 8。
  final int tipRotationSec;

  /// 界面语言，合法值 zhCN / zhTW / en；缺字段或非法值回落 zhCN。
  final String lang;

  /// 彩蛋状态与统计计数。
  final bool eggSelfViewShown;
  final int launchCount;
  final int settingsOpenCount;
  final int tipsShownCount;
  final String installAt;
  final bool eggAuthorNoteShown;
  final List<String> milestonesHit;
  final List<String> eggFound;
  final List<String> eggRevealed;
  final bool eggNightOwlSeen;

  /// 休息提醒与番茄钟。
  final bool restRemindEnabled;
  final int restRemindMinutes;
  final bool pomodoroEnabled;
  final int pomodoroMinutes;

  /// appKey -> 自定义显示名；空串回到默认名。
  final Map<String, String> appAliases;

  /// 日均输入目标（分钟），30~600，默认 120。
  final int dailyGoalMinutes;

  /// 是否识别浏览器里的网页版 AI（读标题匹配，不落盘）。默认开启。
  final bool webAiDetectionEnabled;

  /// 是否显示 AI 娘（小贴士改由角色台词发出）。默认开启，可在设置关闭。
  final bool companionEnabled;

  /// AI 娘形象画风，默认 Q 版。
  final CompanionArtStyle companionArtStyle;

  /// 桌宠（试行）总开关，默认**关闭**。开启后主窗口切成透明置顶窗，
  /// 里面同时放若干只可独立拖动的桌宠。
  final bool petTrialEnabled;

  /// 当前选中的动作模板 id，[kPetMotionAuto] 表示自动按人设触发。
  final String petMotionId;

  /// 桌面上的桌宠名单（appKey）。问记娘恒在首位，不可移除。
  final List<String> petRoster;

  /// 最终判定，优先级固定：排除 > 允许（自定义 + 内置）。
  bool isTracked(String appKey) {
    if (isExcluded(appKey)) return false;
    return kBuiltInAiApps.containsKey(appKey) || allowlist.contains(appKey);
  }

  bool isExcluded(String appKey) => excludelist.contains(appKey);

  /// 加入允许名单：只动 allowlist。要不要真的计时由 [isTracked] 统一决定。
  AppConfig allow(String appKey) {
    return copyWith(allowlist: <String>{...allowlist, appKey});
  }

  /// 排除：只写 excludelist，绝不改动 allowlist。
  ///
  /// 两个名单互不影响，才能保证“排除 → 取消排除”回到进入前那一刻的状态。
  AppConfig exclude(String appKey) {
    return copyWith(excludelist: <String>{...excludelist, appKey});
  }

  /// 取消排除：只从 excludelist 移除，allowlist 原样保留。
  AppConfig unexclude(String appKey) {
    return copyWith(excludelist: <String>{...excludelist}..remove(appKey));
  }

  AppConfig copyWith({
    Set<String>? allowlist,
    Set<String>? excludelist,
    int? typingThresholdMs,
    int? awayThresholdMs,
    AppThemeMode? themeMode,
    AppSkin? skin,
    AppLayout? layout,
    List<WindowBinding>? windowBindings,
    bool? autostartEnabled,
    bool? hasCompletedOnboarding,
    bool? silentStart,
    bool? hideTrayIcon,
    int? tipRotationSec,
    String? lang,
    bool? eggSelfViewShown,
    int? launchCount,
    int? settingsOpenCount,
    int? tipsShownCount,
    String? installAt,
    bool? eggAuthorNoteShown,
    List<String>? milestonesHit,
    List<String>? eggFound,
    List<String>? eggRevealed,
    bool? eggNightOwlSeen,
    bool? restRemindEnabled,
    int? restRemindMinutes,
    bool? pomodoroEnabled,
    int? pomodoroMinutes,
    Map<String, String>? appAliases,
    int? dailyGoalMinutes,
    bool? webAiDetectionEnabled,
    bool? companionEnabled,
    CompanionArtStyle? companionArtStyle,
    bool? petTrialEnabled,
    String? petMotionId,
    List<String>? petRoster,
  }) {
    return AppConfig(
      allowlist: allowlist ?? this.allowlist,
      excludelist: excludelist ?? this.excludelist,
      typingThresholdMs: typingThresholdMs ?? this.typingThresholdMs,
      awayThresholdMs: awayThresholdMs ?? this.awayThresholdMs,
      themeMode: themeMode ?? this.themeMode,
      skin: skin ?? this.skin,
      layout: layout ?? this.layout,
      windowBindings: windowBindings ?? this.windowBindings,
      autostartEnabled: autostartEnabled ?? this.autostartEnabled,
      hasCompletedOnboarding:
          hasCompletedOnboarding ?? this.hasCompletedOnboarding,
      silentStart: silentStart ?? this.silentStart,
      hideTrayIcon: hideTrayIcon ?? this.hideTrayIcon,
      tipRotationSec: tipRotationSec ?? this.tipRotationSec,
      lang: _normalizeLang(lang ?? this.lang),
      eggSelfViewShown: eggSelfViewShown ?? this.eggSelfViewShown,
      launchCount: launchCount ?? this.launchCount,
      settingsOpenCount: settingsOpenCount ?? this.settingsOpenCount,
      tipsShownCount: tipsShownCount ?? this.tipsShownCount,
      installAt: installAt ?? this.installAt,
      eggAuthorNoteShown: eggAuthorNoteShown ?? this.eggAuthorNoteShown,
      milestonesHit: milestonesHit ?? this.milestonesHit,
      eggFound: eggFound ?? this.eggFound,
      eggRevealed: eggRevealed ?? this.eggRevealed,
      eggNightOwlSeen: eggNightOwlSeen ?? this.eggNightOwlSeen,
      restRemindEnabled: restRemindEnabled ?? this.restRemindEnabled,
      restRemindMinutes: restRemindMinutes ?? this.restRemindMinutes,
      pomodoroEnabled: pomodoroEnabled ?? this.pomodoroEnabled,
      pomodoroMinutes: pomodoroMinutes ?? this.pomodoroMinutes,
      appAliases: appAliases ?? this.appAliases,
      dailyGoalMinutes: dailyGoalMinutes ?? this.dailyGoalMinutes,
      webAiDetectionEnabled:
          webAiDetectionEnabled ?? this.webAiDetectionEnabled,
      companionEnabled: companionEnabled ?? this.companionEnabled,
      companionArtStyle: companionArtStyle ?? this.companionArtStyle,
      petTrialEnabled: petTrialEnabled ?? this.petTrialEnabled,
      petMotionId: petMotionId ?? this.petMotionId,
      petRoster: petRoster ?? this.petRoster,
    );
  }

  /// 桌宠名册增删：问记娘（正主）永远保留、永远排第一，不允许移除。
  /// 添加时只接受已定义的角色，且不超过 [kPetMaxCount]。
  AppConfig withPet(String appKey, {required bool add}) {
    final next = <String>[...petRoster];
    if (add) {
      if (appKey == kCompanionHostId ||
          !kBuiltInAiApps.containsKey(appKey) ||
          next.contains(appKey) ||
          next.length >= kPetMaxCount) {
        return this;
      }
      next.add(appKey);
    } else {
      if (appKey == kCompanionHostId || !next.remove(appKey)) return this;
    }
    return copyWith(petRoster: List<String>.unmodifiable(next));
  }

  /// 增删绑定，返回新配置；不改动其它字段。
  AppConfig addWindowBinding(WindowBinding binding) {
    if (!binding.isValid) return this;
    // 入库前统一规范名字：exe 类型去 .exe 且转小写，避免当天记录里出现
    // 「Base」和「base」两行，重启后归一化又对不上。
    final appKey = normalizeAppKey(binding.appKey);
    if (appKey == null) return this;
    final normalized = binding.copyWith(
      appKey: appKey,
      pattern: binding.type == WindowBindingType.exe
          ? (normalizeAppKey(binding.pattern) ?? binding.pattern)
          : binding.pattern.trim(),
    );
    return copyWith(
      windowBindings: List<WindowBinding>.unmodifiable(
        <WindowBinding>[...windowBindings, normalized],
      ),
    );
  }

  AppConfig removeWindowBindingAt(int index) {
    if (index < 0 || index >= windowBindings.length) return this;
    final next = List<WindowBinding>.of(windowBindings)..removeAt(index);
    return copyWith(windowBindings: List<WindowBinding>.unmodifiable(next));
  }

  /// 自启关闭时连带关掉静默与隐藏托盘；两个开关不能孤立存在。
  AppConfig withAutostart(bool enabled) => copyWith(
        autostartEnabled: enabled,
        silentStart: enabled ? silentStart : false,
        hideTrayIcon: enabled && silentStart ? hideTrayIcon : false,
      );

  /// 静默依赖自启；关掉静默时隐藏托盘一并关掉。
  AppConfig withSilentStart(bool enabled) {
    final silent = enabled && autostartEnabled;
    return copyWith(silentStart: silent, hideTrayIcon: silent ? hideTrayIcon : false);
  }

  /// 隐藏托盘依赖静默与自启。
  AppConfig withHideTrayIcon(bool hidden) => copyWith(
        hideTrayIcon: hidden && silentStart && autostartEnabled,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'version': 2,
    'allowlist': allowlist.toList(growable: false),
    'excludelist': excludelist.toList(growable: false),
    'typingThresholdMs': typingThresholdMs,
    'awayThresholdMs': awayThresholdMs,
    'themeMode': themeMode.id,
    'skin': skin.id,
    'layout': layout.id,
    'windowBindings': windowBindings
        .map((binding) => binding.toJson())
        .toList(growable: false),
    'autostartEnabled': autostartEnabled,
    'hasCompletedOnboarding': hasCompletedOnboarding,
    'silentStart': silentStart,
    'hideTrayIcon': hideTrayIcon,
    'tipRotationSec': tipRotationSec,
    'lang': lang,
    'eggSelfViewShown': eggSelfViewShown,
    'launchCount': launchCount,
    'settingsOpenCount': settingsOpenCount,
    'tipsShownCount': tipsShownCount,
    'installAt': installAt,
    'eggAuthorNoteShown': eggAuthorNoteShown,
    'milestonesHit': milestonesHit.toList(growable: false),
    'eggFound': eggFound.toList(growable: false),
    'eggRevealed': eggRevealed.toList(growable: false),
    'eggNightOwlSeen': eggNightOwlSeen,
    'restRemindEnabled': restRemindEnabled,
    'restRemindMinutes': restRemindMinutes,
    'pomodoroEnabled': pomodoroEnabled,
    'pomodoroMinutes': pomodoroMinutes,
    'appAliases': appAliases,
    'dailyGoalMinutes': dailyGoalMinutes,
    'webAiDetectionEnabled': webAiDetectionEnabled,
    'companionEnabled': companionEnabled,
    'companionArtStyle': companionArtStyle.id,
    'petTrialEnabled': petTrialEnabled,
    'petMotionId': petMotionId,
    'petRoster': petRoster.toList(growable: false),
  };
}

/// 一个 tick 的归类，纯粹由时间戳与三个开关决定，不碰原生、不碰界面。
///
/// 规则顺序固定，先命中先返回：
/// 1. 暂停 -> none；
/// 2. 本程序前台 -> none；
/// 3. 不在白名单 -> none；
/// 4. nowMs - lastKeyDownMs <= 2000 -> input；
/// 5. nowMs - max(lastPointerActivityMs, lastKeyDownMs) <= 120000 -> wait；
/// 6. 否则 -> none（界面显示「已离开」）。
TickCategory classifyTick({
  required int nowMs,
  required int lastKeyDownMs,
  required int lastPointerActivityMs,
  required bool paused,
  required bool selfForeground,
  required bool inWhitelist,
  required int typingThresholdMs,
  required int awayThresholdMs,
  List<WindowBinding> windowBindings = const <WindowBinding>[],
  String? processKey,
  String? windowTitle,
  Set<String> excludedAppKeys = const <String>{},
}) {
  if (paused) return TickCategory.none;
  if (selfForeground) return TickCategory.none;
  final binding = matchWindowBinding(
    windowBindings,
    processKey: processKey,
    windowTitle: windowTitle,
  );
  final excluded =
      (processKey != null && excludedAppKeys.contains(processKey)) ||
      (binding != null && excludedAppKeys.contains(binding.appKey));
  if (excluded) return TickCategory.none;
  final tracked = binding != null || inWhitelist;
  if (!tracked) return TickCategory.none;
  if (nowMs - lastKeyDownMs <= typingThresholdMs) return TickCategory.input;

  // 键盘为主：键盘超过 2 分钟没有输入就是「已离开」，指针不能再把状态拉回
  // 等待。下面第二条是“键盘和指针都过期”，逻辑上被第一条覆盖，保留只为把
  // 规则写全。
  if (nowMs - lastKeyDownMs > awayThresholdMs) return TickCategory.none;
  final lastActivityMs = lastPointerActivityMs > lastKeyDownMs
      ? lastPointerActivityMs
      : lastKeyDownMs;
  if (nowMs - lastActivityMs > awayThresholdMs) return TickCategory.none;
  return TickCategory.wait;
}

/// 一个 1000ms 采样片段的归属：输入、等待，或不计。
///
/// 一个片段只会落进其中一个桶，不会同时进输入和等待。
enum TickCategory { input, wait, none }

/// 操作对象：任一非本程序的前台进程，供“加入名单 / 排除窗口”使用。
///
/// 不看白名单：任何窗口都能成为候选；窗口标题只在本程序拿到焦点的那一刻
/// 读一次，平时为 null。
class OperationTarget {
  const OperationTarget({
    required this.appKey,
    required this.processName,
    required this.pid,
    this.windowTitle,
  });

  /// 归一化后的 appKey，写名单时用它。
  final String appKey;

  /// 展示用进程名（小写 exe 基名，去掉 .exe）。
  final String processName;

  final int pid;

  /// 窗口标题；还没读到或读不到时为 null。
  final String? windowTitle;

  OperationTarget copyWith({String? windowTitle}) => OperationTarget(
    appKey: appKey,
    processName: processName,
    pid: pid,
    windowTitle: windowTitle ?? this.windowTitle,
  );
}

/// 界面每次重绘需要的全部数据。不可变，避免界面读到写了一半的记录。
class DashboardSnapshot {
  const DashboardSnapshot({
    required this.today,
    this.status = TrackingStatus.waiting,
    required this.selfForeground,
    this.currentAppName,
    this.target,
    this.note,
  });

  /// 批次 1 的静态占位数据。批次 3 起由 Recorder 每秒提供真实快照。
  factory DashboardSnapshot.preview() {
    const apps = <String, AppUsage>{
      'doubao': AppUsage(
        appKey: 'doubao',
        displayName: '豆包',
        processName: 'Doubao.exe',
        inputMillis: 1860000,
        waitMillis: 900000,
      ),
      'kimi': AppUsage(
        appKey: 'kimi',
        displayName: 'Kimi',
        processName: 'Kimi.exe',
        inputMillis: 660000,
        waitMillis: 660000,
      ),
      'qwenwork': AppUsage(
        appKey: 'qwenwork',
        displayName: '通义千问',
        processName: 'QwenWork.exe',
        inputMillis: 252000,
        waitMillis: 720000,
      ),
    };
    return DashboardSnapshot(
      today: DailyRecord(
        date: formatDateKey(DateTime.now()),
        inputMillis: 2772000,
        waitMillis: 2280000,
        apps: apps,
      ),
      selfForeground: false,
      currentAppName: null,
      target: null,
    );
  }

  final DailyRecord today;
  final TrackingStatus status;

  /// 前台是本程序自己：界面把状态位显示成「查看统计」，不产生任何统计。
  final bool selfForeground;

  /// 当前前台如果是 AI 应用，这里是它的显示名。
  final String? currentAppName;

  /// 最近一个非本程序的前台进程，按钮用；从未见过时为 null。
  final OperationTarget? target;

  /// 读取失败、托盘失败之类的提示。
  final String? note;

  DashboardSnapshot copyWith({
    DailyRecord? today,
    TrackingStatus? status,
    bool? selfForeground,
    String? currentAppName,
    OperationTarget? target,
    String? note,
  }) {
    return DashboardSnapshot(
      today: today ?? this.today,
      status: status ?? this.status,
      selfForeground: selfForeground ?? this.selfForeground,
      currentAppName: currentAppName ?? this.currentAppName,
      target: target ?? this.target,
      note: note ?? this.note,
    );
  }
}

// ---------------------------------------------------------------------------
// JSON 助手
// ---------------------------------------------------------------------------

/// 把 JSON 里的 24 小时数组读成定长 24 的不可变列表；字段缺失或类型不对时全 0。
List<int> _hourArray(Object? value) {
  final result = List<int>.filled(24, 0);
  if (value is List) {
    for (var i = 0; i < 24 && i < value.length; i++) {
      final item = value[i];
      if (item is int && item > 0) {
        result[i] = item;
      } else if (item is num && item > 0) {
        result[i] = item.toInt();
      }
    }
  }
  return List<int>.unmodifiable(result);
}

String _stringValue(Object? value, [String fallback = '']) {
  return value is String ? value : fallback;
}

/// appKey -> 自定义显示名。
Map<String, String> _aliasMap(Object? value) {
  final map = _stringKeyedMap(value);
  return map.map(
    (key, item) => MapEntry<String, String>(key, item is String ? item : ''),
  );
}

/// 彩蛋编号只接受 1~7 的字符串形式。
List<String> _eggIdList(Object? value) {
  if (value is! List) return const <String>[];
  return value
      .map((item) => item.toString())
      .where((item) {
        final id = int.tryParse(item);
        return id != null && id >= 1 && id <= 8;
      })
      .toList(growable: false);
}

/// lang 只接受三个合法值，其余一律回落 zhCN。
String _normalizeLang(Object? value) {
  if (value is String && (value == 'zhTW' || value == 'en')) return value;
  return 'zhCN';
}

int _clampInt(Object? value, int fallback, int min, int max) {
  final raw = value is int ? value : (value is num ? value.toInt() : null);
  if (raw == null) return fallback;
  if (raw < min) return min;
  if (raw > max) return max;
  return raw;
}

int _nonNegativeInt(Object? value) {
  if (value is int) return value < 0 ? 0 : value;
  if (value is num) {
    final rounded = value.toInt();
    return rounded < 0 ? 0 : rounded;
  }
  return 0;
}

Map<String, dynamic> _stringKeyedMap(Object? value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) {
    return value.map((key, item) => MapEntry(key.toString(), item));
  }
  return const <String, dynamic>{};
}

Set<String> _appKeySet(Object? value) {
  final result = <String>{};
  if (value is List) {
    for (final item in value) {
      // 别名也归一到 appKey，避免排除名单写的是别名却不生效。
      final key = appKeyForProcess(item.toString());
      if (key != null) result.add(key);
    }
  }
  return Set<String>.unmodifiable(result);
}

List<WindowBinding> _windowBindingList(Object? value) {
  if (value is! List) return const <WindowBinding>[];
  final result = <WindowBinding>[];
  for (final item in value) {
    if (item is! Map) continue;
    final binding = WindowBinding.fromJson(_stringKeyedMap(item));
    if (binding.isValid) result.add(binding);
  }
  return List<WindowBinding>.unmodifiable(result);
}
