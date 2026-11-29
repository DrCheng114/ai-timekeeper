/// 本地静态使用贴士。
///
/// 全部为写死在代码里的文本，不联网、不写 config、不参与任何持久化。
/// appKey 与 models.dart 的 kBuiltInAiApps 对应：豆包=doubao、DeepSeek=dsh、
/// Kimi=kimi、通义千问=qwenwork、腾讯元宝=yuanbao；通用用 generic。
class UsageTip {
  const UsageTip({required this.appKey, required this.text});

  final String appKey;
  final String text;
}

const List<UsageTip> _doubaoTips = <UsageTip>[
  UsageTip(
    appKey: 'doubao',
    text: '上传文档后必须补一句明确指令，只发文件不说明需求时不会主动解析。',
  ),
  UsageTip(
    appKey: 'doubao',
    text: '单次上传建议控制在 20MB 以内，超大文档先拆分再分次上传更稳。',
  ),
  UsageTip(
    appKey: 'doubao',
    text: '语音输入适合口述长需求，说完先用键盘改错字再发送，准确率更高。',
  ),
  UsageTip(
    appKey: 'doubao',
    text: '图片可以直接问「这张图反映了什么趋势」或「把图中文字提取出来」，不必手抄。',
  ),
  UsageTip(
    appKey: 'doubao',
    text: '表格类问题要求它把计算过程逐步列出，方便自己核对每一步。',
  ),
  UsageTip(
    appKey: 'doubao',
    text: '拿到结果后继续说「把上面结论整理成 300 字汇报稿」，同一对话会沿用已上传文件，不必重传。',
  ),
  UsageTip(
    appKey: 'doubao',
    text: '语音通话适合双手不便时使用，结束后对话记录会以文字保留，可回看追问。',
  ),
];

const List<UsageTip> _deepSeekTips = <UsageTip>[
  UsageTip(
    appKey: 'dsh',
    text: '上传文件需先切到深度思考模式并关闭联网搜索，否则附件按钮不可点。',
  ),
  UsageTip(
    appKey: 'dsh',
    text: '「深度思考」与「联网搜索」不能同时用，要读文件就先关搜索。',
  ),
  UsageTip(
    appKey: 'dsh',
    text: '修改已发出的提问会形成分支，用回复下方的数字箭头可在不同版本间切换。',
  ),
  UsageTip(
    appKey: 'dsh',
    text: '网页版可一次导出全部历史对话，重要推理结论建议导出留档。',
  ),
  UsageTip(
    appKey: 'dsh',
    text: '回复下方的硬币图标可查看本轮 token 用量、单价与上下文占用。',
  ),
  UsageTip(
    appKey: 'dsh',
    text: '上传文件单个体积需在 100MB 以内，超出先压缩或拆分。',
  ),
];

const List<UsageTip> _kimiTips = <UsageTip>[
  UsageTip(
    appKey: 'kimi',
    text: '一次上传 5 到 30 份文档让它做跨文档对比、汇总或找差异，比逐段粘贴更有效。',
  ),
  UsageTip(
    appKey: 'kimi',
    text: '直接把网页链接粘进对话框即可自动抓取正文，省去复制全文。',
  ),
  UsageTip(
    appKey: 'kimi',
    text: '长思考模式适合数学、代码、案例分析，日常写作不必开启，速度更快。',
  ),
  UsageTip(
    appKey: 'kimi',
    text: '左侧 Kimi+ 有大量预设智能体，不会写提示词时先用现成的再改。',
  ),
  UsageTip(
    appKey: 'kimi',
    text: '文件很长时先要一份分节结构化摘要，再针对某一节深入提问。',
  ),
  UsageTip(
    appKey: 'kimi',
    text: '切换到完全无关的新任务时新开会话，避免旧背景干扰回答。',
  ),
];

const List<UsageTip> _qwenTips = <UsageTip>[
  UsageTip(
    appKey: 'qwenwork',
    text: '上传后先让它复述文件主题与结构，确认读到的内容与预期一致。',
  ),
  UsageTip(
    appKey: 'qwenwork',
    text: '明确说「只依据上传的文件回答，文件里没有的内容直接说没有」，可减少凭空补充。',
  ),
  UsageTip(
    appKey: 'qwenwork',
    text: '只关心部分内容时直接点名第几章或附录，比让它通读再筛选更准。',
  ),
  UsageTip(
    appKey: 'qwenwork',
    text: '简单任务用默认上下文即可，长文档再开大上下文，可减少等待时间。',
  ),
  UsageTip(
    appKey: 'qwenwork',
    text: '要表格就明确说要表格，要清单就说要清单，输出形态先说清可省一轮追问。',
  ),
];

const List<UsageTip> _yuanbaoTips = <UsageTip>[
  UsageTip(
    appKey: 'yuanbao',
    text: '混元与 DeepSeek 双模型可切换，写作与文档处理用混元，推理与代码用 DeepSeek。',
  ),
  UsageTip(
    appKey: 'yuanbao',
    text: '「快速回答」与「深度思考」两档按任务选，轻量问答用快速档更省等待。',
  ),
  UsageTip(
    appKey: 'yuanbao',
    text: '在微信内可直接唤起，公众号长文场景顺手。',
  ),
  UsageTip(
    appKey: 'yuanbao',
    text: '输入「总结本周工作重点」可生成含进度、问题与方案的结构化周报。',
  ),
];

const List<String> kGenericTips = <String>[
  '提问时把背景、目标、输出格式一次写清，能显著减少来回追问。',
  '长文档先要一份目录级摘要，确认方向对后再逐节追问细节。',
  '涉及计算的回答，要求它列出每一步过程，方便自己核对。',
  '重要结论要求它指出原文位置或页码，便于溯源核对。',
  '同一话题先交代完整背景，后续用自然追问迭代，比反复重写长提示词更省力。',
  '上传含身份证、银行卡、密码等敏感信息的文件前先脱敏。',
];

const List<UsageTip> _genericTipObjects = <UsageTip>[
  UsageTip(
    appKey: 'generic',
    text: '提问时把背景、目标、输出格式一次写清，能显著减少来回追问。',
  ),
  UsageTip(
    appKey: 'generic',
    text: '长文档先要一份目录级摘要，确认方向对后再逐节追问细节。',
  ),
  UsageTip(
    appKey: 'generic',
    text: '涉及计算的回答，要求它列出每一步过程，方便自己核对。',
  ),
  UsageTip(
    appKey: 'generic',
    text: '重要结论要求它指出原文位置或页码，便于溯源核对。',
  ),
  UsageTip(
    appKey: 'generic',
    text: '同一话题先交代完整背景，后续用自然追问迭代，比反复重写长提示词更省力。',
  ),
  UsageTip(
    appKey: 'generic',
    text: '上传含身份证、银行卡、密码等敏感信息的文件前先脱敏。',
  ),
];

/// 全部贴士的平坦列表，按应用分组顺序排列。
const List<UsageTip> kUsageTips = <UsageTip>[
  ..._doubaoTips,
  ..._deepSeekTips,
  ..._kimiTips,
  ..._qwenTips,
  ..._yuanbaoTips,
  ..._genericTipObjects,
];

/// 按真实 appKey 聚合，供「全部」展开面板使用。
const Map<String, List<UsageTip>> kAllSoftTips = <String, List<UsageTip>>{
  'doubao': _doubaoTips,
  'dsh': _deepSeekTips,
  'kimi': _kimiTips,
  'qwenwork': _qwenTips,
  'yuanbao': _yuanbaoTips,
  'generic': _genericTipObjects,
};
