// 应用内文案：所有用户可见文本只从这里取，lang 由 config.json 决定。
// 繁体遵循台湾地区用语（预设、档案、汇出、设定、外观、使用者），英文用 sentence case。

import 'package:flutter/widgets.dart' show BuildContext, InheritedWidget;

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
    'tipsEmpty': <String>['暂无小贴士', '暫無小提示', 'No tips available'],
    'tipsTagGeneric': <String>['通用', '通用', 'General'],
    'tipsNoAppYet': <String>['还没有记录到 AI 应用。用过一段时间后，这里会按应用列出对应贴士。', '還沒有記錄到 AI 應用程式。用過一段時間後，這裡會按應用程式列出對應提示。', 'No AI app recorded yet. Once you have used one for a while, its tips will show up here by app.'],
    'crashTitle': <String>['出现问题了', '發生問題了', 'Something went wrong'],
    'crashExport': <String>['导出错误报告', '匯出錯誤報告', 'Export report'],
    'crashExported': <String>['已导出，点击可再次定位', '已匯出，點擊可再次定位', 'Exported, tap to locate again'],
    'crashRestart': <String>['重启问记', '重新啟動問記', 'Restart wenji'],
    'crashLater': <String>['下次再说', '下次再說', 'Maybe later'],
    'crashVersionLabel': <String>['版本', '版本', 'Version'],
    'crashTimeLabel': <String>['发生时间', '發生時間', 'Time'],
    'crashReportPathLabel': <String>['报告路径', '報告路徑', 'Report path'],
    'crashHealthTitle': <String>['启动自检未通过', '啟動自我檢查未通過', 'Startup self-check failed'],
    'crashClearSuppression': <String>['清除错误抑制记录', '清除錯誤抑制記錄', 'Clear error suppression'],
    'crashSuppressionCleared': <String>['已清除', '已清除', 'Cleared'],
    'crashSimulatedError': <String>['模拟错误（手动验证报告界面）', '模擬錯誤（手動驗證報告介面）', 'Simulated error (manual report UI check)'],
    'crashSummaryLabel': <String>['摘要', '摘要', 'Summary'],
    'crashTypeLabel': <String>['异常类型', '異常類型', 'Exception type'],
    'selfCheck': <String>['运行自检', '執行自我檢查', 'Run self-check'],
    'selfCheckResult': <String>['自检结果', '自我檢查結果', 'Self-check result'],
    'exportDiagnostic': <String>['导出诊断报告', '匯出診斷報告', 'Export diagnostic report'],
    'close': <String>['关闭', '關閉', 'Close'],
    'checkDirs': <String>['目录可写', '目錄可寫', 'Directories writable'],
    'checkConfig': <String>['config 可解析', 'config 可解析', 'config parseable'],
    'checkLock': <String>['app.lock 可写', 'app.lock 可寫', 'app.lock writable'],
    'checkTray': <String>['托盘可用', '托盤可用', 'Tray available'],
    'eggSelfViewTitle': <String>['问记的自我记录', '問記的自我記錄', "Wenji's self record"],
    'eggAuthorNoteTitle': <String>['写在一万行之后', '寫在一萬行之後', 'After ten thousand lines'],
    'eggAuthorNoteLink': <String>['作者留言', '作者留言', "Author's note"],
    'eggAuthorNoteBody': <String>[
      '最初只是想给自己一个清楚的计时：在 AI 应用里输入了多久，等了多久。只按软件名识别，是因为聊天内容属于使用者，不该被读，也不该被存。选 MIT，是希望有人愿意接手，把它改成更适合自己工作流的样子。',
      '最初只是想給自己一個清楚的計時：在 AI 應用程式裡輸入了多久，等了多久。只按軟體名稱識別，是因為聊天內容屬於使用者，不該被讀，也不該被存。選 MIT，是希望有人願意接手，把它改成更適合自己工作流程的樣子。',
      'It began as a simple timer for myself: how long I typed in an AI app and how long I waited. Only app names are read, because chat content belongs to the user and should neither be read nor stored. MIT was chosen so anyone can take it and shape it into a better fit for their own workflow.',
    ],
    'milestone100': <String>[
      '累计输入满 100 小时。问记记得这些安静的时间。',
      '累計輸入滿 100 小時。問記記得這些安靜的時間。',
      '100 hours of input recorded. Wenji remembers the quiet hours.',
    ],
    'milestone500': <String>[
      '累计输入满 500 小时。你还在，问记也还在。',
      '累計輸入滿 500 小時。你還在，問記也還在。',
      '500 hours of input recorded. You are still here, and so is Wenji.',
    ],
    'milestone1000': <String>[
      '累计输入满 1000 小时。这些时间都留在你自己的机器上。',
      '累計輸入滿 1000 小時。這些時間都留在你自己的機器上。',
      '1000 hours of input recorded. All of it stayed on your own machine.',
    ],
    'eggDataTitle': <String>['数据在哪里', '資料在哪裡', 'Where the data lives'],
    'eggDataStorage': <String>[
      '存储位置：records 存每日计时，logs 存运行日志，avatars 存可选形象图，config.json 存偏好与彩蛋记录。',
      '儲存位置：records 存每日計時，logs 存執行日誌，avatars 存可選形象圖，config.json 存偏好與彩蛋記錄。',
      'Storage: records holds daily timings, logs holds runtime logs, avatars holds optional images, config.json holds preferences and egg records.',
    ],
    'eggDataRead': <String>[
      '读取范围：进程名与窗口类名始终只读；窗口标题仅在绑定窗口或浏览器窗口时读取，且从不落盘。',
      '讀取範圍：行程名稱與視窗類別名稱始終唯讀；視窗標題僅在綁定視窗或瀏覽器視窗時讀取，且從不落盤。',
      'Scope: process names and window classes are read-only. Window titles are read only for bound windows or browsers, and are never saved.',
    ],
    'eggDataNetwork': <String>[
      '网络行为：除检查更新外不发起请求，不统计不上报。',
      '網路行為：除檢查更新外不發出請求，不統計不上報。',
      'Network: no requests except update checks; nothing is counted or uploaded.',
    ],
    'eggDataDelete': <String>[
      '删除方式：卸载或手动删目录，同一批文件。',
      '刪除方式：解除安裝或手動刪目錄，同一批檔案。',
      'Deletion: uninstall or delete the folder manually; it is the same set of files.',
    ],
    'eggDataOpenDir': <String>['打开数据目录', '開啟資料目錄', 'Open data folder'],
    'eggGeoTitle': <String>['问记的地理视角', '問記的地理視角', "Wenji's geographic view"],
    'eggGeoNote': <String>[
      '换算：每秒 360/86400 度经度，1 小时 = 15 度；起点 114.53°E、35.76°N；公里 = 经度差 × 111.32 × cos(35.76°)。',
      '換算：每秒 360/86400 度經度，1 小時 = 15 度；起點 114.53°E、35.76°N；公里 = 經度差 × 111.32 × cos(35.76°)。',
      'Conversion: 360/86400 degrees of longitude per second, 1 hour = 15 degrees; origin 114.53E, 35.76N; km = degrees x 111.32 x cos(35.76).',
    ],
    'eggTimelineTitle': <String>['一万行之前', '一萬行之前', 'Before ten thousand lines'],
    'eggTimelineNote': <String>[
      '以下为仓库真实提交，未收录的版本无对应记录',
      '以下為倉庫真實提交，未收錄的版本無對應記錄',
      'These are real commits from the repository; versions not listed have no matching record',
    ],
    'eggPanelTitle': <String>['彩蛋', '彩蛋', 'Easter eggs'],
    'eggPanelFound': <String>['独立发现', '獨立發現', 'Found independently'],
    'eggPanelRevealed': <String>['提示后触发', '提示後觸發', 'Found after a hint'],
    'eggPanelKnown': <String>['已知晓未触发', '已知曉未觸發', 'Known but not triggered'],
    'eggPanelUnknown': <String>['未发现', '未發現', 'Undiscovered'],
    'eggPanelReset': <String>['重置记录', '重置記錄', 'Reset records'],
    'eggPanelClose': <String>['关闭', '關閉', 'Close'],
    'eggPanelResetConfirm': <String>[
      '确认清空彩蛋记录？',
      '確認清空彩蛋記錄？',
      'Clear all egg records?'
    ],
    'eggName1': <String>['自我记录', '自我記錄', 'Self record'],
    'eggName2': <String>['作者留言', '作者留言', "Author's note"],
    'eggName3': <String>['深夜提醒', '深夜提醒', 'Late-night reminder'],
    'eggName4': <String>['里程碑', '里程碑', 'Milestone'],
    'eggName5': <String>['数据主权', '資料主權', 'Data sovereignty'],
    'eggName6': <String>['地理视角', '地理視角', 'Geographic view'],
    'eggName7': <String>['开源纪念', '開源紀念', 'Open-source memorial'],
    'eggHint1': <String>['长按今日概览标题 2 秒', '長按今日概覽標題 2 秒', 'Long-press the Today title for 2s'],
    'eggHint2': <String>['连点作者名 5 次', '連點作者名 5 次', 'Tap the author name 5 times'],
    'eggHint3': <String>['23~4 点打开关于区', '23~4 點開啟關於區', 'Open About between 11pm and 4am'],
    'eggHint4': <String>['累计输入跨过 100/500/1000 小时', '累計輸入跨過 100/500/1000 小時', 'Input crosses 100/500/1000 hours'],
    'eggHint5': <String>['连点隐私说明 7 次', '連點隱私說明 7 次', 'Tap the privacy note 7 times'],
    'eggHint6': <String>['连点顶部问记标题 5 次', '連點頂部問記標題 5 次', 'Tap the top Wenji title 5 times'],
    'eggHint7': <String>['连点 MIT License 7 次', '連點 MIT License 7 次', 'Tap MIT License 7 times'],
    'exportData': <String>['导出数据', '匯出資料', 'Export data'],
    'exportCsvItem': <String>['导出 CSV', '匯出 CSV', 'Export CSV'],
    'copyWeekly': <String>['复制周报到剪贴板', '複製週報到剪貼簿', 'Copy weekly report to clipboard'],
    'weeklyCopied': <String>['已复制', '已複製', 'Copied'],
    'backupData': <String>['备份数据', '備份資料', 'Back up data'],
    'restoreData': <String>['从备份恢复', '從備份恢復', 'Restore from backup'],
    'restoreOldPrompt': <String>['备份版本较旧（{version}），仍要恢复吗', '備份版本較舊（{version}），仍要恢復嗎', 'The backup version ({version}) is older. Restore anyway?'],
    'restoreNoVersionPrompt': <String>['该备份未记录版本，仍要恢复吗', '該備份未記錄版本，仍要恢復嗎', 'This backup has no recorded version. Restore anyway?'],
    'restoreRestart': <String>['恢复完成，请重启程序生效', '恢復完成，請重新啟動程式生效', 'Restore complete. Restart the app to apply.'],
    'aliasEntry': <String>['应用别名', '應用程式別名', 'App aliases'],
    'hotkeyHint': <String>['全局快捷键 Ctrl+Alt+W 可随时唤起主窗口', '全域快捷鍵 Ctrl+Alt+W 可隨時喚起主視窗', 'Global shortcut Ctrl+Alt+W brings the main window forward'],
    'restRemindEnabled': <String>['休息提醒', '休息提醒', 'Rest reminder'],
    'restRemindMinutes': <String>['提醒间隔（分钟）', '提醒間隔（分鐘）', 'Reminder interval (minutes)'],
    'pomodoroEnabled': <String>['番茄钟', '番茄鐘', 'Pomodoro'],
    'pomodoroMinutes': <String>['专注时长（分钟）', '專注時長（分鐘）', 'Focus length (minutes)'],
    'weeklyTitle': <String>['本周周报', '本週週報', 'Weekly report'],
    'weeklyInput': <String>['总输入', '總輸入', 'Total input'],
    'weeklyWait': <String>['总等待', '總等待', 'Total wait'],
    'weeklyTop': <String>['应用 Top 5', '應用程式 Top 5', 'Top 5 apps'],
    'weeklyEmpty': <String>['暂无数据', '暫無資料', 'No data yet'],
    'heatmapTitle': <String>['年度热力图', '年度熱力圖', 'Annual heatmap'],
    'weekCompareSame': <String>['本周与上周持平', '本週與上週持平', 'Same as last week'],
    'weekNoData': <String>['上周无数据', '上週無資料', 'No data last week'],
    'dailyGoal': <String>['日均目标（分钟）', '日均目標（分鐘）', 'Daily goal (minutes)'],
    'guideTitle6': <String>['更多功能', '更多功能', 'More features'],
    'guideTitle7': <String>['彩蛋', '彩蛋', 'Easter eggs'],
    'guideBody6': <String>[
      '这里还有几样顺手的工具：导出数据、休息提醒、热力图与全局快捷键。\n在 exe 旁放一个 portable.txt 即进入便携模式，数据存到 exe 同级的 data 目录且不写注册表自启；再次双击程序只会把已运行的窗口显示并置前。',
      '這裡還有幾樣順手的工具：匯出資料、休息提醒、熱力圖與全域快捷鍵。\n在 exe 旁放一個 portable.txt 即進入攜帶模式，資料存到 exe 同級的 data 目錄且不寫登錄檔自啟；再次雙擊程式只會把已執行的視窗顯示並置前。',
      'A few more tools are here: data export, rest reminders, the heatmap and a global shortcut.\nPut a portable.txt next to the exe for portable mode: data goes into a data folder beside the exe and no startup registry entry is written. Launching again only brings the running window forward.',
    ],
    'guideBody7': <String>[
      '设置区「彩蛋」按钮可查看全部七个彩蛋的触发方式，并区分「独立发现」与「提示后触发」。自行发现的彩蛋不会被提前剧透。',
      '設定區「彩蛋」按鈕可查看全部七個彩蛋的觸發方式，並區分「獨立發現」與「提示後觸發」。自行發現的彩蛋不會被提前劇透。',
      'The Easter eggs button in settings lists all seven triggers and marks which were found independently. Nothing is spoiled in advance.',
    ],
    'featExportTitle': <String>['导出数据', '匯出資料', 'Export data'],
    'featExportDesc': <String>['CSV 与周报，随时带走本机统计。', 'CSV 與週報，隨時帶走本機統計。', 'CSV and weekly reports keep your stats portable.'],
    'featRestTitle': <String>['休息提醒与番茄钟', '休息提醒與番茄鐘', 'Rest reminder and Pomodoro'],
    'featRestDesc': <String>['连续输入按时提醒，专注段结束自动安排休息。', '連續輸入按時提醒，專注段結束自動安排休息。', 'Timed reminders for long typing sessions and automatic breaks.'],
    'featHeatmapTitle': <String>['年度热力图与连续天数', '年度熱力圖與連續天數', 'Heatmap and streak'],
    'featHeatmapDesc': <String>['一年输入强度尽收眼底，达标天数连成记录。', '一年輸入強度盡收眼底，達標天數連成記錄。', 'A year of input at a glance, with goal days in a row.'],
    'featHotkeyTitle': <String>['全局快捷键', '全域快捷鍵', 'Global shortcut'],
    'featHotkeyDesc': <String>['Ctrl+Alt+W 随时唤起主窗口。', 'Ctrl+Alt+W 隨時喚起主視窗。', 'Ctrl+Alt+W brings the main window forward.'],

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
    'tipsPlaceholder': <String>['正在准备使用贴士…', '正在準備使用提示…', 'Preparing tips…'],
    'settingLanguageSection': <String>['语言', '語言', 'Language'],
    'languageOptionZhCN': <String>['简体中文', '簡體中文', 'Simplified Chinese'],
    'languageOptionZhTW': <String>['繁體中文', '繁體中文', 'Traditional Chinese'],
    'languageOptionEn': <String>['English', 'English', 'English'],
    'targetPrefix': <String>['操作对象：', '操作對象：', 'Target: '],
    'targetNoneHint': <String>['暂无（先把窗口切到别的程序再切回来）', '暫無（先把視窗切到別的程式再切回來）', 'none (switch to another app and back)'],
    'settingBindWindow': <String>['绑定窗口', '綁定視窗', 'Bind window'],
    'settingRemoveBinding': <String>['删除绑定', '刪除綁定', 'Remove binding'],
    'settingAutostartHint': <String>['关闭时同时删除新旧两个自启值', '關閉時同時刪除新舊兩個自啟值', 'Removing also clears both old and new startup entries'],
    'portableAutostartHint': <String>[
      '便携模式下不写注册表自启项，此开关不可用。',
      '攜帶模式下不寫登錄檔自啟項目，此開關無法使用。',
      'Portable mode does not write a startup registry entry, so this switch is unavailable.',
    ],
    'trayUnavailableHint': <String>['托盘不可用，重启程序可重试', '托盤無法使用，重新啟動程式可重試', 'Tray unavailable; restart the app to retry'],
    'allowedTipDetail': <String>['（该软件下次启动时生效）', '（該軟體下次啟動時生效）', ' (takes effect the next time the app starts)'],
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
    'privacyBindingTitle': <String>['仅在你主动绑定窗口、或开启网页识别后判定为浏览器的窗口才读取标题（按窗口类名识别，不靠浏览器名单）；标题只用于内存匹配，绝不写入日志或记录文件。', '僅在你主動綁定視窗、或開啟網頁辨識後判定為瀏覽器的視窗才讀取標題（按視窗類別名稱辨識，不靠瀏覽器名單）；標題僅用於記憶體比對，絕不寫入日誌或記錄檔。', 'Titles are read only for windows you bind, or windows detected as browsers by window class when web detection is on. Titles are matched in memory only and never written to logs or records.'],
    'settingWebAiDetection': <String>['识别网页版 AI', '辨識網頁版 AI', 'Detect web AI'],
    'hintWebAiDetection': <String>['按窗口类名自动识别 Chrome、Edge、Tabbit 等任意 Chromium / Firefox 浏览器，再按标题匹配豆包、千问、智谱开放平台、DeepSeek 等网页版 AI；只读标题，不读网页内容。', '按視窗類別名稱自動辨識 Chrome、Edge、Tabbit 等任意 Chromium / Firefox 瀏覽器，再按標題比對豆包、千問、智譜開放平台、DeepSeek 等網頁版 AI；只讀標題，不讀網頁內容。', 'Any Chromium or Firefox browser (Chrome, Edge, Tabbit, and others) is detected by window class, then web AI such as Doubao, Qwen, Zhipu BigModel and DeepSeek is matched by title. Titles only; page content is never read.'],
    'annualReportEntry': <String>['年度报告', '年度報告', 'Annual report'],
    'annualReportTitle': <String>['你的问记年度报告', '你的問記年度報告', 'Your wenji annual report'],
    'annualLoading': <String>['正在整理这一年的记录…', '正在整理這一年的記錄…', 'Putting your year together...'],
    'annualEmpty': <String>['这一年还没有足够的记录，先去 AI 应用里投入一些时间吧。', '這一年還沒有足夠的記錄，先去 AI 應用程式裡投入一些時間吧。', 'Not enough records yet this year. Spend some time in your AI apps first.'],
    'annualTotalInput': <String>['累计输入', '累計輸入', 'Total input'],
    'annualTotalWait': <String>['累计等待', '累計等待', 'Total waiting'],
    'annualActiveDays': <String>['活跃天数', '活躍天數', 'Active days'],
    'annualBestDay': <String>['最专注的一天', '最專注的一天', 'Most focused day'],
    'annualAvgPerDay': <String>['日均输入', '日均輸入', 'Daily average'],
    'annualInputRatio': <String>['输入占比', '輸入占比', 'Input share'],
    'annualTopApps': <String>['最常用的 AI', '最常用的 AI', 'Top AI apps'],
    'annualRank': <String>['高效时段', '高效時段', 'Peak hours'],
    'annualBestHour': <String>['最高效的时段', '最高效的時段', 'Your peak hour'],
    'annualBestWeekday': <String>['最高效的一天', '最高效的一天', 'Your peak weekday'],
    'annualHourChart': <String>['各时段输入时长', '各時段輸入時長', 'Input by hour'],
    'annualShareImage': <String>['保存分享图', '儲存分享圖', 'Save share image'],
    'annualSaved': <String>['分享图已保存到导出目录', '分享圖已儲存到匯出目錄', 'Share image saved to the export folder'],
    'annualWeekdays': <String>['周一', '週一', 'Mon'],
    'annualWeekdays2': <String>['周二', '週二', 'Tue'],
    'annualWeekdays3': <String>['周三', '週三', 'Wed'],
    'annualWeekdays4': <String>['周四', '週四', 'Thu'],
    'annualWeekdays5': <String>['周五', '週五', 'Fri'],
    'annualWeekdays6': <String>['周六', '週六', 'Sat'],
    'annualWeekdays7': <String>['周日', '週日', 'Sun'],
    'annualCurrentStreak': <String>['当前连续', '當前連續', 'Current streak'],
    'annualLongestStreak': <String>['最长连续', '最長連續', 'Longest streak'],
    'annualStreakUnit': <String>['天', '天', 'days'],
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
    'guidePrivacyNote': <String>['隐私说明：只按软件名识别窗口，不读取输入内容；开启网页识别后，浏览器窗口的标题也仅在内存中匹配，不会写入日志或记录文件。', '隱私說明：只按軟體名稱識別視窗，不讀取輸入內容；開啟網頁辨識後，瀏覽器視窗的標題也僅在記憶體中比對，不會寫入日誌或記錄檔。', 'Privacy: windows are identified by app name only and input content is never read. With web detection on, browser titles are matched in memory only and never written to logs or records.'],
    'uninstallDialogTitle': <String>['卸载问记', '解除安裝問記', 'Uninstall wenji'],
    'uninstallDialogContent': <String>['确认后先保存当前数据，再启动卸载程序。卸载由安装程序完成，本程序不会自行删除任何文件。', '確認後先儲存目前資料，再啟動解除安裝程式。解除安裝由安裝程式完成，本程式不會自行刪除任何檔案。', 'Your current data is saved before the uninstaller starts. The installer performs the uninstall; wenji never deletes files by itself.'],
    'uninstallCancel': <String>['取消', '取消', 'Cancel'],
    'uninstallConfirm': <String>['确认卸载', '確認解除安裝', 'Uninstall'],
    'uninstallLaunchFailed': <String>['无法启动卸载程序，请手动运行 \$base 下的卸载器。', '無法啟動解除安裝程式，請手動執行 \$base 下的解除安裝程式。', 'Could not start the uninstaller. Please run the uninstaller under \$base manually.'],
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
    'guideTitle8': <String>['挑一个喜欢的样子', '挑一個喜歡的樣子', 'Pick your look'],
    'guideBody8': <String>[
      '问记准备了五套配色和两种布局：极光、粉樱、带星星的黑紫星空，以及不加任何装饰的纯黑与纯白；布局可选横版双栏或竖版单栏。点一下就能实时预览，之后在设置里随时都能改。',
      '問記準備了五套配色與兩種佈局：極光、粉櫻、附星星的黑紫星空，以及不加任何裝飾的純黑與純白；佈局可選橫式雙欄或直式單欄。點一下即可即時預覽，之後在設定裡隨時都能改。',
      'Wenji ships five color themes and two layouts: Aurora, Rose, a starry black-purple night with real stars, plus plain black and plain white with no decoration. Choose a wide two-column landscape view or a tall single column. Tap to preview live; you can change it any time in settings.',
    ],
    'guideAppearanceHint': <String>[
      '这套选择只影响外观，不会改动任何统计与数据。',
      '這套選擇只影響外觀，不會變動任何統計與資料。',
      'This only changes how Wenji looks. Your stats and data are untouched.',
    ],
    'settingSkinSection': <String>['主题配色', '主題配色', 'Color theme'],
    'settingLayoutSection': <String>['界面布局', '介面佈局', 'Layout'],
    'skinAurora': <String>['极光', '極光', 'Aurora'],
    'skinRose': <String>['粉樱', '粉櫻', 'Rose'],
    'skinStarry': <String>['黑紫星空', '黑紫星空', 'Starry night'],
    'skinPureBlack': <String>['纯黑', '純黑', 'Pure black'],
    'skinPureWhite': <String>['纯白', '純白', 'Pure white'],
    'layoutLandscape': <String>['横版', '橫式', 'Landscape'],
    'layoutPortrait': <String>['竖版', '直式', 'Portrait'],
    'builtInAppsHint': <String>['内置识别 ', '內建識別 ', 'Built-in apps: '],

    // ---- AI 娘（v2.5）：角色卡片、形象管理、台词前缀、吃醋彩蛋 ----
    'companionSectionTitle': <String>['今日陪伴', '今日陪伴', 'Today with you'],
    'companionHostName': <String>['问记娘', '問記娘', 'Wenji'],
    'companionHostBadge': <String>['正主', '正主', 'Host'],
    'companionSwitchHint': <String>['点一下头像，换她来说 · 滚轮左右切换', '點一下頭像，換她來說 · 滾輪左右切換', 'Tap a portrait to let her speak · scroll to switch'],
    'companionEmptyLine': <String>['今天还没什么想说的……', '今天還沒什麼想說的……', 'Nothing to say just yet...'],
    'companionManageButton': <String>['形象', '形象', 'Art'],
    'companionManageTitle': <String>['AI 娘形象管理', 'AI 娘形象管理', 'Companion art'],
    'companionManageHint': <String>['把图片放进数据目录的 companions 文件夹，命名为「应用名_chibi.png」或「应用名_adult.png」（也支持 jpg / webp / bmp），刷新即可生效。', '把圖片放進資料目錄的 companions 資料夾，命名為「應用名_chibi.png」或「應用名_adult.png」（也支援 jpg / webp / bmp），重新整理即可生效。', 'Put images in the companions folder of the data directory, named <app>_chibi.png or <app>_adult.png (jpg / webp / bmp also work), then hit Refresh.'],
    'companionCopyrightNotice': <String>['自定义图片只保存在本机，不会上传、不会随软件分发。请仅使用你自己拥有使用权的图片。', '自訂圖片只儲存在本機，不會上傳、不會隨軟體散佈。請僅使用你自己擁有使用權的圖片。', 'Custom images stay on this machine only — never uploaded or shipped with wenji. Use only images you have the right to use.'],
    'companionOpenFolder': <String>['打开形象文件夹', '開啟形象資料夾', 'Open art folder'],
    'companionRefresh': <String>['刷新', '重新整理', 'Refresh'],
    'companionReplace': <String>['替换', '替換', 'Replace'],
    'companionRestore': <String>['恢复内置', '還原內建', 'Restore'],
    'companionBuiltIn': <String>['内置形象', '內建形象', 'built-in'],
    'companionCustom': <String>['已使用本机自定义形象', '已使用本機自訂形象', 'using your local image'],
    'companionHostLocked': <String>['这个位置从第一天起就是我的。', '這個位置從第一天起就是我的。', 'This spot has been mine since day one.'],
    'companionHostLockedHint': <String>['正主，不接受替换', '正主，不接受替換', 'Host — cannot be replaced'],
    'companionEnabled': <String>['显示 AI 娘', '顯示 AI 娘', 'Show AI companions'],
    'companionStyleSection': <String>['角色画风', '角色畫風', 'Art style'],
    'companionStyleChibi': <String>['Q 版', 'Q 版', 'Chibi'],
    'companionStyleAdult': <String>['正常比例', '正常比例', 'Full proportion'],
    'companionOriginalNotice': <String>['AI 娘形象均为本项目原创绘制，与各 AI 产品官方形象无关；自定义图片由用户自行提供。', 'AI 娘形象均為本專案原創繪製，與各 AI 產品官方形象無關；自訂圖片由使用者自行提供。', 'All companion artwork is original to this project and unrelated to any official AI product art; custom images are supplied by the user.'],
    'companionGalleryButton': <String>['图鉴', '圖鑑', 'Gallery'],
    'companionGalleryTitle': <String>['AI 娘图鉴', 'AI 娘圖鑑', 'Companion gallery'],
    'companionGalleryLocked': <String>['未解锁', '未解鎖', 'Locked'],
    'companionGalleryHint': <String>['只有问记检测到对应的 AI 软件，才会解锁对应的 AI 娘。点上方切换 Q 版 / 正常比例。', '只有問記偵測到對應的 AI 軟體，才會解鎖對應的 AI 娘。點上方切換 Q 版 / 正常比例。', 'A companion unlocks only when wenji detects the matching AI app. Switch chibi / full proportion above.'],
    'companionGalleryEmpty': <String>['还没有解锁任何 AI 娘，去打开一个 AI 软件试试吧。', '還沒有解鎖任何 AI 娘，去開啟一個 AI 軟體試試吧。', 'No companions unlocked yet. Open an AI app to meet one.'],
    'companionWelcomeFallback': <String>['初次见面，请多指教。', '初次見面，請多指教。', 'Nice to meet you.'],
    'companionGalleryBond': <String>['亲密度', '親密度', 'Bond'],
    'companionWelcome_doubao': <String>['「豆包来啦～有什么想聊的，尽管丢给我。」', '「豆包來啦～有什麼想聊的，儘管丟給我。」', 'Doubao is here~ Toss me anything you want to talk about.'],
    'companionWelcome_kimi': <String>['「初次见面，我是 Kimi。再长的材料，我也陪你读完。」', '「初次見面，我是 Kimi。再長的材料，我也陪你讀完。」', 'Nice to meet you, I am Kimi. However long the document, I will read it with you.'],
    'companionWelcome_qwenwork': <String>['「通义报到～今天想先理清楚哪件事？」', '「通義報到～今天想先理清楚哪件事？」', 'Qwen reporting in~ What shall we sort out first today?'],
    'companionWelcome_ernie': <String>['「文心见过啦。想写点什么，我给你磨墨。」', '「文心見過啦。想寫點什麼，我給你磨墨。」', 'Ernie greets you. Whenever you write, I will prepare the ink.'],
    'companionWelcome_yuanbao': <String>['「元宝来喽！今天也要顺顺利利呀。」', '「元寶來嘍！今天也要順順利利呀。」', 'Yuanbao is here! May everything go smoothly today.'],
    'companionWelcome_chatglm': <String>['「智谱初次见面。先把问题拆开，我们慢慢来。」', '「智譜初次見面。先把問題拆開，我們慢慢來。」', 'ChatGLM, nice to meet you. Let us break the problem down, step by step.'],
    'companionWelcome_bigmodel': <String>['「你好，我是 bigmodel 家的。接口也好，模型也好，都在。」', '「你好，我是 bigmodel 家的。介面也好，模型也好，都在。」', 'Hello, I am from bigmodel. APIs and models are all right here.'],
    'companionWelcome_metaso': <String>['「秘塔报到。要找什么资料，我陪你翻到底。」', '「秘塔報到。要找什麼資料，我陪你翻到底。」', 'Metaso reporting in. Whatever you are searching for, I will dig with you.'],
    'companionWelcome_yuewen': <String>['「阅文来啦，故事从这里开始。」', '「閱文來啦，故事從這裡開始。」', 'Yuewen is here. The story starts right here.'],
    'companionWelcome_hailuo': <String>['「海螺听见你啦，慢慢说，我不急。」', '「海螺聽見你啦，慢慢說，我不急。」', 'Hailuo hears you. Take your time, I am not in a hurry.'],
    'companionWelcome_cherry_studio': <String>['「Cherry 来啦～今天想用哪个模型陪你？」', '「Cherry 來啦～今天想用哪個模型陪你？」', 'Cherry is here~ Which model shall keep you company today?'],
    'companionWelcome_chatbox': <String>['「聊天框已就位，想聊多久都行。」', '「聊天框已就位，想聊多久都行。」', 'Chatbox is ready. We can talk as long as you like.'],
    'companionWelcome_lm_studio': <String>['「本地也能跑模型哦，我是 LM Studio。」', '「本機也能跑模型喔，我是 LM Studio。」', 'Models can run locally too. I am LM Studio.'],
    'companionWelcome_ollama': <String>['「初次见面，我住在本机，不联网也很自在。」', '「初次見面，我住在本機，不聯網也很自在。」', 'Nice to meet you. I live on this machine, quite happy offline.'],
    'companionWelcome_workbuddy': <String>['「工作搭子到位，今天一起把活干完。」', '「工作搭子到位，今天一起把活幹完。」', 'Your work buddy is here. Let us finish the work together today.'],
    'companionWelcome_trae': <String>['「Trae 上线！写代码这事儿，我陪你敲。」', '「Trae 上線！寫程式這事兒，我陪你敲。」', 'Trae online! I will keep you company while you code.'],
    'companionWelcome_dsh': <String>['「初次见面，命令行这边交给我。」', '「初次見面，命令列這邊交給我。」', 'Nice to meet you. Leave the command line to me.'],
    'companionWelcome_deepseek': <String>['「DeepSeek 来啦。想深一点，我就陪你想深一点。」', '「DeepSeek 來啦。想深一點，我就陪你想深一點。」', 'DeepSeek is here. Think as deep as you like, I will go with you.'],
    'companionWelcome_chatgpt': <String>['「嗨，初次见面。有什么想一起捋一捋的？」', '「嗨，初次見面。有什麼想一起捋一捋的？」', 'Hi, nice to meet you. What shall we work through together?'],
    'companionWelcome_claude': <String>['「Claude 见过啦。给我一段长文，我慢慢读给你听。」', '「Claude 見過啦。給我一段長文，我慢慢讀給你聽。」', 'Claude greets you. Give me a long text and I will read it through with you.'],
    'companionWelcome_gemini': <String>['「双子星到齐，初次见面请多指教。」', '「雙子星到齊，初次見面請多指教。」', 'Both stars have arrived. Nice to meet you.'],
    'companionLineHost': <String>['这些小贴士收好啦～', '這些小提示收好啦～', 'Here are some tips for you~'],
    'companionLineRelay': <String>['有位朋友托我带句话～', '有位朋友託我帶句話～', 'A friend asked me to pass this on~'],
    'companionLineProud': <String>['今天陪你最久的是我哦。', '今天陪你最久的是我喔。', 'I kept you company the longest today.'],
    'companionLineHappy': <String>['轮到我说一句啦～', '輪到我說一句啦～', 'My turn to say something~'],
    'companionLineJealous': <String>['哼，你今天都没来找我……', '哼，你今天都沒來找我……', 'Hmph, you did not come see me today...'],
    'companionLineShy': <String>['初次见面，请多指教。', '初次見面，請多指教。', 'Nice to meet you.'],
    'companionLineSleepy': <String>['这么晚了，早点休息呀。', '這麼晚了，早點休息呀。', 'It is late. Please rest soon.'],
    'companionLineWorried': <String>['别只听 {app} 的嘛。', '別只聽 {app} 的嘛。', 'Do not just listen to {app}, okay?'],
    'companionLineNeutral': <String>['有件事想跟你说。', '有件事想跟你說。', 'There is something I want to tell you.'],
    'eggHostJealousTitle': <String>['她把文件夹按住了', '她把資料夾按住了', 'She stopped your hand'],
    'eggHostJealousBody': <String>['「想把我换成别人呀？」\n「这个位置从第一天起就是我的。你今天敲了多久、等了多久，都是我先记下来的。」\n「……所以别换好不好？我会吃醋的。」', '「想把我換成別人呀？」\n「這個位置從第一天起就是我的。你今天敲了多久、等了多久，都是我先記下來的。」\n「……所以別換好不好？我會吃醋的。」', '"Thinking of swapping me out?"\n"This spot has been mine since day one. I am always the first to know how long you typed and waited today."\n"...So please do not? I would get jealous."'],
    'eggHostJealousBody2': <String>['「你还真敢点啊。」\n「那我把今天的记录藏起来一秒——开玩笑的，才舍不得。」\n「反正，谁也替代不了我。」', '「你還真敢點啊。」\n「那我把今天的紀錄藏起來一秒——開玩笑的，才捨不得。」\n「反正，誰也替代不了我。」', '"You actually clicked it."\n"Then I will hide today\'s record for one second — just kidding, I could never."\n"Anyway, nobody takes my place."'],
    'eggHostJealousButton': <String>['好啦，不换了', '好啦，不換了', 'Fine, I will not'],
    'eggHostJealousTease': <String>['就要换', '就要換', 'I still will'],
    'eggName8': <String>['正主宣言', '正主宣言', 'The host claims her spot'],
    'eggHint8': <String>['试着在形象管理里替换问记娘。', '試著在形象管理裡替換問記娘。', 'Try replacing Wenji in companion art settings.'],

    // ---- 桌宠（v2.5）：只用内置形象，不读用户自定义图片 ----
    'trayPetMode': <String>['切换桌宠', '切換桌寵', 'Toggle desk pet'],
    'petTitle': <String>['问记 · 桌宠', '問記 · 桌寵', 'wenji · desk pet'],
    'petExit': <String>['返回主界面', '返回主介面', 'Back to main'],
    'petSwitch': <String>['换一位', '換一位', 'Next'],
    'petDragHint': <String>['拖我可以移动', '拖我可以移動', 'Drag me around'],
    'petLineTyping1': <String>['敲吧敲吧，我在这儿陪着。', '敲吧敲吧，我在這兒陪著。', 'Go on typing, I am right here.'],
    'petLineTyping2': <String>['这一行写得挺顺的嘛。', '這一行寫得挺順的嘛。', 'That line came out nicely.'],
    'petLineWaiting1': <String>['等回复的时候，看看我呀。', '等回覆的時候，看看我呀。', 'While you wait, look at me.'],
    'petLineWaiting2': <String>['我也在等，一起等。', '我也在等，一起等。', 'I am waiting too. Together.'],
    'petLineAway1': <String>['你去哪儿啦？我在这儿没走。', '你去哪兒啦？我在這兒沒走。', 'Where did you go? I stayed.'],
    'petLineAway2': <String>['回来记得点我一下。', '回來記得點我一下。', 'Tap me when you are back.'],
    'petLinePaused1': <String>['先歇会儿，我不吵你。', '先歇會兒，我不吵你。', 'Rest a bit. I will be quiet.'],
    'petLinePaused2': <String>['计时停了，我还醒着。', '計時停了，我還醒著。', 'Tracking paused, I am still awake.'],
    'petLineIdle1': <String>['今天想先找谁聊？', '今天想先找誰聊？', 'Who do you want to talk to first?'],
    'petLineIdle2': <String>['点我一下，换个人陪你。', '點我一下，換個人陪你。', 'Tap me to switch companions.'],

    // ---- 桌宠（v2.8.0 试行）：默认关闭，动作由视频模型生成 ----
    'petTrialEnabled': <String>['桌宠（试行）', '桌寵（試行）', 'Desk pets (preview)'],
    'petTrialEnabledHint': <String>['开启后可从托盘切换出透明置顶窗，里面同时放几只桌宠。默认关闭，不占用桌面。', '開啟後可從托盤切換出透明置頂窗，裡面同時放幾隻桌寵。預設關閉，不佔用桌面。', 'When on, the tray can switch to a transparent always-on-top window with several pets. Off by default.'],
    'petTrialSection': <String>['动作模板', '動作模板', 'Motion templates'],
    'petMotionAuto': <String>['自动（按人设触发）', '自動（依人設觸發）', 'Auto (by persona)'],
    'petAutoHint': <String>['她会按自己的性子，隔一会儿做一个小动作。', '她會按自己的性子，隔一會兒做一個小動作。', 'She will do a little motion now and then, in keeping with her personality.'],
    'petOpenButton': <String>['打开桌宠', '打開桌寵', 'Open desk pets'],
    'petMotionComingSoon': <String>['制作中', '製作中', 'In production'],
    'petNoMotion': <String>['这位的动作素材还在制作中，先静静陪着你。', '這位的動作素材還在製作中，先靜靜陪著你。', 'This companion\u2019s motion clip is still in production; she will sit still for now.'],
    'petMenuMotion': <String>['切换动作模板', '切換動作模板', 'Choose a motion'],
    'petMenuHide': <String>['隐藏这只', '隱藏這隻', 'Hide this one'],
    'petMenuAdd': <String>['再加一只', '再加一隻', 'Add one more'],
    'petMenuSwitch': <String>['换一位', '換一位', 'Switch companion'],
    'petRosterFull': <String>['桌上最多同时放 4 只哦', '桌上最多同時放 4 隻哦', 'Up to 4 pets on the desk'],
    'petNoCandidate': <String>['还没有解锁别的 AI 娘，先让问记娘陪着你吧。', '還沒有解鎖別的 AI 娘，先讓問記娘陪著你吧。', 'No other companions unlocked yet. Wenji will keep you company.'],
    'petHiddenToast': <String>['她先回去了，随时可以再加回来。', '她先回去了，隨時可以再加回來。', 'She stepped away. You can add her back any time.'],
    'petMotionNotice': <String>['动作由 AI 视频生成，本项目原创；试行版先上线一条样片。', '動作由 AI 影片生成，本專案原創；試行版先上線一條樣片。', 'Motions are AI-generated video frames, original to this project. One sample clip ships in this preview.'],

    // 动作模板名称与说明（人设化的动作，不是程序化动画）
    'petMotionGreet': <String>['轻轻打招呼', '輕輕打招呼', 'A gentle hello'],
    'petMotionGreetHint': <String>['歪头、眨眼、抬手挥两下，再安静收回。', '歪頭、眨眼、抬手揮兩下，再安靜收回。', 'A head tilt, a blink, two small waves, then a quiet rest.'],
    'petMotionStretch': <String>['伸个懒腰', '伸個懶腰', 'A little stretch'],
    'petMotionStretchHint': <String>['适合活泼或刚睡醒的角色。', '適合活潑或剛睡醒的角色。', 'For lively companions or those just waking up.'],
    'petMotionRead': <String>['翻翻记录', '翻翻紀錄', 'Reading the log'],
    'petMotionReadHint': <String>['低头翻看今天记下的时间。', '低頭翻看今天記下的時間。', 'Looking down through the time logged today.'],
    'petMotionCheer': <String>['为你加油', '為你加油', 'Cheering you on'],
    'petMotionCheerHint': <String>['写得顺手时的小小得意。', '寫得順手時的小小得意。', 'A small proud cheer when things go well.'],
    'petMotionDoze': <String>['打个盹', '打個盹', 'A quick doze'],
    'petMotionDozeHint': <String>['你离开一会儿时，她会犯困。', '你離開一會兒時，她會犯困。', 'She gets sleepy when you step away.'],
  };

  String _t(String key) => _messages[key]![lang.index];

  String get companionSectionTitle => _t('companionSectionTitle');
  String get companionHostName => _t('companionHostName');
  String get companionHostBadge => _t('companionHostBadge');
  String get companionSwitchHint => _t('companionSwitchHint');
  String get companionEmptyLine => _t('companionEmptyLine');
  String get companionManageButton => _t('companionManageButton');
  String get companionManageTitle => _t('companionManageTitle');
  String get companionManageHint => _t('companionManageHint');
  String get companionCopyrightNotice => _t('companionCopyrightNotice');
  String get companionOpenFolder => _t('companionOpenFolder');
  String get companionRefresh => _t('companionRefresh');
  String get companionReplace => _t('companionReplace');
  String get companionRestore => _t('companionRestore');
  String get companionBuiltIn => _t('companionBuiltIn');
  String get companionCustom => _t('companionCustom');
  String get companionHostLocked => _t('companionHostLocked');
  String get companionHostLockedHint => _t('companionHostLockedHint');
  String get companionEnabled => _t('companionEnabled');
  String get companionStyleSection => _t('companionStyleSection');
  String get companionStyleChibi => _t('companionStyleChibi');
  String get companionStyleAdult => _t('companionStyleAdult');
  String get companionOriginalNotice => _t('companionOriginalNotice');
  String get eggHostJealousTitle => _t('eggHostJealousTitle');
  String get eggHostJealousBody => _t('eggHostJealousBody');
  String get eggHostJealousBody2 => _t('eggHostJealousBody2');
  String get eggHostJealousButton => _t('eggHostJealousButton');
  String get eggHostJealousTease => _t('eggHostJealousTease');
  String get trayPetMode => _t('trayPetMode');
  String get petTitle => _t('petTitle');
  String get petExit => _t('petExit');
  String get petSwitch => _t('petSwitch');
  String get petDragHint => _t('petDragHint');
  String get petTrialEnabled => _t('petTrialEnabled');
  String get petTrialEnabledHint => _t('petTrialEnabledHint');
  String get petTrialSection => _t('petTrialSection');
  String get petMotionAuto => _t('petMotionAuto');
  String get petAutoHint => _t('petAutoHint');
  String get petOpenButton => _t('petOpenButton');
  String get petMotionComingSoon => _t('petMotionComingSoon');
  String get petNoMotion => _t('petNoMotion');
  String get petMenuMotion => _t('petMenuMotion');
  String get petMenuHide => _t('petMenuHide');
  String get petMenuAdd => _t('petMenuAdd');
  String get petMenuSwitch => _t('petMenuSwitch');
  String get petRosterFull => _t('petRosterFull');
  String get petNoCandidate => _t('petNoCandidate');
  String get petHiddenToast => _t('petHiddenToast');
  String get petMotionNotice => _t('petMotionNotice');

  /// 动作模板名称 / 说明：注册表里存的是文案 key，在这里按当前语言取。
  String petMotionName(String nameKey) => _t(nameKey);
  String petMotionHint(String hintKey) => _t(hintKey);

  /// 桌宠台词：[status] 为 Typing / Waiting / Away / Paused / Idle，
  /// [variant] 取 1 或 2，由小时与日期决定，避免每次重建都换话。
  String petLine(String status, int variant) {
    final key = 'petLine$status$variant';
    return _messages[key]?[lang.index] ?? _messages['petLineIdle1']![lang.index];
  }

  /// 台词前缀：取三语模板并把 {app} 换成今日最常用 AI 的名字。
  String companionLine(String key, {String app = ''}) {
    final raw = _messages[key]?[lang.index] ??
        _messages['companionLineNeutral']![lang.index];
    return raw.replaceAll('{app}', app);
  }

  String companionRank(int rank) => switch (lang) {
        AppLang.en => '#$rank today',
        _ => '今日第 $rank',
      };

  String companionBond(int level) => switch (lang) {
        AppLang.en => 'Bond Lv.$level',
        AppLang.zhTW => '親密度 Lv.$level',
        _ => '亲密度 Lv.$level',
      };

  String companionStyleLabel(String id) =>
      id == 'adult' ? companionStyleAdult : companionStyleChibi;

  String get companionGalleryButton => _t('companionGalleryButton');
  String get companionGalleryTitle => _t('companionGalleryTitle');
  String get companionGalleryLocked => _t('companionGalleryLocked');
  String get companionGalleryHint => _t('companionGalleryHint');
  String get companionGalleryEmpty => _t('companionGalleryEmpty');
  String get companionWelcomeFallback => _t('companionWelcomeFallback');
  String get companionGalleryBond => _t('companionGalleryBond');

  String companionGalleryProgress(int owned, int total) => switch (lang) {
        AppLang.en => '$owned / $total unlocked',
        AppLang.zhTW => '已解鎖 $owned / $total',
        AppLang.zhCN => '已解锁 $owned / $total',
      };

  String companionGalleryUnlockHint(String app) => switch (lang) {
        AppLang.en => 'Open $app to unlock',
        AppLang.zhTW => '啟動 $app 後解鎖',
        AppLang.zhCN => '启动 $app 后解锁',
      };

  String companionUnlockedBanner(String app) => switch (lang) {
        AppLang.en => 'New companion: $app',
        AppLang.zhTW => '新夥伴解鎖：$app',
        AppLang.zhCN => '新伙伴解锁：$app',
      };

  /// 某位 AI 娘的「初次见面」欢迎语；没有专属文案时回落到通用一句。
  String companionWelcome(String appKey) =>
      _messages['companionWelcome_${appKey.replaceAll(' ', '_')}']?[lang.index] ??
      companionWelcomeFallback;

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
  String get tipsEmpty => _t('tipsEmpty');
  String get tipsTagGeneric => _t('tipsTagGeneric');
  String get tipsNoAppYet => _t('tipsNoAppYet');
  String get crashTitle => _t('crashTitle');
  String get crashExport => _t('crashExport');
  String get crashExported => _t('crashExported');
  String get crashRestart => _t('crashRestart');
  String get crashLater => _t('crashLater');
  String get crashVersionLabel => _t('crashVersionLabel');
  String get crashTimeLabel => _t('crashTimeLabel');
  String get crashReportPathLabel => _t('crashReportPathLabel');
  String get crashHealthTitle => _t('crashHealthTitle');
  String get crashClearSuppression => _t('crashClearSuppression');
  String get crashSuppressionCleared => _t('crashSuppressionCleared');
  String get crashSimulatedError => _t('crashSimulatedError');
  String get crashSummaryLabel => _t('crashSummaryLabel');
  String get crashTypeLabel => _t('crashTypeLabel');
  String get selfCheck => _t('selfCheck');
  String get selfCheckResult => _t('selfCheckResult');
  String get exportDiagnostic => _t('exportDiagnostic');
  String get close => _t('close');
  String get checkDirs => _t('checkDirs');
  String get checkConfig => _t('checkConfig');
  String get checkLock => _t('checkLock');
  String get checkTray => _t('checkTray');

  String get eggSelfViewTitle => _t('eggSelfViewTitle');
  String get eggAuthorNoteTitle => _t('eggAuthorNoteTitle');
  String get eggAuthorNoteLink => _t('eggAuthorNoteLink');
  String get eggAuthorNoteBody => _t('eggAuthorNoteBody');
  String get milestone100 => _t('milestone100');
  String get milestone500 => _t('milestone500');
  String get milestone1000 => _t('milestone1000');

  String eggSelfViewLaunch(int n) => switch (lang) {
        AppLang.zhTW => '累計啟動 $n 次',
        AppLang.en => 'Launched $n times',
        _ => '累计启动 $n 次',
      };

  String eggSelfViewRuntime(int hours, int minutes) => switch (lang) {
        AppLang.zhTW => '累計運行 $hours 小時 $minutes 分鐘',
        AppLang.en => 'Ran for $hours h $minutes min',
        _ => '累计运行 $hours 小时 $minutes 分钟',
      };

  String eggSelfViewSettings(int n) => switch (lang) {
        AppLang.zhTW => '設定區開啟 $n 次',
        AppLang.en => 'Settings opened $n times',
        _ => '设置区打开 $n 次',
      };

  String eggSelfViewTips(int n) => switch (lang) {
        AppLang.zhTW => '提示輪播過 $n 條',
        AppLang.en => '$n tips rotated',
        _ => '贴士轮播过 $n 条',
      };

  String eggSelfViewDays(int n) => switch (lang) {
        AppLang.zhTW => '資料從未離開本機的第 $n 天',
        AppLang.en => 'Day $n with all data kept on this machine',
        _ => '数据从未离开本机的第 $n 天',
      };

  String eggSelfViewInstallAt(String date) => switch (lang) {
        AppLang.zhTW => '首次安裝於 $date',
        AppLang.en => 'First installed on $date',
        _ => '首次安装于 $date',
      };

  String eggLateNight(int hour, int minute) {
    final mm = minute.toString().padLeft(2, '0');
    return switch (lang) {
      AppLang.zhTW => '現在是凌晨 $hour 點 $mm 分。問記在替你數著，但沒人替你睡覺。',
      AppLang.en => 'It is $hour:$mm at night. Wenji is counting for you, but nobody is sleeping for you.',
      _ => '现在是凌晨 $hour 点 $mm 分。问记在替你数着，但没人替你睡觉。',
    };
  }

  String milestoneText(String value) => switch (value) {
        '100' => milestone100,
        '500' => milestone500,
        '1000' => milestone1000,
        _ => milestone100,
      };

  String get eggDataTitle => _t('eggDataTitle');
  String get eggDataStorage => _t('eggDataStorage');
  String get eggDataRead => _t('eggDataRead');
  String get eggDataNetwork => _t('eggDataNetwork');
  String get eggDataDelete => _t('eggDataDelete');
  String get eggDataOpenDir => _t('eggDataOpenDir');
  String get eggGeoTitle => _t('eggGeoTitle');
  String get eggGeoNote => _t('eggGeoNote');
  String get eggTimelineTitle => _t('eggTimelineTitle');
  String get eggTimelineNote => _t('eggTimelineNote');
  String get eggPanelTitle => _t('eggPanelTitle');
  String get eggPanelFound => _t('eggPanelFound');
  String get eggPanelRevealed => _t('eggPanelRevealed');
  String get eggPanelKnown => _t('eggPanelKnown');
  String get eggPanelUnknown => _t('eggPanelUnknown');
  String get eggPanelReset => _t('eggPanelReset');
  String get eggPanelClose => _t('eggPanelClose');

  String get exportData => _t('exportData');
  String get exportCsvItem => _t('exportCsvItem');
  String get copyWeekly => _t('copyWeekly');
  String get weeklyCopied => _t('weeklyCopied');
  String get backupData => _t('backupData');
  String get restoreData => _t('restoreData');
  String get restoreNoVersionPrompt => _t('restoreNoVersionPrompt');

  String restoreOldPrompt(String version) =>
      _t('restoreOldPrompt').replaceAll('{version}', version);
  String get restoreRestart => _t('restoreRestart');
  String get aliasEntry => _t('aliasEntry');
  String get hotkeyHint => _t('hotkeyHint');
  String get restRemindEnabled => _t('restRemindEnabled');
  String get restRemindMinutes => _t('restRemindMinutes');
  String get pomodoroEnabled => _t('pomodoroEnabled');
  String get pomodoroMinutes => _t('pomodoroMinutes');
  String get weeklyTitle => _t('weeklyTitle');
  String get weeklyInput => _t('weeklyInput');
  String get weeklyWait => _t('weeklyWait');
  String get weeklyTop => _t('weeklyTop');
  String get weeklyEmpty => _t('weeklyEmpty');
  String get heatmapTitle => _t('heatmapTitle');
  String get weekCompareSame => _t('weekCompareSame');
  String get weekNoData => _t('weekNoData');
  String get dailyGoal => _t('dailyGoal');
  String get guideTitle6 => _t('guideTitle6');
  String get guideTitle7 => _t('guideTitle7');
  String get guideBody6 => _t('guideBody6');
  String get guideBody7 => _t('guideBody7');
  String get featExportTitle => _t('featExportTitle');
  String get featExportDesc => _t('featExportDesc');
  String get featRestTitle => _t('featRestTitle');
  String get featRestDesc => _t('featRestDesc');
  String get featHeatmapTitle => _t('featHeatmapTitle');
  String get featHeatmapDesc => _t('featHeatmapDesc');
  String get featHotkeyTitle => _t('featHotkeyTitle');
  String get featHotkeyDesc => _t('featHotkeyDesc');

  String streakLine(int days) => switch (lang) {
        AppLang.zhTW => '連續 $days 天達成',
        AppLang.en => '$days-day streak',
        _ => '连续 $days 天达成',
      };

  String weekCompareMore(int hours, int minutes) => switch (lang) {
        AppLang.zhTW => '本週比上週多 $hours 小時 $minutes 分',
        AppLang.en => 'This week: $hours h $minutes min more than last week',
        _ => '本周比上周多 $hours 小时 $minutes 分',
      };

  String weekCompareLess(int hours, int minutes) => switch (lang) {
        AppLang.zhTW => '本週比上週少 $hours 小時 $minutes 分',
        AppLang.en => 'This week: $hours h $minutes min less than last week',
        _ => '本周比上周少 $hours 小时 $minutes 分',
      };

  String startupLine(int days, int hours) => switch (lang) {
        AppLang.zhTW => '離開 $days 天，上次累計 $hours 小時',
        AppLang.en => 'Away for $days days; last total $hours hours',
        _ => '离开 $days 天，上次累计 $hours 小时',
      };

  String restBubble(int minutes) => switch (lang) {
        AppLang.zhTW => '已連續 $minutes 分鐘，起來走兩步',
        AppLang.en => 'You have typed for $minutes minutes straight. Get up and move.',
        _ => '已连续 $minutes 分钟，起来走两步',
      };

  String pomodoroBubble(int segment) => switch (lang) {
        AppLang.zhTW => '第 $segment 段完成，休息 5 分鐘',
        AppLang.en => 'Segment $segment complete. Take a 5-minute break.',
        _ => '第 $segment 段完成，休息 5 分钟',
      };

  String weeklyCompare(int inputDelta, int waitDelta) => switch (lang) {
        AppLang.zhTW => '與上週相比：輸入 $inputDelta%，等待 $waitDelta%',
        AppLang.en => 'Vs last week: input $inputDelta%, wait $waitDelta%',
        _ => '与上周相比：输入 $inputDelta%，等待 $waitDelta%',
      };
  String get eggPanelResetConfirm => _t('eggPanelResetConfirm');

  String eggName(int id) => switch (id) {
        1 => _t('eggName1'),
        2 => _t('eggName2'),
        3 => _t('eggName3'),
        4 => _t('eggName4'),
        5 => _t('eggName5'),
        6 => _t('eggName6'),
        7 => _t('eggName7'),
        _ => _t('eggName8'),
      };

  String eggHint(int id) => switch (id) {
        1 => _t('eggHint1'),
        2 => _t('eggHint2'),
        3 => _t('eggHint3'),
        4 => _t('eggHint4'),
        5 => _t('eggHint5'),
        6 => _t('eggHint6'),
        7 => _t('eggHint7'),
        _ => _t('eggHint8'),
      };

  String eggPanelIndependent(int n) => switch (lang) {
        AppLang.zhTW => '獨立發現 $n / 8',
        AppLang.en => 'Found independently $n / 8',
        _ => '独立发现 $n / 8',
      };

  String eggGeoHours(int hours, int minutes) => switch (lang) {
        AppLang.zhTW => '累計輸入 $hours 小時 $minutes 分鐘',
        AppLang.en => 'Total input $hours h $minutes min',
        _ => '累计输入 $hours 小时 $minutes 分钟',
      };

  String eggGeoEast(double degrees, double km) => switch (lang) {
        AppLang.zhTW => '向東 ${degrees.toStringAsFixed(1)} 度、約 ${km.toStringAsFixed(1)} 公里',
        AppLang.en => 'East ${degrees.toStringAsFixed(1)} degrees, about ${km.toStringAsFixed(1)} km',
        _ => '向东 ${degrees.toStringAsFixed(1)} 度、约 ${km.toStringAsFixed(1)} 公里',
      };

  String eggGeoOrbit(int circles, double rest, double landing) => switch (lang) {
        AppLang.zhTW =>
          '繞地球 $circles 圈又 ${rest.toStringAsFixed(1)} 度，落點 ${landing.toStringAsFixed(1)}°E',
        AppLang.en =>
          '$circles orbits plus ${rest.toStringAsFixed(1)} degrees, landing ${landing.toStringAsFixed(1)}E',
        _ => '绕地球 $circles 圈又 ${rest.toStringAsFixed(1)} 度，落点 ${landing.toStringAsFixed(1)}°E',
      };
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
  String get tipsPlaceholder => _t('tipsPlaceholder');
  String get settingLanguageSection => _t('settingLanguageSection');
  String get languageOptionZhCN => _t('languageOptionZhCN');
  String get languageOptionZhTW => _t('languageOptionZhTW');
  String get languageOptionEn => _t('languageOptionEn');
  String get targetPrefix => _t('targetPrefix');
  String get targetNoneHint => _t('targetNoneHint');
  String get settingBindWindow => _t('settingBindWindow');
  String get settingRemoveBinding => _t('settingRemoveBinding');
  String get settingAutostartHint => _t('settingAutostartHint');
  String get portableAutostartHint => _t('portableAutostartHint');
  String get trayUnavailableHint => _t('trayUnavailableHint');
  String get allowedTipDetail => _t('allowedTipDetail');

  String millisecondsValue(int value) =>
      lang == AppLang.en ? '$value ms' : '$value 毫秒';
  String secondsValue(int value) =>
      lang == AppLang.en ? '$value s' : '$value 秒';
  String minutesValue(int value) => switch (lang) {
        AppLang.zhTW => '$value 分鐘',
        AppLang.en => '$value min',
        _ => '$value 分钟',
      };

  /// 时长：小于 1 分钟按秒，否则到分钟，超过 1 小时带小时。
  String duration(int millis) {
    final safe = millis < 0 ? 0 : millis;
    final seconds = (safe + 500) ~/ 1000;
    if (seconds < 60) return secondsValue(seconds);
    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;
    final restSeconds = seconds % 60;
    if (hours > 0) {
      return switch (lang) {
        AppLang.zhTW => '$hours 小時 $minutes 分',
        AppLang.en => '$hours h $minutes min',
        _ => '$hours 小时 $minutes 分',
      };
    }
    return switch (lang) {
      AppLang.zhTW => '$minutes 分 $restSeconds 秒',
      AppLang.en => '$minutes min $restSeconds s',
      _ => '$minutes 分 $restSeconds 秒',
    };
  }

  String appCount(int count) => switch (lang) {
        AppLang.zhTW => '$count 個',
        AppLang.en => '$count apps',
        _ => '$count 个',
      };

  String get bindingMatchMode => switch (lang) {
        AppLang.zhTW => '匹配方式',
        AppLang.en => 'Match by',
        _ => '匹配方式',
      };
  String get bindingByExe => switch (lang) {
        AppLang.zhTW => '按行程',
        AppLang.en => 'Process',
        _ => '按进程',
      };
  String get bindingByTitle => switch (lang) {
        AppLang.zhTW => '按標題關鍵字',
        AppLang.en => 'Title keyword',
        _ => '按标题关键字',
      };
  String bindingTypeLabel(String id) =>
      id == 'title' ? bindingByTitle : bindingByExe;
  String get bindingPatternLabel => switch (lang) {
        AppLang.zhTW => '匹配字串',
        AppLang.en => 'Pattern',
        _ => '匹配串',
      };
  String get bindingAppKeyLabel => switch (lang) {
        AppLang.zhTW => '應用標識 appKey',
        AppLang.en => 'App key',
        _ => '应用标识 appKey',
      };
  String get bindingNameLabel => switch (lang) {
        AppLang.zhTW => '顯示名稱',
        AppLang.en => 'Display name',
        _ => '显示名称',
      };
  String get bindingUnknownProcess => switch (lang) {
        AppLang.zhTW => '未知行程',
        AppLang.en => 'Unknown process',
        _ => '未知进程',
      };
  String get bindingCancel => switch (lang) {
        AppLang.zhTW => '取消',
        AppLang.en => 'Cancel',
        _ => '取消',
      };
  String get bindingConfirm => switch (lang) {
        AppLang.zhTW => '確認',
        AppLang.en => 'Confirm',
        _ => '确认',
      };
  String bindingDialogTitle(int count) => switch (lang) {
        AppLang.zhTW => '綁定視窗 · 共 $count 個',
        AppLang.en => 'Bind a window · $count available',
        _ => '绑定窗口 · 共 $count 个',
      };
  String get bindingNoWindows => switch (lang) {
        AppLang.zhTW => '目前沒有可綁定的可見視窗。',
        AppLang.en => 'No visible windows to bind.',
        _ => '当前没有可绑定的可见窗口。',
      };

  String get trayShowSummary => switch (lang) {
        AppLang.zhTW => '今日速覽',
        AppLang.en => 'Today at a glance',
        _ => '今日速览',
      };
  String get trayPause => switch (lang) {
        AppLang.zhTW => '暫停記錄',
        AppLang.en => 'Pause tracking',
        _ => '暂停记录',
      };
  String get trayResume => switch (lang) {
        AppLang.zhTW => '恢復記錄',
        AppLang.en => 'Resume tracking',
        _ => '恢复记录',
      };
  String get trayOpenData => switch (lang) {
        AppLang.zhTW => '開啟資料目錄',
        AppLang.en => 'Open data folder',
        _ => '打开数据目录',
      };
  String get trayExit => switch (lang) {
        AppLang.zhTW => '退出問記',
        AppLang.en => 'Quit wenji',
        _ => '退出问记',
      };
  String get traySilent => switch (lang) {
        AppLang.zhTW => '靜默啟動',
        AppLang.en => 'Silent start',
        _ => '静默启动',
      };
  String get backupFailed => switch (lang) {
        AppLang.zhTW => '備份失敗',
        AppLang.en => 'Backup failed',
        _ => '备份失败',
      };
  String get restoreFailed => switch (lang) {
        AppLang.zhTW => '恢復失敗',
        AppLang.en => 'Restore failed',
        _ => '恢复失败',
      };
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
  String get settingWebAiDetection => _t('settingWebAiDetection');
  String get hintWebAiDetection => _t('hintWebAiDetection');
  String get annualReportEntry => _t('annualReportEntry');
  String get annualReportTitle => _t('annualReportTitle');
  String get annualLoading => _t('annualLoading');
  String get annualEmpty => _t('annualEmpty');
  String get annualTotalInput => _t('annualTotalInput');
  String get annualTotalWait => _t('annualTotalWait');
  String get annualActiveDays => _t('annualActiveDays');
  String get annualBestDay => _t('annualBestDay');
  String get annualAvgPerDay => _t('annualAvgPerDay');
  String get annualInputRatio => _t('annualInputRatio');
  String get annualTopApps => _t('annualTopApps');
  String get annualRank => _t('annualRank');
  String get annualBestHour => _t('annualBestHour');
  String get annualBestWeekday => _t('annualBestWeekday');
  String get annualHourChart => _t('annualHourChart');
  String get annualShareImage => _t('annualShareImage');
  String get annualSaved => _t('annualSaved');
  String get annualCurrentStreak => _t('annualCurrentStreak');
  String get annualLongestStreak => _t('annualLongestStreak');
  String get annualStreakUnit => _t('annualStreakUnit');
  String weekdayName(int w) => switch (w) {
        1 => _t('annualWeekdays'),
        2 => _t('annualWeekdays2'),
        3 => _t('annualWeekdays3'),
        4 => _t('annualWeekdays4'),
        5 => _t('annualWeekdays5'),
        6 => _t('annualWeekdays6'),
        7 => _t('annualWeekdays7'),
        _ => _t('annualWeekdays'),
      };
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
  String get settingSkinSection => _t('settingSkinSection');
  String get settingLayoutSection => _t('settingLayoutSection');
  String get skinAurora => _t('skinAurora');
  String get skinRose => _t('skinRose');
  String get skinStarry => _t('skinStarry');
  String get skinPureBlack => _t('skinPureBlack');
  String get skinPureWhite => _t('skinPureWhite');
  String get layoutLandscape => _t('layoutLandscape');
  String get layoutPortrait => _t('layoutPortrait');
  String get guideAppearanceHint => _t('guideAppearanceHint');

  /// 主题皮肤名按 id 取，新增皮肤时与 AppSkin.values 保持一致。
  String skinLabel(String id) => switch (id) {
        'rose' => skinRose,
        'starry' => skinStarry,
        'pureBlack' => skinPureBlack,
        'pureWhite' => skinPureWhite,
        _ => skinAurora,
      };

  String layoutLabel(String id) =>
      id == 'portrait' ? layoutPortrait : layoutLandscape;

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

  String builtInAppsLine(int count, String names) => lang == AppLang.en
      ? '$builtInAppsHint$count: $names'
      : '$builtInAppsHint$count：$names';

  String pageCounter(int page) => '${page + 1}/8';

  String guideTitle(int page) => switch (page) {
        0 => guideTitle1,
        1 => guideTitle2,
        2 => guideTitle3,
        3 => guideTitle4,
        4 => guideTitle5,
        5 => guideTitle6,
        6 => guideTitle7,
        _ => _t('guideTitle8'),
      };

  String guideBody(int page) => switch (page) {
        0 => guideBody1,
        1 => guideBody2,
        2 => guideBody3,
        3 => guideBody4,
        4 => guideBody5,
        5 => guideBody6,
        6 => guideBody7,
        _ => _t('guideBody8'),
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
