/// 本地静态使用贴士。
///
/// 全部为写死在代码里的文本，不联网、不写 config、不参与任何持久化。
/// appKey 与 models.dart 的 kBuiltInAiApps 对应；每组都提供
/// zhCN / zhTW / en 三份，按 config.lang 现取。
///
/// v2.4 起覆盖全部内置应用与网页版 appKey；[tipsForApp] 对没有专属贴士的
/// 应用（含用户自定义绑定）也会生成带应用名的通用贴士，保证任何用户都能
/// 看到「自己正在用的那个 AI」的贴士。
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
  // ---- v2.4 新增：覆盖其余内置应用与网页版 -------------------------------
  'ernie': <String, List<String>>{
    'zhCN': <String>[
      '中文材料先让它给要点，再让它按公文或汇报格式重排，比直接要求成稿更稳。',
      '提问时写清时间范围与地区口径，中文数据类问题能少一次返工。',
      '涉及图表时要求先给数据表再给结论，方便自己核对数字。',
    ],
    'zhTW': <String>[
      '中文資料先讓它給重點，再讓它按公文或報告格式重排，比直接要求成稿更穩。',
      '提問時寫清時間範圍與地區口徑，中文數據類問題能少一次返工。',
      '涉及圖表時要求先給資料表再給結論，方便自己核對數字。',
    ],
    'en': <String>[
      'For Chinese material, ask for key points first, then have them rearranged into a report format instead of requesting a finished draft at once.',
      'State the time range and regional scope in the prompt to avoid a rework on data questions.',
      'When charts are involved, ask for the data table before the conclusion so you can check the numbers.',
    ],
  },
  'chatglm': <String, List<String>>{
    'zhCN': <String>[
      '长文先让它列提纲，确认结构后再逐段展开，输出更可控。',
      '要求「先给结论，再给三条依据」，回答会更紧凑好扫读。',
      '同一话题追问时直接引用上一轮的编号，不必重贴整段背景。',
    ],
    'zhTW': <String>[
      '長文先讓它列大綱，確認結構後再逐段展開，輸出更可控。',
      '要求「先給結論，再給三點依據」，回答會更緊湊好掃讀。',
      '同一話題追問時直接引用上一輪的編號，不必重貼整段背景。',
    ],
    'en': <String>[
      'For long writing, ask for an outline first and expand section by section once the structure looks right.',
      'Ask for "the conclusion first, then three supporting points" to get a compact, scannable answer.',
      'On follow-ups, refer to the numbering from the previous reply instead of pasting the whole background again.',
    ],
  },
  'bigmodel': <String, List<String>>{
    'zhCN': <String>[
      '控制台里先确认当前选中的模型与计费单价，再开始批量调试，避免跑完才发现用错模型。',
      '把常用参数（temperature、max_tokens）写成同一份测试集，换模型时结果才有可比性。',
      '重要调用把请求 ID 与返回内容一起留存，排查问题比只看报错快得多。',
    ],
    'zhTW': <String>[
      '控制台裡先確認目前選取的模型與計費單價，再開始大量除錯，避免跑完才發現用錯模型。',
      '把常用參數（temperature、max_tokens）寫成同一份測試集，換模型時結果才有可比性。',
      '重要呼叫把請求 ID 與回傳內容一起留存，排查問題比只看錯誤訊息快得多。',
    ],
    'en': <String>[
      'In the console, confirm the selected model and its price before running a batch, so you do not discover a wrong model afterwards.',
      'Keep a fixed test set with the same temperature and max_tokens when comparing models, otherwise the results are not comparable.',
      'Log the request ID together with the response for important calls; it makes troubleshooting far faster than reading the error alone.',
    ],
  },
  'metaso': <String, List<String>>{
    'zhCN': <String>[
      '搜索类问题让它列出来源链接与发布时间，结论才好溯源。',
      '学术场景先限定「近三年、同行评审」，再让它归纳，能减少无关结果。',
      '需要成稿时先要一份带引用的大纲，再按小节补内容。',
    ],
    'zhTW': <String>[
      '搜尋類問題讓它列出來源連結與發布時間，結論才好溯源。',
      '學術場景先限定「近三年、同儕審查」，再讓它歸納，能減少無關結果。',
      '需要成稿時先要一份附引用的大綱，再按小節補內容。',
    ],
    'en': <String>[
      'For research questions, ask for source links and publication dates so conclusions are traceable.',
      'For academic work, narrow to the last three years and peer-reviewed sources before asking for a synthesis.',
      'When you need a draft, ask for an outline with citations first, then fill in each section.',
    ],
  },
  'yuewen': <String, List<String>>{
    'zhCN': <String>[
      '长文件先问「这份材料分成几部分、各自讲什么」，再定位需要的段落。',
      '要改写时明确说明保留哪些原句，避免整段被重写。',
      '结论类回答让它标出依据段落，方便回原文核对。',
    ],
    'zhTW': <String>[
      '長檔案先問「這份材料分成幾部分、各自講什麼」，再定位需要的段落。',
      '要改寫時明確說明保留哪些原句，避免整段被重寫。',
      '結論類回答讓它標出依據段落，方便回原文核對。',
    ],
    'en': <String>[
      'For a long file, first ask how many parts it has and what each covers, then jump to the section you need.',
      'When asking for a rewrite, name the sentences that must be kept so the whole passage is not replaced.',
      'For conclusions, ask it to mark the supporting passages so you can check them against the source.',
    ],
  },
  'hailuo': <String, List<String>>{
    'zhCN': <String>[
      '生成前把主体、动作、镜头与时长一次写清，比反复微调省次数。',
      '语音类任务先给一段参考文本，再说明语气与语速，输出更接近预期。',
      '成片前先出低分辨率预览，确认构图再拉高画质。',
    ],
    'zhTW': <String>[
      '生成前把主體、動作、鏡頭與時長一次寫清，比反覆微調省次數。',
      '語音類任務先給一段參考文字，再說明語氣與語速，輸出更接近預期。',
      '成片前先出低解析度預覽，確認構圖再拉高畫質。',
    ],
    'en': <String>[
      'Write the subject, action, camera and duration in one prompt; it saves more retries than small tweaks.',
      'For voice work, give a reference passage first, then describe tone and pace.',
      'Preview at low resolution to confirm the composition before rendering at full quality.',
    ],
  },
  'cherry studio': <String, List<String>>{
    'zhCN': <String>[
      '先在同一问题下切换模型对比答案，再固定常用的那一个，省得反复改配置。',
      '本地知识库导入后先做一次检索测试，确认能命中再开始正式提问。',
      '给不同用途建独立助手并分别设系统提示词，比一个会话里反复切换更省心。',
    ],
    'zhTW': <String>[
      '先在同一問題下切換模型比對答案，再固定常用的那一個，省得反覆改設定。',
      '本機知識庫匯入後先做一次檢索測試，確認能命中再開始正式提問。',
      '給不同用途建立獨立助理並分別設系統提示詞，比一個工作階段裡反覆切換更省心。',
    ],
    'en': <String>[
      'Compare models on the same question first, then settle on one instead of changing settings over and over.',
      'After importing a local knowledge base, run one retrieval test before relying on it for real questions.',
      'Create separate assistants with their own system prompts for different tasks instead of switching inside one chat.',
    ],
  },
  'chatbox': <String, List<String>>{
    'zhCN': <String>[
      '把不同模型的会话分开存，回头找结论时不用翻一整段混答。',
      '常用提示词存成模板，换模型时只改变量名即可复用。',
      '本地保存的对话定期导出一份，换电脑时不会丢。',
    ],
    'zhTW': <String>[
      '把不同模型的對話分開存，回頭找結論時不用翻一整段混答。',
      '常用提示詞存成範本，換模型時只改變數名稱即可重複使用。',
      '本機儲存的對話定期匯出一份，換電腦時不會遺失。',
    ],
    'en': <String>[
      'Keep separate conversations for different models so you do not have to dig through mixed replies later.',
      'Save frequent prompts as templates and only change the variables when switching models.',
      'Export locally stored chats periodically so they survive a machine change.',
    ],
  },
  'lm studio': <String, List<String>>{
    'zhCN': <String>[
      '加载模型前先看显存占用，8GB 显存优先选小参数量化版，别硬上大上下文。',
      '上下文长度按材料长度调，过大的上下文会明显拖慢首字响应。',
      '同一份提问在不同量化版本下跑一遍，再决定留哪一个常驻。',
    ],
    'zhTW': <String>[
      '載入模型前先看顯示記憶體占用，8GB 顯示記憶體優先選小參數量化版，別硬上大上下文。',
      '上下文長度依材料長度調整，過大的上下文會明顯拖慢首字回應。',
      '同一份提問在不同量化版本下跑一遍，再決定留哪一個常駐。',
    ],
    'en': <String>[
      'Check VRAM before loading a model; with 8 GB, prefer a smaller quantized build over a huge context.',
      'Set the context length to match your material; an oversized context slows down the first token noticeably.',
      'Run the same prompt across a few quantized builds before deciding which one to keep loaded.',
    ],
  },
  'ollama': <String, List<String>>{
    'zhCN': <String>[
      '本地模型常驻会占显存，用完及时停掉不用的模型，切换更利落。',
      '给常用模型写一份简短的 Modelfile，把系统提示词固定下来。',
      '首字慢多半是模型还在加载，第二次提问会快很多，别急着换模型。',
    ],
    'zhTW': <String>[
      '本機模型常駐會占用顯示記憶體，用完及時停掉不用的模型，切換更俐落。',
      '給常用模型寫一份簡短的 Modelfile，把系統提示詞固定下來。',
      '首字慢多半是模型還在載入，第二次提問會快很多，別急著換模型。',
    ],
    'en': <String>[
      'Loaded local models hold VRAM; stop unused ones when you are done so switching stays quick.',
      'Write a short Modelfile for your usual model to pin the system prompt.',
      'A slow first token usually means the model is still loading; the second prompt is much faster, so do not switch right away.',
    ],
  },
  'workbuddy': <String, List<String>>{
    'zhCN': <String>[
      '把任务目标、可用文件与验收标准一次交代清，Agent 少走一轮回头路。',
      '长任务中途先看它给出的计划，方向不对早打断，比等跑完再改省时间。',
      '涉及本地文件时明确说明允许改动的范围，避免误改其它目录。',
    ],
    'zhTW': <String>[
      '把任務目標、可用檔案與驗收標準一次交代清，Agent 少走一輪回頭路。',
      '長任務中途先看它給出的計畫，方向不對早點中斷，比等跑完再改省時間。',
      '涉及本機檔案時明確說明允許變動的範圍，避免誤改其它目錄。',
    ],
    'en': <String>[
      'State the goal, available files and acceptance criteria up front so the agent does not have to backtrack.',
      'For long tasks, review the plan midway and interrupt early if the direction is wrong rather than fixing a finished run.',
      'When local files are involved, say exactly which paths may be changed to avoid edits elsewhere.',
    ],
  },
  'trae': <String, List<String>>{
    'zhCN': <String>[
      '先让它复述要改的模块与影响范围，确认后再动代码，返工最少。',
      '把报错原文和最小复现步骤一起贴过去，比只说「跑不起来」有效得多。',
      '大改动拆成几轮提交式提问，每轮跑一遍再继续，方便定位是哪一步引入的问题。',
    ],
    'zhTW': <String>[
      '先讓它複述要改的模組與影響範圍，確認後再動程式碼，返工最少。',
      '把錯誤訊息原文與最小重現步驟一起貼過去，比只說「跑不起來」有效得多。',
      '大改動拆成幾輪提交式提問，每輪跑一遍再繼續，方便定位是哪一步引入問題。',
    ],
    'en': <String>[
      'Ask it to restate the module and the blast radius before editing code; that keeps rework to a minimum.',
      'Paste the exact error and a minimal reproduction instead of just saying "it does not run".',
      'Split large changes into reviewable rounds and run the code after each one so you know which step broke it.',
    ],
  },
  'deepseek': <String, List<String>>{
    'zhCN': <String>[
      '数学与代码题开深度思考，日常改写关掉，能明显少等一会儿。',
      '长推理让它先给思路再给答案，方便在中间发现方向不对。',
      '重要回答顺手导出或复制，网页刷新后不一定找得回。',
    ],
    'zhTW': <String>[
      '數學與程式題開深度思考，日常改寫關掉，能明顯少等一會兒。',
      '長推理讓它先給思路再給答案，方便在中間發現方向不對。',
      '重要回答順手匯出或複製，網頁重新整理後不一定找得回。',
    ],
    'en': <String>[
      'Turn on deep thinking for math and code, and off for everyday rewrites to cut the wait noticeably.',
      'For long reasoning, ask for the approach before the final answer so you can catch a wrong direction midway.',
      'Export or copy important answers; a page refresh may not bring them back.',
    ],
  },
  'chatgpt': <String, List<String>>{
    'zhCN': <String>[
      '在自定义指令里写清你的角色与输出偏好，之后不必每轮重复。',
      '长任务用「先列计划，等我确认再执行」，比一次生成到底更可控。',
      '需要固定格式时直接给一个示例，模型照着填比描述规则更准。',
    ],
    'zhTW': <String>[
      '在自訂指令裡寫清你的角色與輸出偏好，之後不必每輪重複。',
      '長任務用「先列計畫，等我確認再執行」，比一次產生到底更可控。',
      '需要固定格式時直接給一個範例，模型照著填比描述規則更準。',
    ],
    'en': <String>[
      'Put your role and output preferences in custom instructions so you do not repeat them every turn.',
      'For long tasks, ask for a plan first and wait for your confirmation; it is more controllable than generating everything at once.',
      'When you need a fixed format, give one example; models follow examples better than written rules.',
    ],
  },
  'claude': <String, List<String>>{
    'zhCN': <String>[
      '长材料直接整份贴进去，先让它给结构化摘要，再按章节追问。',
      '要可复用的成段内容就说「放到独立文件/画布」，后续修改不用重贴全文。',
      '把常用资料放进项目知识库，同一系列任务不必每轮重传。',
    ],
    'zhTW': <String>[
      '長材料直接整份貼進去，先讓它給結構化摘要，再按章節追問。',
      '要可重複使用的成段內容就說「放到獨立檔案／畫布」，後續修改不用重貼全文。',
      '把常用資料放進專案知識庫，同一系列任務不必每輪重傳。',
    ],
    'en': <String>[
      'Paste long material in full, ask for a structured summary first, then follow up chapter by chapter.',
      'For reusable blocks of content, ask for a separate artifact so later edits do not require reposting everything.',
      'Keep recurring reference material in a project so a series of tasks does not need re-uploading each time.',
    ],
  },
  'gemini': <String, List<String>>{
    'zhCN': <String>[
      '图片、表格与文字一起给时，明确说「先逐项核对再总结」，减少跨模态漏读。',
      '需要最新信息就明确要求联网核对并给出来源时间。',
      '长回答让它末尾补一段 3 行摘要，方便快速回看。',
    ],
    'zhTW': <String>[
      '圖片、表格與文字一起給時，明確說「先逐項核對再總結」，減少跨模態漏讀。',
      '需要最新資訊就明確要求連網核對並給出來源時間。',
      '長回答讓它末尾補一段 3 行摘要，方便快速回看。',
    ],
    'en': <String>[
      'When mixing images, tables and text, ask it to check each item before summarizing to reduce missed details.',
      'For up-to-date information, explicitly request a web check with source timestamps.',
      'Ask for a three-line summary at the end of long answers so they are easy to revisit.',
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
      '把专有名词、时间范围和口径写进问题里，模型少猜一次。',
      '回答太长时补一句「用 3 条要点总结」，比重新提问省时。',
      '不满意先说清哪里不对再让它改，比整段重写更省输入。',
      '把常用提示词存成模板，下次只改变量就能复用。',
      '数据计算让它同时给公式与代入数值，方便复算。',
      '多语言内容让它先给原文再给译文，便于逐句核对。',
      '长对话定期新开会话，避免旧上下文拖慢响应。',
      '网页版里把重要结论顺手复制或导出，刷新后不一定找得回。',
      '让它先列计划、等你确认再执行，长任务更可控。',
      '敏感内容尽量别粘进网页版，先脱敏或改用本地模型。',
    ],
    'zhTW': <String>[
      '提問時把背景、目標、輸出格式一次寫清，能顯著減少來回追問。',
      '長文件先要一份目錄級摘要，確認方向對後再逐節追問細節。',
      '涉及計算的回答，要求它列出每一步過程，方便自己核對。',
      '重要結論要求它指出原文位置或頁碼，便於溯源核對。',
      '同一話題先交代完整背景，後續用自然追問迭代，比反覆重寫長提示詞更省力。',
      '上傳含身分證、銀行卡、密碼等敏感資訊的檔案前先脫敏。',
      '把專有名詞、時間範圍與口徑寫進問題裡，模型少猜一次。',
      '回答太長時補一句「用 3 點摘要」，比重新提問省時。',
      '不滿意先說清哪裡不對再讓它改，比整段重寫更省輸入。',
      '把常用提示詞存成範本，下次只改變數就能重複使用。',
      '資料計算讓它同時給公式與代入數值，方便複算。',
      '多語內容讓它先給原文再給譯文，便於逐句核對。',
      '長對話定期新開工作階段，避免舊上下文拖慢回應。',
      '網頁版裡把重要結論順手複製或匯出，重新整理後不一定找得回。',
      '讓它先列計畫、等你確認再執行，長任務更可控。',
      '敏感內容盡量別貼進網頁版，先脫敏或改用本機模型。',
    ],
    'en': <String>[
      'State the background, goal and output format in one prompt to cut down on follow-up questions.',
      'For long documents, ask for a table-of-contents level summary first, then drill into sections.',
      'For answers involving calculations, ask it to show every step so you can check the result.',
      'For key conclusions, ask it to point to the source location or page number so you can verify them.',
      'Give the full background once, then iterate with natural follow-ups instead of rewriting long prompts.',
      'Redact sensitive details such as ID numbers, bank cards and passwords before uploading a file.',
      'Put proper nouns, time ranges and definitions into the question so the model guesses less.',
      'When an answer is too long, add "Summarize in three bullets" instead of starting a new prompt.',
      'If you are not satisfied, say exactly what is wrong and ask for a fix rather than rewriting the whole thing.',
      'Save frequent prompts as templates so next time you only change the variables.',
      'For calculations, ask for both the formula and the substituted values so you can recompute them.',
      'For multilingual content, ask for the original first and the translation after, so you can check line by line.',
      'Start a fresh conversation periodically in long chats so old context does not slow responses.',
      'Copy or export important conclusions from web apps; a refresh may not bring them back.',
      'Ask for a plan and wait for your confirmation before execution on long tasks.',
      'Avoid pasting sensitive text into web apps; redact it first or use a local model instead.',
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

/// 没有专属贴士的应用（含用户自定义绑定）也有带名字的贴士可看。
///
/// 模板只讲通用的提问方法，不编造该软件的具体功能，避免误导。
List<UsageTip> _fallbackTips(String appKey, String displayName, String lang) {
  final name = displayName.trim().isEmpty ? appKey : displayName.trim();
  final texts = switch (lang) {
    'zhTW' => <String>[
      '在 $name 提問時，先寫清背景、目標與輸出格式，通常能少一輪追問。',
      '把長問題拆成幾輪追問，比一次塞進超長提示詞更容易拿到可用答案。',
      '重要結論請 $name 給出處或依據，方便自己回頭核對。',
    ],
    'en' => <String>[
      'When prompting in $name, state the background, goal and output format up front; it usually saves a follow-up round.',
      'Split a long question into a few follow-ups instead of one huge prompt; the answers tend to be more usable.',
      'Ask $name to give sources or reasoning for important conclusions so you can verify them later.',
    ],
    _ => <String>[
      '在 $name 里提问时，先写清背景、目标与输出格式，通常能少一轮追问。',
      '把长问题拆成几轮追问，比一次性塞进超长提示词更容易得到可用答案。',
      '重要结论让 $name 给出处或依据，方便自己回头核对。',
    ],
  };
  return <UsageTip>[
    for (final text in texts) UsageTip(appKey: appKey, text: text),
  ];
}

/// 取某个应用的贴士：有专属就用专属，没有就生成带应用名的通用贴士。
///
/// 这是候选池与「全部贴士」面板的统一入口，保证任何 appKey 都有内容。
List<UsageTip> tipsForApp(String appKey, String lang, String displayName) {
  final byLang = _tipTexts[appKey];
  if (byLang != null) return _tipsFor(appKey, byLang, lang);
  return _fallbackTips(appKey, displayName, lang);
}

/// 指定语言的全部专属贴士平坦列表，按应用分组顺序排列。
List<UsageTip> usageTipsFor(String lang) => <UsageTip>[
      for (final entry in _tipTexts.entries)
        ..._tipsFor(entry.key, entry.value, lang),
    ];

/// 指定语言、按真实 appKey 聚合的专属贴士，供「全部」面板与候选池使用。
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
