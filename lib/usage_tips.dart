/// 本地静态使用贴士。
///
/// 全部为写死在代码里的文本，不联网、不写 config、不参与任何持久化。
/// appKey 与 models.dart 的 kBuiltInAiApps 对应：豆包=doubao、DeepSeek=dsh、
/// Kimi=kimi、通义千问=qwenwork、腾讯元宝=yuanbao；通用用 generic。
/// 每组都提供 zhCN / zhTW / en 三份，按 config.lang 现取。
class UsageTip {
  const UsageTip({required this.appKey, required this.text});

  final String appKey;
  final String text;
}

const Map<String, Map<String, List<String>>> _tipTexts =
    <String, Map<String, List<String>>>{
  'doubao': <String, List<String>>{
    'zhCN': <String>[
      '上传文档后必须补一句明确指令，只发文件不说明需求时不会主动解析。',
      '单次上传建议控制在 20MB 以内，超大文档先拆分再分次上传更稳。',
      '语音输入适合口述长需求，说完先用键盘改错字再发送，准确率更高。',
      '图片可以直接问「这张图反映了什么趋势」或「把图中文字提取出来」，不必手抄。',
      '表格类问题要求它把计算过程逐步列出，方便自己核对每一步。',
      '拿到结果后继续说「把上面结论整理成 300 字汇报稿」，同一对话会沿用已上传文件，不必重传。',
      '语音通话适合双手不便时使用，结束后对话记录会以文字保留，可回看追问。',
    ],
    'zhTW': <String>[
      '上傳文件後必須補一句明確指令，只傳檔案不說明需求時不會主動解析。',
      '單次上傳建議控制在 20MB 以內，超大檔案先拆分再分次上傳更穩。',
      '語音輸入適合口述長需求，說完先用鍵盤改錯字再傳送，準確率更高。',
      '圖片可以直接問「這張圖反映了什麼趨勢」或「把圖中文字擷取出來」，不必手抄。',
      '表格類問題要求它把計算過程逐步列出，方便自己核對每一步。',
      '拿到結果後繼續說「把上面結論整理成 300 字報告稿」，同一對話會沿用已上傳檔案，不必重傳。',
      '語音通話適合雙手不便時使用，結束後對話紀錄會以文字保留，可回看追問。',
    ],
    'en': <String>[
      'After uploading a document, add a clear instruction; sending a file alone will not trigger analysis.',
      'Keep single uploads under 20 MB; split very large documents and upload them in parts for better reliability.',
      'Voice input works well for long requests; fix any errors with the keyboard before sending for better accuracy.',
      'For images, ask "What trend does this chart show" or "Extract the text from this image" instead of copying by hand.',
      'For table questions, ask it to show each calculation step so you can verify the result.',
      'Follow up with "Turn the above into a 300-word report"; the same conversation keeps the uploaded file, so there is no need to re-upload.',
      'Voice calls are handy when your hands are busy; the conversation is kept as text afterwards so you can review it.',
    ],
  },
  'dsh': <String, List<String>>{
    'zhCN': <String>[
      '上传文件需先切到深度思考模式并关闭联网搜索，否则附件按钮不可点。',
      '「深度思考」与「联网搜索」不能同时用，要读文件就先关搜索。',
      '修改已发出的提问会形成分支，用回复下方的数字箭头可在不同版本间切换。',
      '网页版可一次导出全部历史对话，重要推理结论建议导出留档。',
      '回复下方的硬币图标可查看本轮 token 用量、单价与上下文占用。',
      '上传文件单个体积需在 100MB 以内，超出先压缩或拆分。',
    ],
    'zhTW': <String>[
      '上傳檔案需先切到深度思考模式並關閉網路搜尋，否則附件按鈕不可點。',
      '「深度思考」與「網路搜尋」不能同時使用，要讀檔案就先關閉搜尋。',
      '修改已傳送的提問會形成分支，用回覆下方的數字箭頭可在不同版本間切換。',
      '網頁版可一次匯出全部歷史對話，重要推理結論建議匯出留檔。',
      '回覆下方的硬幣圖示可查看本輪 token 用量、單價與上下文佔用。',
      '上傳檔案單一體積需在 100MB 以內，超出先壓縮或拆分。',
    ],
    'en': <String>[
      'Switch to deep thinking mode and turn off web search before uploading a file, otherwise the attachment button stays disabled.',
      'Deep thinking and web search cannot be used together; turn off search when you need to read a file.',
      'Editing a sent question creates a branch; use the numbered arrows below the reply to switch between versions.',
      'The web app can export all conversations at once; export important conclusions for your records.',
      'The coin icon below a reply shows token usage, unit price and context usage for that turn.',
      'Keep each uploaded file under 100 MB; compress or split larger files first.',
    ],
  },
  'kimi': <String, List<String>>{
    'zhCN': <String>[
      '一次上传 5 到 30 份文档让它做跨文档对比、汇总或找差异，比逐段粘贴更有效。',
      '直接把网页链接粘进对话框即可自动抓取正文，省去复制全文。',
      '长思考模式适合数学、代码、案例分析，日常写作不必开启，速度更快。',
      '左侧 Kimi+ 有大量预设智能体，不会写提示词时先用现成的再改。',
      '文件很长时先要一份分节结构化摘要，再针对某一节深入提问。',
      '切换到完全无关的新任务时新开会话，避免旧背景干扰回答。',
    ],
    'zhTW': <String>[
      '一次上傳 5 到 30 份文件讓它做跨文件比對、彙總或找差異，比逐段貼上更有效。',
      '直接把網頁連結貼進對話框即可自動擷取正文，省去複製全文。',
      '長思考模式適合數學、程式碼、案例分析，日常寫作不必開啟，速度更快。',
      '左側 Kimi+ 有大量預設智能體，不會寫提示詞時先用現成的再改。',
      '檔案很長時先要一份分節結構化摘要，再針對某一節深入提問。',
      '切換到完全無關的新任務時新開工作階段，避免舊背景干擾回答。',
    ],
    'en': <String>[
      'Upload 5 to 30 documents at once for cross-document comparison, summarization or diffing; it works better than pasting sections one by one.',
      'Paste a web link into the chat to fetch the article text automatically instead of copying it all.',
      'Extended thinking suits math, code and case analysis; leave it off for everyday writing to get faster replies.',
      'Kimi+ on the left has many ready-made agents; start with one and edit it if you are new to prompts.',
      'For very long files, ask for a structured section-by-section summary first, then dive into one section.',
      'Start a new conversation for an unrelated task so old context does not colour the answer.',
    ],
  },
  'qwenwork': <String, List<String>>{
    'zhCN': <String>[
      '上传后先让它复述文件主题与结构，确认读到的内容与预期一致。',
      '明确说「只依据上传的文件回答，文件里没有的内容直接说没有」，可减少凭空补充。',
      '只关心部分内容时直接点名第几章或附录，比让它通读再筛选更准。',
      '简单任务用默认上下文即可，长文档再开大上下文，可减少等待时间。',
      '要表格就明确说要表格，要清单就说要清单，输出形态先说清可省一轮追问。',
    ],
    'zhTW': <String>[
      '上傳後先讓它複述檔案主題與結構，確認讀到的內容與預期一致。',
      '明確說「只依據上傳的檔案回答，檔案裡沒有的內容直接說沒有」，可減少憑空補充。',
      '只關心部分內容時直接點名第幾章或附錄，比讓它通讀再篩選更準。',
      '簡單任務用預設上下文即可，長文件再開大上下文，可減少等待時間。',
      '要表格就明確說要表格，要清單就說要清單，輸出形態先說清可省一輪追問。',
    ],
    'en': <String>[
      'After uploading, ask it to restate the topic and structure so you can confirm it read what you expected.',
      'Say "Answer only from the uploaded file and say when something is not in it" to reduce invented details.',
      'If you only care about part of a file, name the chapter or appendix instead of asking it to scan everything.',
      'Use the default context for simple tasks and a larger context only for long documents to cut waiting time.',
      'Ask explicitly for a table or a list; stating the output format up front saves a follow-up round.',
    ],
  },
  'yuanbao': <String, List<String>>{
    'zhCN': <String>[
      '混元与 DeepSeek 双模型可切换，写作与文档处理用混元，推理与代码用 DeepSeek。',
      '「快速回答」与「深度思考」两档按任务选，轻量问答用快速档更省等待。',
      '在微信内可直接唤起，公众号长文场景顺手。',
      '输入「总结本周工作重点」可生成含进度、问题与方案的结构化周报。',
    ],
    'zhTW': <String>[
      '混元與 DeepSeek 雙模型可切換，寫作與文件處理用混元，推理與程式碼用 DeepSeek。',
      '「快速回答」與「深度思考」兩檔按任務選，輕量問答用快速檔更省等待。',
      '在微信內可直接喚起，公眾號長文場景順手。',
      '輸入「總結本週工作重點」可產生含進度、問題與方案的結構化週報。',
    ],
    'en': <String>[
      'Switch between Hunyuan and DeepSeek: use Hunyuan for writing and documents, DeepSeek for reasoning and code.',
      'Choose between Quick Answer and Deep Thinking by task; Quick Answer saves time for light questions.',
      'It can be opened directly inside WeChat, which is handy for long official-account articles.',
      'Type "Summarize this week\'s key work" to get a structured weekly report with progress, issues and plans.',
    ],
  },
  'generic': <String, List<String>>{
    'zhCN': <String>[
      '提问时把背景、目标、输出格式一次写清，能显著减少来回追问。',
      '长文档先要一份目录级摘要，确认方向对后再逐节追问细节。',
      '涉及计算的回答，要求它列出每一步过程，方便自己核对。',
      '重要结论要求它指出原文位置或页码，便于溯源核对。',
      '同一话题先交代完整背景，后续用自然追问迭代，比反复重写长提示词更省力。',
      '上传含身份证、银行卡、密码等敏感信息的文件前先脱敏。',
    ],
    'zhTW': <String>[
      '提問時把背景、目標、輸出格式一次寫清，能顯著減少來回追問。',
      '長文件先要一份目錄級摘要，確認方向對後再逐節追問細節。',
      '涉及計算的回答，要求它列出每一步過程，方便自己核對。',
      '重要結論要求它指出原文位置或頁碼，便於溯源核對。',
      '同一話題先交代完整背景，後續用自然追問迭代，比反覆重寫長提示詞更省力。',
      '上傳含身分證、銀行卡、密碼等敏感資訊的檔案前先脫敏。',
    ],
    'en': <String>[
      'State the background, goal and output format in one prompt to cut down on follow-up questions.',
      'For long documents, ask for a table-of-contents level summary first, then drill into sections.',
      'For answers involving calculations, ask it to show every step so you can check the result.',
      'For key conclusions, ask it to point to the source location or page number so you can verify them.',
      'Give the full background once, then iterate with natural follow-ups instead of rewriting long prompts.',
      'Redact sensitive details such as ID numbers, bank cards and passwords before uploading a file.',
    ],
  },
};

List<String> _textsFor(Map<String, List<String>> byLang, String lang) =>
    byLang[lang] ?? byLang['zhCN']!;

List<UsageTip> _tipsFor(
  String appKey,
  Map<String, List<String>> byLang,
  String lang,
) => <UsageTip>[
      for (final text in _textsFor(byLang, lang))
        UsageTip(appKey: appKey, text: text),
    ];

/// 指定语言的全部贴士平坦列表，按应用分组顺序排列。
List<UsageTip> usageTipsFor(String lang) => <UsageTip>[
      for (final entry in _tipTexts.entries)
        ..._tipsFor(entry.key, entry.value, lang),
    ];

/// 指定语言、按真实 appKey 聚合的贴士，供「全部」面板与候选池使用。
Map<String, List<UsageTip>> allSoftTipsFor(String lang) =>
    <String, List<UsageTip>>{
      for (final entry in _tipTexts.entries)
        entry.key: _tipsFor(entry.key, entry.value, lang),
    };

/// 指定语言的通用贴士。
List<String> genericTipsFor(String lang) =>
    _textsFor(_tipTexts['generic']!, lang);

/// 由当日数据派生、按语言返回的贴士。
String waitHeavyTip(String lang) => switch (lang) {
      'en' =>
        'Wait time is much longer than input time; try writing a complete request at once instead of asking many follow-ups.',
      'zhTW' => '等待時間明顯多於輸入時間，表示多輪追問偏多，建議一次把需求寫清楚。',
      _ => '等待时长明显多于输入时长，说明多轮追问偏多，建议一次性把需求写清',
    };

String longUseTip(String lang, int minutes) => switch (lang) {
      'en' =>
        'You have used this app for $minutes minutes straight; take a short break and move around.',
      'zhTW' => '已連續使用 $minutes 分鐘，建議起身活動一下',
      _ => '已连续使用 $minutes 分钟，建议起身活动',
    };

/// 简体兜底常量：保留给不随语言变化的历史调用点使用。
final List<UsageTip> kUsageTips = usageTipsFor('zhCN');
final List<String> kGenericTips = genericTipsFor('zhCN');
final Map<String, List<UsageTip>> kAllSoftTips = allSoftTipsFor('zhCN');
