// 应用内文案：所有用户可见文本只从这里取，lang 由 config.json 决定。
// 繁体遵循台湾地区用语（预设、档案、汇出、设定、外观、使用者），英文用 sentence case。

import 'package:flutter/widgets.dart' show BuildContext, InheritedWidget, Widget;

/// 界面语言。id 即 config.json 里 lang 的合法值。
enum AppLang { zhCN, zhTW, en }

extension AppLangId on AppLang {
  String get id => switch (this) {
        AppLang.zhCN => 'zhCN',
        AppLang.zhTW => 'zhTW',
        AppLang.en => 'en',
      };

  static AppLang fromId(Object? value) => switch (value) {
        'zhTW' => AppLang.zhTW,
        'en' => AppLang.en,
        _ => AppLang.zhCN,
      };
}

/// 把 config.lang 暴露给整棵 widget 树；父级 ListenableBuilder 在配置变化时重建。
class AppLangScope extends InheritedWidget {
  const AppLangScope({
    super.key,
    required this.lang,
    required super.child,
  });

  final String lang;

  static String of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppLangScope>()?.lang ?? 'zhCN';

  @override
  bool updateShouldNotify(AppLangScope oldWidget) => oldWidget.lang != lang;
}

/// 文案表：每个键按 [zhCN, zhTW, en] 顺序排列。
class Strings {
  Strings(this.lang);

  factory Strings.fromId(String id) => Strings(AppLangId.fromId(id));

  static Strings of(BuildContext context) => Strings.fromId(AppLangScope.of(context));

  final AppLang lang;

  static const Map<String, List<String>> _messages = <String, List<String>>{
    'windowTitle': <String>['问记', '問記', 'wenji'],
    'statusTyping': <String>['输入中', '輸入中', 'Typing'],
    'statusWaiting': <String>['等待中', '等待中', 'Waiting'],
    'statusAway': <String>['已离开', '已離開', 'Away'],
    'statusPaused': <String>['已暂停', '已暫停', 'Paused'],
    'statusOutOfScope': <String>['不计时', '不計時', 'Not tracked'],
    'hintTyping': <String>['正在 AI 应用中输入，自动记录输入时长。', '正在 AI 應用程式中輸入，自動記錄輸入時長。', 'Typing in an AI app; input time is recorded automatically.'],
    'hintWaiting': <String>['等待 AI 回复，或切换到 AI 应用开始输入。', '等待 AI 回覆，或切換到 AI 應用程式開始輸入。', 'Waiting for an AI reply, or switch to an AI app to start typing.'],
    'hintAway': <String>['超过离开阈值没有按键，暂时停止计时。', '超過離開閾值沒有按鍵，暫時停止計時。', 'No key presses past the away threshold; tracking is paused.'],
    'hintPaused': <String>['记录已暂停，点击右上角“继续”恢复计时。', '記錄已暫停，點選右上角「繼續」恢復計時。', 'Tracking is paused. Tap Resume at the top right to continue.'],
    'hintOutOfScope': <String>['当前窗口不在统计范围，切到 AI 应用才会开始计时。', '目前視窗不在統計範圍，切到 AI 應用程式才會開始計時。', 'The current window is out of scope. Switch to an AI app to start tracking.'],
    'selfViewLabel': <String>['查看统计', '檢視統計', 'View stats'],
    'selfForegroundDetail': <String>['本程序在前台', '本程式在前台', 'wenji in front'],
    'selfForegroundHint': <String>['本程序在前台，不会计入统计。', '本程式在前台，不會計入統計。', 'wenji is in front and is not counted.'],
    'noAiDetected': <String>['未检测到 AI 应用', '未偵測到 AI 應用程式', 'No AI app detected'],
    'currentAppPrefix': <String>['当前：', '目前：', 'Current: '],
    'rangeToday': <String>['今日', '今日', 'Today'],
    'rangeWeek': <String>['本周', '本週', 'This week'],
    'rangeMonth': <String>['本月', '本月', 'This month'],
    'inputDuration': <String>['输入时长', '輸入時長', 'Input time'],
    'waitDuration': <String>['等待时长', '等待時長', 'Wait time'],
    'shareOfTotal': <String>['占比 ', '占比 ', 'Share: '],
    'distributionTitle': <String>['时段分布', '時段分佈', 'Time distribution'],
    'distributionHourly': <String>['按小时 · 分钟', '按小時 · 分鐘', 'By hour · minutes'],
    'distributionDaily': <String>['按天 · 分钟', '按天 · 分鐘', 'By day · minutes'],
    'legendInput': <String>['输入', '輸入', 'Input'],
    'legendWait': <String>['等待', '等待', 'Wait'],
    'appListTitle': <String>['分项列表', '項目清單', 'App breakdown'],
    'appListEmpty': <String>['还没有累加任何时长，切到 AI 应用并开始输入即可。', '還沒有累計任何時長，切到 AI 應用程式並開始輸入即可。', 'No time recorded yet. Switch to an AI app and start typing.'],
    'currentStatusTitle': <String>['当前状态', '目前狀態', 'Current status'],
    'usageTipsTitle': <String>['使用小贴士', '使用小提示', 'Usage tips'],
    'usageTipsAll': <String>['全部', '全部', 'All'],
    'allTipsTitle': <String>['全部使用小贴士', '全部使用小提示', 'All usage tips'],
    'bannerInput': <String>['今日输入  ', '今日輸入  ', 'Input today  '],
    'bannerWait': <String>['今日等待  ', '今日等待  ', 'Wait today  '],
    'bannerTotal': <String>['今日合计  ', '今日合計  ', 'Total today  '],
    'csvTooltip': <String>['导出 CSV（最近 90 天）', '匯出 CSV（最近 90 天）', 'Export CSV (last 90 days)'],
    'csvFailed': <String>['导出失败：没有可用的数据目录', '匯出失敗：沒有可用的資料目錄', 'Export failed: no data directory available'],
    'pauseButton': <String>['暂停', '暫停', 'Pause'],
    'resumeButton': <String>['继续', '繼續', 'Resume'],
    'pauseTooltip': <String>['暂停记录', '暫停記錄', 'Pause tracking'],
    'resumeTooltip': <String>['继续记录', '繼續記錄', 'Resume tracking'],
    'languageTitle': <String>['语言', '語言', 'Language'],
    'settingAutostart': <String>['开机自启', '開機自啟', 'Start at login'],
    'settingSilentStart': <String>['静默启动', '靜默啟動', 'Silent start'],
    'settingHideTrayIcon': <String>['隐藏托盘图标', '隱藏托盤圖示', 'Hide tray icon'],
    'settingTipRotation': <String>['轮播间隔', '輪播間隔', 'Tip interval'],
    'settingWindowBinding': <String>['窗口绑定', '視窗綁定', 'Window bindings'],
    'settingViewGuide': <String>['查看使用指引', '查看使用指引', 'View guide'],
    'settingUninstall': <String>['卸载问记', '解除安裝問記', 'Uninstall wenji'],
    'settingExit': <String>['退出问记', '結束問記', 'Quit wenji'],
    'settingAbout': <String>['关于', '關於', 'About'],
    'settingStartupSection': <String>['启动', '啟動', 'Startup'],
    'settingAppearanceSection': <String>['外观', '外觀', 'Appearance'],
    'settingPrivacySection': <String>['隐私与设置', '隱私與設定', 'Privacy and settings'],
    'optionSystemTheme': <String>['跟随系统', '跟隨系統', 'System'],
    'optionLightTheme': <String>['浅色', '淺色', 'Light'],
    'optionDarkTheme': <String>['深色', '深色', 'Dark'],
    'settingTypingThreshold': <String>['打字判定', '打字判定', 'Typing threshold'],
    'settingAwayThreshold': <String>['离开判定', '離開判定', 'Away threshold'],
    'hintTypingThreshold': <String>['键盘停止多久后不再算“输入”，500~5000ms', '鍵盤停止多久後不再算「輸入」，500~5000ms', 'How long after key presses stop before input ends, 500–5000 ms'],
    'hintAwayThreshold': <String>['超过多久没按键判为“已离开”，30~600 秒', '超過多久沒按鍵判為「已離開」，30~600 秒', 'How long without key presses before away, 30–600 s'],
    'hintTipRotation': <String>['贴士卡片每隔多久换一条，3~60 秒', '提示卡片每隔多久換一則，3~60 秒', 'How often tips rotate, 3–60 s'],
    'hideTrayHint': <String>['隐藏后可通过桌面快捷方式或开始菜单重新打开主窗口。', '隱藏後可透過桌面捷徑或開始功能表重新開啟主視窗。', 'Once hidden, reopen the main window from the desktop shortcut or Start menu.'],
    'silentAutostartHint': <String>['静默启动需先开启开机自启；关闭自启会自动关闭静默与隐藏托盘。', '靜默啟動需先開啟開機自啟；關閉自啟會自動關閉靜默與隱藏托盤。', 'Silent start requires start at login; turning that off also disables silent start and the hidden tray.'],
    'hideTrayReopenHint': <String>['隐藏托盘后再次运行程序，即可显示主窗口并恢复托盘图标。', '隱藏托盤後再次執行程式，即可顯示主視窗並還原托盤圖示。', 'After hiding the tray, run wenji again to show the main window and restore the tray icon.'],
    'privacyOnlyAppName': <String>['只按软件名识别，不读取聊天内容，全部数据存在本机。', '只按軟體名稱識別，不讀取聊天內容，全部資料存在本機。', 'Only app names are used; chat content is never read and all data stays local.'],
    'privacyBindingTitle': <String>['仅在你主动绑定窗口时读取标题，标题不会写入日志或记录文件。', '僅在你主動綁定視窗時讀取標題，標題不會寫入日誌或記錄檔。', 'Window titles are read only when you bind a window and are never written to logs or records.'],
    'privacyAvatarHint': <String>['形象图可选：把 typing/waiting/away/paused/idle.png 放进数据目录的 avatars 文件夹即可。', '形象圖可選：把 typing/waiting/away/paused/idle.png 放進資料目錄的 avatars 資料夾即可。', 'Optional avatars: place typing/waiting/away/paused/idle.png in the avatars folder of the data directory.'],
    'trayCloseHint': <String>['关闭窗口后仍在托盘运行；左键点击托盘看今日速览。', '關閉視窗後仍在托盤執行；左鍵點擊托盤看今日速覽。', 'Closing the window keeps wenji in the tray; left-click the tray icon for today at a glance.'],
    'guideTitle1': <String>['欢迎使用问记', '歡迎使用問記', 'Welcome to wenji'],
    'guideTitle2': <String>['时长怎么算', '時長怎麼算', 'How time is counted'],
    'guideTitle3': <String>['五种状态', '五種狀態', 'Five statuses'],
    'guideTitle4': <String>['你能用到什么', '你能用到什麼', 'What you can do'],
    'guideTitle5': <String>['准备开始', '準備開始', 'Ready to start'],
    'guideBody1': <String>['问记只统计你在 AI 应用中的输入与等待时长。它不读取、不保存你输入的任何内容，所有记录都留在你的电脑上。', '問記只統計你在 AI 應用程式中的輸入與等待時長。它不讀取、不儲存你輸入的任何內容，所有記錄都留在你的電腦上。', 'wenji only counts input and wait time in AI apps. It never reads or saves what you type; all records stay on your computer.'],
    'guideBody2': <String>['键盘按下后 2 秒内算「输入中」；超过 2 分钟没有任何按键算「已离开」，计时自动暂停。两个判定阈值都可以在设置里调整。', '鍵盤按下後 2 秒內算「輸入中」；超過 2 分鐘沒有任何按鍵算「已離開」，計時自動暫停。兩個判定閾值都可以在設定裡調整。', 'A key press counts as typing for 2 seconds; no key presses for 2 minutes means away and tracking pauses. Both thresholds can be changed in settings.'],
    'guideBody3': <String>['输入中：正在 AI 应用中打字。\n等待中：已输入，正在等 AI 回复。\n已离开：太久没有按键。\n已暂停：你手动暂停了记录。\n不计时：当前窗口不在统计范围。', '輸入中：正在 AI 應用程式中打字。\n等待中：已輸入，正在等 AI 回覆。\n已離開：太久沒有按鍵。\n已暫停：你手動暫停了記錄。\n不計時：目前視窗不在統計範圍。', 'Typing: typing in an AI app.\nWaiting: waiting for an AI reply.\nAway: no key presses for a while.\nPaused: you paused tracking.\nNot tracked: the current window is out of scope.'],
    'guideBody4': <String>['托盘左键看今日速览；导出最近 90 天的 CSV；查看时段分布图；切换今日、本周、本月；把任意窗口绑定到统计；按需开启开机自启。', '托盤左鍵看今日速覽；匯出最近 90 天的 CSV；查看時段分佈圖；切換今日、本週、本月；把任意視窗綁定到統計；按需開啟開機自啟。', 'Left-click the tray for today at a glance; export a CSV of the last 90 days; view the time distribution; switch between today, this week and this month; bind any window; and enable start at login if you like.'],
    'guideBody5': <String>['默认不开启开机自启。你可以随时在设置里改。你的输入内容永远不会被记录或上传。', '預設不開啟開機自啟。你可以隨時在設定裡改。你的輸入內容永遠不會被記錄或上傳。', 'Start at login is off by default. You can change it any time in settings. What you type is never recorded or uploaded.'],
    'guideSkip': <String>['跳过', '略過', 'Skip'],
    'guidePrevious': <String>['上一步', '上一步', 'Back'],
    'guideNext': <String>['下一步', '下一步', 'Next'],
    'guideStart': <String>['开始使用', '開始使用', 'Get started'],
    'guideDeveloperNote': <String>['本软件由 DrCheng114 独立开发，作者为在读本科生，非计算机专业，全部代码借助 AI 辅助完成。\n项目完全开源，采用 MIT 许可证。你可以自由修改源码，并以自己的名义发布自制版本，无需征得作者同意。', '本軟體由 DrCheng114 獨立開發，作者為在學大學生，非資訊相關科系，全部程式碼借助 AI 輔助完成。\n專案完全開源，採用 MIT 授權。你可以自由修改原始碼，並以自己的名義發布自製版本，無需徵得作者同意。', 'This app is independently developed by DrCheng114, an undergraduate student outside computer science, with AI assistance for all code.\nThe project is open source under the MIT License. You may modify the source and release your own build under your own name without asking permission.'],
    'guidePrivacyNote': <String>['隐私说明：只按软件名识别窗口，不读取输入内容；标题仅在主动绑定时读取，且不会写入日志或记录文件。', '隱私說明：只按軟體名稱識別視窗，不讀取輸入內容；標題僅在主動綁定時讀取，且不會寫入日誌或記錄檔。', 'Privacy: windows are identified by app name only and input content is never read. Titles are read only when you bind a window and are never written to logs or records.'],
    'uninstallDialogTitle': <String>['卸载问记', '解除安裝問記', 'Uninstall wenji'],
    'uninstallDialogContent': <String>['确认后先保存当前数据，再启动卸载程序。卸载由安装程序完成，本程序不会自行删除任何文件。', '確認後先儲存目前資料，再啟動解除安裝程式。解除安裝由安裝程式完成，本程式不會自行刪除任何檔案。', 'Your current data is saved before the uninstaller starts. The installer performs the uninstall; wenji never deletes files by itself.'],
    'uninstallCancel': <String>['取消', '取消', 'Cancel'],
    'uninstallConfirm': <String>['确认卸载', '確認解除安裝', 'Uninstall'],
    'uninstallLaunchFailed': <String>['无法启动卸载程序，请手动运行 $base 下的卸载器。', '無法啟動解除安裝程式，請手動執行 $base 下的解除安裝程式。', 'Could not start the uninstaller. Please run the uninstaller under $base manually.'],
    'uninstallerMissing': <String>['未找到卸载程序，按钮不可用。', '找不到解除安裝程式，按鈕無法使用。', 'Uninstaller not found; the button is disabled.'],
    'aboutLicense': <String>['MIT License · 开源可修改', 'MIT 授權 · 開源可修改', 'MIT License · open source and modifiable'],
    'trayErrorBanner': <String>['托盘初始化失败：关闭窗口将直接退出程序。', '托盤初始化失敗：關閉視窗將直接結束程式。', 'Tray initialization failed: closing the window will quit the app.'],
    'dateFormat': <String>['M月d日 · 周EEE', 'M月d日 · 週EEE', 'EEE, MMM d'],
    'weekdayMon': <String>['一', '一', 'Mon'],
    'weekdayTue': <String>['二', '二', 'Tue'],
    'weekdayWed': <String>['三', '三', 'Wed'],
    'weekdayThu': <String>['四', '四', 'Thu'],
    'weekdayFri': <String>['五', '五', 'Fri'],
    'weekdaySat': <String>['六', '六', 'Sat'],
    'weekdaySun': <String>['日', '日', 'Sun'],
    'settingAddToAllow': <String>['加入名单', '加入名單', 'Add to allowlist'],
    'settingExclude': <String>['排除窗口', '排除視窗', 'Exclude window'],
    'settingUnexclude': <String>['取消排除', '取消排除', 'Remove exclusion'],
    'allowedSnack': <String>['已加入 ', '已加入 ', 'Added '],
    'excludedSnack': <String>['已排除 ', '已排除 ', 'Excluded '],
    'unexcludedSnack': <String>['已取消排除 ', '已取消排除 ', 'Exclusion removed for '],
    'builtInAppsHint': <String>['内置识别 ', '內建識別 ', 'Built-in apps: '],
  };

  String _t(String key) => _messages[key]![lang.index];

  String get windowTitle => _t('windowTitle');
  String get statusTyping => _t('statusTyping');
  String get statusWaiting => _t('statusWaiting');
  String get statusAway => _t('statusAway');
  String get statusPaused => _t('statusPaused');
  String get statusOutOfScope => _t('statusOutOfScope');
  String get hintTyping => _t('hintTyping');
  String get hintWaiting => _t('hintWaiting');
  String get hintAway => _t('hintAway');
  String get hintPaused => _t('hintPaused');
  String get hintOutOfScope => _t('hintOutOfScope');
  String get selfViewLabel => _t('selfViewLabel');
  String get selfForegroundDetail => _t('selfForegroundDetail');
  String get selfForegroundHint => _t('selfForegroundHint');
  String get noAiDetected => _t('noAiDetected');
  String get currentAppPrefix => _t('currentAppPrefix');
  String get rangeToday => _t('rangeToday');
  String get rangeWeek => _t('rangeWeek');
  String get rangeMonth => _t('rangeMonth');
  String get inputDuration => _t('inputDuration');
  String get waitDuration => _t('waitDuration');
  String get shareOfTotal => _t('shareOfTotal');
  String get distributionTitle => _t('distributionTitle');
  String get distributionHourly => _t('distributionHourly');
  String get distributionDaily => _t('distributionDaily');
  String get legendInput => _t('legendInput');
  String get legendWait => _t('legendWait');
  String get appListTitle => _t('appListTitle');
  String get appListEmpty => _t('appListEmpty');
  String get currentStatusTitle => _t('currentStatusTitle');
  String get usageTipsTitle => _t('usageTipsTitle');
  String get usageTipsAll => _t('usageTipsAll');
  String get allTipsTitle => _t('allTipsTitle');
  String get bannerInput => _t('bannerInput');
  String get bannerWait => _t('bannerWait');
  String get bannerTotal => _t('bannerTotal');
  String get csvTooltip => _t('csvTooltip');
  String get csvFailed => _t('csvFailed');
  String get pauseButton => _t('pauseButton');
  String get resumeButton => _t('resumeButton');
  String get pauseTooltip => _t('pauseTooltip');
  String get resumeTooltip => _t('resumeTooltip');
  String get languageTitle => _t('languageTitle');
  String get settingAutostart => _t('settingAutostart');
  String get settingSilentStart => _t('settingSilentStart');
  String get settingHideTrayIcon => _t('settingHideTrayIcon');
  String get settingTipRotation => _t('settingTipRotation');
  String get settingWindowBinding => _t('settingWindowBinding');
  String get settingViewGuide => _t('settingViewGuide');
  String get settingUninstall => _t('settingUninstall');
  String get settingExit => _t('settingExit');
  String get settingAbout => _t('settingAbout');
  String get settingStartupSection => _t('settingStartupSection');
  String get settingAppearanceSection => _t('settingAppearanceSection');
  String get settingPrivacySection => _t('settingPrivacySection');
  String get optionSystemTheme => _t('optionSystemTheme');
  String get optionLightTheme => _t('optionLightTheme');
  String get optionDarkTheme => _t('optionDarkTheme');
  String get settingTypingThreshold => _t('settingTypingThreshold');
  String get settingAwayThreshold => _t('settingAwayThreshold');
  String get hintTypingThreshold => _t('hintTypingThreshold');
  String get hintAwayThreshold => _t('hintAwayThreshold');
  String get hintTipRotation => _t('hintTipRotation');
  String get hideTrayHint => _t('hideTrayHint');
  String get silentAutostartHint => _t('silentAutostartHint');
  String get hideTrayReopenHint => _t('hideTrayReopenHint');
  String get privacyOnlyAppName => _t('privacyOnlyAppName');
  String get privacyBindingTitle => _t('privacyBindingTitle');
  String get privacyAvatarHint => _t('privacyAvatarHint');
  String get trayCloseHint => _t('trayCloseHint');
  String get guideTitle1 => _t('guideTitle1');
  String get guideTitle2 => _t('guideTitle2');
  String get guideTitle3 => _t('guideTitle3');
  String get guideTitle4 => _t('guideTitle4');
  String get guideTitle5 => _t('guideTitle5');
  String get guideBody1 => _t('guideBody1');
  String get guideBody2 => _t('guideBody2');
  String get guideBody3 => _t('guideBody3');
  String get guideBody4 => _t('guideBody4');
  String get guideBody5 => _t('guideBody5');
  String get guideSkip => _t('guideSkip');
  String get guidePrevious => _t('guidePrevious');
  String get guideNext => _t('guideNext');
  String get guideStart => _t('guideStart');
  String get guideDeveloperNote => _t('guideDeveloperNote');
  String get guidePrivacyNote => _t('guidePrivacyNote');
  String get uninstallDialogTitle => _t('uninstallDialogTitle');
  String get uninstallDialogContent => _t('uninstallDialogContent');
  String get uninstallCancel => _t('uninstallCancel');
  String get uninstallConfirm => _t('uninstallConfirm');
  String get uninstallLaunchFailed => _t('uninstallLaunchFailed');
  String get uninstallerMissing => _t('uninstallerMissing');
  String get aboutLicense => _t('aboutLicense');
  String get trayErrorBanner => _t('trayErrorBanner');
  String get dateFormat => _t('dateFormat');
  String get weekdayMon => _t('weekdayMon');
  String get weekdayTue => _t('weekdayTue');
  String get weekdayWed => _t('weekdayWed');
  String get weekdayThu => _t('weekdayThu');
  String get weekdayFri => _t('weekdayFri');
  String get weekdaySat => _t('weekdaySat');
  String get weekdaySun => _t('weekdaySun');
  String get settingAddToAllow => _t('settingAddToAllow');
  String get settingExclude => _t('settingExclude');
  String get settingUnexclude => _t('settingUnexclude');
  String get allowedSnack => _t('allowedSnack');
  String get excludedSnack => _t('excludedSnack');
  String get unexcludedSnack => _t('unexcludedSnack');
  String get builtInAppsHint => _t('builtInAppsHint');

  /// 三选一分段控件的固定展示顺序：简体 / 繁體 / English。
  static const List<(AppLang, String)> languageOptions = <(AppLang, String)>[
    (AppLang.zhCN, '语言'),
    (AppLang.zhTW, '語言'),
    (AppLang.en, 'Language'),
  ];

  String rangeLabel(String rangeId) => switch (rangeId) {
        'week' => rangeWeek,
        'month' => rangeMonth,
        _ => rangeToday,
      };

  String statusLabel(String statusId) => switch (statusId) {
        'waiting' => statusWaiting,
        'away' => statusAway,
        'paused' => statusPaused,
        'outOfScope' => statusOutOfScope,
        _ => statusTyping,
      };

  String statusHint(String statusId) => switch (statusId) {
        'waiting' => hintWaiting,
        'away' => hintAway,
        'paused' => hintPaused,
        'outOfScope' => hintOutOfScope,
        _ => hintTyping,
      };

  String themeLabel(String themeId) => switch (themeId) {
        'light' => optionLightTheme,
        'dark' => optionDarkTheme,
        _ => optionSystemTheme,
      };

  String weekdayLabel(int weekday) => switch (weekday) {
        1 => weekdayMon,
        2 => weekdayTue,
        3 => weekdayWed,
        4 => weekdayThu,
        5 => weekdayFri,
        6 => weekdaySat,
        _ => weekdaySun,
      };

  String overviewTitle(String rangeId) => '${rangeLabel(rangeId)}${lang == AppLang.en ? ' overview' : '概览'}';

  String appUsageLine(String input, String wait) =>
      lang == AppLang.en ? 'Input $input · Wait $wait' : '输入 $input · 等待 $wait';

  String exportSuccess(String path) =>
      lang == AppLang.en ? 'Exported: $path' : '已导出：$path';

  String versionLabel(String version) =>
      lang == AppLang.en ? 'wenji v$version' : '问记 v$version';

  String authorLabel(String author) =>
      lang == AppLang.en ? 'By $author' : '作者 $author';

  String builtInAppsLine(int count, String names) => '$builtInAppsHint$count：$names';

  String pageCounter(int page) => '${page + 1}/5';

  String guideTitle(int page) => switch (page) {
        0 => guideTitle1,
        1 => guideTitle2,
        2 => guideTitle3,
        3 => guideTitle4,
        _ => guideTitle5,
      };

  String guideBody(int page) => switch (page) {
        0 => guideBody1,
        1 => guideBody2,
        2 => guideBody3,
        3 => guideBody4,
        _ => guideBody5,
      };

  /// 日期格式按语言选择：中文本地格式 / 英文星期在前。
  String formatDate(DateTime date) {
    final weekday = weekdayLabel(date.weekday);
    return switch (lang) {
      AppLang.zhCN => '${date.month}月${date.day}日 · 周$weekday',
      AppLang.zhTW => '${date.month}月${date.day}日 · 週$weekday',
      AppLang.en => '$weekday, ${_enMonth(date.month)} ${date.day}',
    };
  }

  static String _enMonth(int month) => const <String>[
        'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
        'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
      ][month - 1];
}
