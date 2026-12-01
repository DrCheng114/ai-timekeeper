// 问记 v2.7 AI 娘：台词卡片、集卡解锁、滚轮横向切换、图鉴入口。
//
// 小贴士正文仍来自 usage_tips.dart；这里只负责「谁在说」与「怎么说」。
// 自定义形象全部来自用户本机 companions/ 目录，项目不内置、不上传、不分发。

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../i18n.dart';
import '../models.dart';
import '../services/ai_companions.dart';
import 'app_theme.dart';
import 'companion_painter.dart';

/// 主界面的「今日陪伴」卡片：立绘 + 台词气泡 + 可点选的角色排。
///
/// v2.7 起角色排只显示**已解锁**的 AI 娘；鼠标悬停在这片区域时滚轮改为
/// 横向切换角色（[onHoverChanged] 让外层页面暂时锁住垂直滚动）。
class CompanionCard extends StatefulWidget {
  const CompanionCard({
    super.key,
    required this.spoken,
    required this.roster,
    required this.style,
    required this.strings,
    required this.selectedKey,
    required this.onSelect,
    required this.onShowAll,
    required this.onManage,
    required this.onGallery,
    required this.onHoverChanged,
    required this.imageFor,
    required this.unlockedKeys,
    this.justUnlockedKey,
  });

  final SpokenTip spoken;
  final CompanionRoster roster;
  final CompanionArtStyle style;
  final Strings strings;
  final String? selectedKey;
  final ValueChanged<String> onSelect;
  final VoidCallback onShowAll;
  final VoidCallback onManage;
  final VoidCallback onGallery;
  final ValueChanged<bool> onHoverChanged;
  final String? Function(String appKey, CompanionArtStyle style) imageFor;

  /// 已解锁的 appKey 集合（问记娘可不含，她永远在场）。
  final Set<String> unlockedKeys;

  /// 刚解锁的角色；非空时在卡片顶部显示一条短暂提示。
  final String? justUnlockedKey;

  @override
  State<CompanionCard> createState() => _CompanionCardState();
}

class _CompanionCardState extends State<CompanionCard> {
  final ScrollController _avatarScroll = ScrollController();
  int _lastWheelMs = 0;

  @override
  void dispose() {
    _avatarScroll.dispose();
    super.dispose();
  }

  /// 正主永远在场，客人只显示已解锁的：没解锁的不会一下子全露出来。
  List<CompanionRosterEntry> get _visibleEntries => <CompanionRosterEntry>[
        widget.roster.host,
        ...widget.roster.guests.where(
          (CompanionRosterEntry e) => widget.unlockedKeys.contains(e.appKey),
        ),
      ];

  /// 鼠标在这片区域时，把滚轮的垂直位移解释成「左右换一位」。
  /// 110ms 节流，避免 Windows 一次滚动连发多格事件把角色切飞。
  void _onPointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    final dy = event.scrollDelta.dy;
    final dx = event.scrollDelta.dx;
    final delta = dy.abs() >= dx.abs() ? dy : dx;
    if (delta == 0) return;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    if (nowMs - _lastWheelMs < 110) return;
    _lastWheelMs = nowMs;

    final list = _visibleEntries;
    if (list.isEmpty) return;
    final key = widget.selectedKey ?? widget.spoken.appKey;
    var index = list.indexWhere(
      (CompanionRosterEntry e) =>
          e.appKey == key || (e.isHost && (key == 'generic' || key.isEmpty)),
    );
    if (index < 0) index = 0;
    final next =
        (index + (delta > 0 ? 1 : -1)).clamp(0, list.length - 1);
    widget.onSelect(list[next].appKey);
    _scrollAvatarTo(next);
  }

  void _scrollAvatarTo(int index) {
    if (!_avatarScroll.hasClients) return;
    final max = _avatarScroll.position.maxScrollExtent;
    final target = (index * 46.0 - 40.0).clamp(0.0, max);
    _avatarScroll.animateTo(
      target,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final s = widget.strings;
    final visible = _visibleEntries;

    // 自动轮播抽到尚未解锁的角色时，由问记娘代念（前缀自动变成「带句话」）。
    final requestedKey = widget.selectedKey ?? widget.spoken.appKey;
    final canSpeak = requestedKey == kCompanionHostId ||
        requestedKey == 'generic' ||
        widget.unlockedKeys.contains(requestedKey);
    final speaker = widget.roster.entryFor(canSpeak ? requestedKey : 'generic');
    final topGuest = widget.roster.topGuest;
    final topName = topGuest == null
        ? ''
        : localizedDisplayName(topGuest.appKey, topGuest.displayName, s.lang.id);

    final isRelay = speaker.isHost &&
        widget.spoken.appKey != 'generic' &&
        widget.spoken.appKey != kCompanionHostId;
    final mood = companionMood(
      entry: speaker,
      roster: widget.roster,
      now: DateTime.now(),
      isSpeaking: true,
    );
    final prefix = s.companionLine(
      companionLineKey(mood: mood, isHost: speaker.isHost, isRelay: isRelay),
      app: topName,
    );

    final name = speaker.isHost
        ? s.companionHostName
        : localizedDisplayName(speaker.appKey, speaker.displayName, s.lang.id);
    final badge = speaker.isHost
        ? s.companionHostBadge
        : speaker.rank > 0
            ? s.companionRank(speaker.rank)
            : s.companionBond(speaker.bond);

    String? justUnlockedName;
    if (widget.justUnlockedKey != null) {
      for (final entry in visible) {
        if (entry.appKey == widget.justUnlockedKey) {
          justUnlockedName = entry.isHost
              ? s.companionHostName
              : localizedDisplayName(
                  entry.appKey, entry.displayName, s.lang.id);
          break;
        }
      }
    }

    return MouseRegion(
      onEnter: (_) => widget.onHoverChanged(true),
      onExit: (_) => widget.onHoverChanged(false),
      child: Listener(
        onPointerSignal: _onPointerSignal,
        child: Container(
          width: double.infinity,
          constraints: const BoxConstraints(minHeight: 176),
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: p.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Text(s.companionSectionTitle,
                      style: TextStyle(fontSize: 12, color: p.muted)),
                  const Spacer(),
                  TextButton(
                    onPressed: widget.onManage,
                    style: _linkStyle,
                    child: Text(s.companionManageButton,
                        style: TextStyle(fontSize: 12, color: p.muted)),
                  ),
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: widget.onGallery,
                    style: _linkStyle,
                    child: Text(s.companionGalleryButton,
                        style: TextStyle(fontSize: 12, color: p.accent)),
                  ),
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: widget.onShowAll,
                    style: _linkStyle,
                    child: Text(s.usageTipsAll,
                        style: TextStyle(fontSize: 12, color: p.muted)),
                  ),
                ],
              ),
              if (justUnlockedName != null) ...<Widget>[
                const SizedBox(height: 4),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                      horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: p.accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: <Widget>[
                      Icon(Icons.card_giftcard, size: 13, color: p.accent),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          s.companionUnlockedBanner(justUnlockedName),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 10, color: p.accent),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 6),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  CompanionPortrait(
                    entry: speaker,
                    style: widget.style,
                    mood: mood,
                    imagePath: widget.imageFor(speaker.appKey, widget.style),
                    width: 96,
                    height: 122,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SizedBox(
                      height: 122,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              Flexible(
                                child: Text(
                                  name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: p.ink,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: speaker.isHost
                                      ? p.accent.withValues(alpha: 0.16)
                                      : p.line.withValues(alpha: 0.35),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  badge,
                                  style: TextStyle(
                                    fontSize: 9,
                                    color: speaker.isHost ? p.accent : p.muted,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Expanded(
                            child: Container(
                              width: double.infinity,
                              padding:
                                  const EdgeInsets.fromLTRB(10, 8, 10, 8),
                              decoration: BoxDecoration(
                                color: p.track.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                    color: p.line.withValues(alpha: 0.6)),
                              ),
                              child: SingleChildScrollView(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      prefix,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: p.accent,
                                        height: 1.35,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      widget.spoken.text.isEmpty
                                          ? s.companionEmptyLine
                                          : widget.spoken.text,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: p.ink,
                                        height: 1.4,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(s.companionSwitchHint,
                  style: TextStyle(fontSize: 10, color: p.muted)),
              const SizedBox(height: 5),
              SizedBox(
                height: 46,
                child: SingleChildScrollView(
                  controller: _avatarScroll,
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: <Widget>[
                      for (final entry in visible)
                        _avatarFor(context, entry, mood),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _avatarFor(
      BuildContext context, CompanionRosterEntry entry, CompanionMood mood) {
    final entryMood = companionMood(
      entry: entry,
      roster: widget.roster,
      now: DateTime.now(),
      isSpeaking: false,
    );
    final key = widget.selectedKey ?? widget.spoken.appKey;
    final selected = entry.isHost
        ? key == kCompanionHostId || key == 'generic'
        : key == entry.appKey;
    return CompanionAvatar(
      entry: entry,
      style: widget.style,
      mood: entryMood,
      selected: selected,
      imagePath: widget.imageFor(entry.appKey, widget.style),
      onTap: () => widget.onSelect(entry.appKey),
    );
  }

  static final ButtonStyle _linkStyle = TextButton.styleFrom(
    padding: EdgeInsets.zero,
    minimumSize: Size.zero,
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
  );
}

/// 本机形象管理：查看哪些角色已被自定义、恢复内置、打开目录。
///
/// 问记娘那一行**表面**也放一个「替换」按钮，点了不打开文件，而是触发
/// [onHostReplaceAttempt]（问记娘宣示主权的彩蛋）。她永远不可被替换。
class CompanionManageDialog extends StatefulWidget {
  const CompanionManageDialog({
    super.key,
    required this.roster,
    required this.style,
    required this.strings,
    required this.imageFor,
    required this.onOpenFolder,
    required this.onClear,
    required this.onHostReplaceAttempt,
  });

  final CompanionRoster roster;
  final CompanionArtStyle style;
  final Strings strings;
  final String? Function(String appKey, CompanionArtStyle style) imageFor;
  final Future<void> Function() onOpenFolder;
  final int Function(String appKey) onClear;
  final VoidCallback onHostReplaceAttempt;

  @override
  State<CompanionManageDialog> createState() => _CompanionManageDialogState();
}

class _CompanionManageDialogState extends State<CompanionManageDialog> {
  int _epoch = 0;

  String? _image(String appKey) => widget.imageFor(appKey, widget.style);

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final s = widget.strings;
    return AlertDialog(
      title: Text(s.companionManageTitle,
          style: TextStyle(fontSize: 16, color: p.ink)),
      content: SizedBox(
        width: 470,
        height: 430,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(s.companionManageHint,
                style: TextStyle(fontSize: 11, color: p.muted, height: 1.4)),
            const SizedBox(height: 4),
            Text(s.companionCopyrightNotice,
                style: TextStyle(fontSize: 10, color: p.danger, height: 1.4)),
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                FilledButton(
                  onPressed: () async {
                    await widget.onOpenFolder();
                  },
                  child: Text(s.companionOpenFolder),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: () => setState(() => _epoch++),
                  child: Text(s.companionRefresh),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Expanded(
              child: ListView(
                key: ValueKey<int>(_epoch),
                children: <Widget>[
                  _hostRow(p, s),
                  for (final guest in widget.roster.guests)
                    _guestRow(p, s, guest),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(s.close),
        ),
      ],
    );
  }

  Widget _hostRow(AppPalette p, Strings s) {
    final hasImage = _image(kCompanionHostId) != null;
    return Card(
      margin: const EdgeInsets.only(bottom: 6),
      color: p.accent.withValues(alpha: 0.08),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: p.accent.withValues(alpha: 0.4)),
      ),
      child: ListTile(
        dense: true,
        leading: SizedBox(
          width: 34,
          height: 40,
          child: CompanionPortrait(
            entry: widget.roster.host,
            style: widget.style,
            mood: CompanionMood.proud,
            imagePath: null,
            width: 34,
            height: 40,
            animate: false,
          ),
        ),
        title: Text(s.companionHostName,
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
        subtitle: Text(
          hasImage ? s.companionHostLocked : s.companionHostLockedHint,
          style: TextStyle(fontSize: 10, color: p.muted),
        ),
        trailing: TextButton(
          onPressed: widget.onHostReplaceAttempt,
          child: Text(s.companionReplace,
              style: TextStyle(fontSize: 11, color: p.accent)),
        ),
      ),
    );
  }

  Widget _guestRow(AppPalette p, Strings s, CompanionRosterEntry entry) {
    final custom = _image(entry.appKey) != null;
    final name = localizedDisplayName(
        entry.appKey, entry.displayName, s.lang.id);
    final fileBase = companionFileName(entry.appKey, widget.style);
    return Card(
      margin: const EdgeInsets.only(bottom: 4),
      elevation: 0,
      color: p.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: p.line),
      ),
      child: ListTile(
        dense: true,
        leading: CompanionAvatar(
          entry: entry,
          style: widget.style,
          mood: CompanionMood.neutral,
          selected: false,
          imagePath: _image(entry.appKey),
          size: 30,
          onTap: () {},
        ),
        title: Text(name, style: const TextStyle(fontSize: 12)),
        subtitle: Text(
          custom ? s.companionCustom : '$fileBase  ·  ${s.companionBuiltIn}',
          style: TextStyle(fontSize: 9, color: p.muted),
        ),
        trailing: custom
            ? TextButton(
                onPressed: () {
                  widget.onClear(entry.appKey);
                  setState(() => _epoch++);
                },
                child: Text(s.companionRestore,
                    style: TextStyle(fontSize: 11, color: p.danger)),
              )
            : null,
      ),
    );
  }
}

/// 彩蛋：试图替换问记娘时，她把文件夹按住，宣示主权 + 吃醋。
///
/// 语气是俏皮的占有欲，不写任何越界内容；第二句由「就要换」再逗一次触发。
class CompanionJealousDialog extends StatefulWidget {
  const CompanionJealousDialog({
    super.key,
    required this.host,
    required this.style,
    required this.strings,
  });

  final CompanionRosterEntry host;
  final CompanionArtStyle style;
  final Strings strings;

  @override
  State<CompanionJealousDialog> createState() => _CompanionJealousDialogState();
}

class _CompanionJealousDialogState extends State<CompanionJealousDialog> {
  bool _teased = false;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final s = widget.strings;
    return AlertDialog(
      title: Row(
        children: <Widget>[
          Icon(Icons.favorite, size: 17, color: p.accent),
          const SizedBox(width: 6),
          Text(s.eggHostJealousTitle, style: TextStyle(fontSize: 15)),
        ],
      ),
      content: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            CompanionPortrait(
              entry: widget.host,
              style: widget.style,
              mood: _teased ? CompanionMood.jealous : CompanionMood.proud,
              width: 130,
              height: 168,
            ),
            const SizedBox(height: 10),
            Text(
              _teased ? s.eggHostJealousBody2 : s.eggHostJealousBody,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                color: p.ink,
                height: 1.55,
              ),
            ),
          ],
        ),
      ),
      actions: <Widget>[
        if (!_teased)
          TextButton(
            onPressed: () => setState(() => _teased = true),
            child: Text(s.eggHostJealousTease,
                style: TextStyle(fontSize: 11, color: p.muted)),
          ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(s.eggHostJealousButton),
        ),
      ],
    );
  }
}
