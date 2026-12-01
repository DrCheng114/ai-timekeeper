// 问记 v2.5 AI 娘：台词卡片、本机形象管理、问记娘吃醋彩蛋。
//
// 小贴士正文仍来自 usage_tips.dart；这里只负责「谁在说」与「怎么说」。
// 自定义形象全部来自用户本机 companions/ 目录，项目不内置、不上传、不分发。

import 'package:material_ui/material_ui.dart';

import '../i18n.dart';
import '../models.dart';
import '../services/ai_companions.dart';
import 'app_theme.dart';
import 'companion_painter.dart';

/// 主界面的「今日陪伴」卡片：立绘 + 台词气泡 + 可点选的角色排。
///
/// 替换旧的纯文本小贴士卡片；关闭 companionEnabled 时 HomePage 会退回旧卡片。
class CompanionCard extends StatelessWidget {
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
    required this.imageFor,
  });

  final SpokenTip spoken;
  final CompanionRoster roster;
  final CompanionArtStyle style;
  final Strings strings;
  final String? selectedKey;
  final ValueChanged<String> onSelect;
  final VoidCallback onShowAll;
  final VoidCallback onManage;
  final String? Function(String appKey, CompanionArtStyle style) imageFor;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final s = strings;
    final speaker = roster.entryFor(selectedKey ?? spoken.appKey);
    final topGuest = roster.topGuest;
    final topName = topGuest == null
        ? ''
        : localizedDisplayName(
            topGuest.appKey, topGuest.displayName, s.lang.id);

    final isRelay = speaker.isHost &&
        spoken.appKey != 'generic' &&
        spoken.appKey != kCompanionHostId;
    final mood = companionMood(
      entry: speaker,
      roster: roster,
      now: DateTime.now(),
      isSpeaking: true,
    );
    final prefix = s.companionLine(
      companionLineKey(mood: mood, isHost: speaker.isHost, isRelay: isRelay),
      app: topName,
    );

    final name = speaker.isHost
        ? s.companionHostName
        : localizedDisplayName(
            speaker.appKey, speaker.displayName, s.lang.id);
    final badge = speaker.isHost
        ? s.companionHostBadge
        : speaker.rank > 0
            ? s.companionRank(speaker.rank)
            : s.companionBond(speaker.bond);

    return Container(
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
                onPressed: onManage,
                style: _linkStyle,
                child: Text(s.companionManageButton,
                    style: TextStyle(fontSize: 12, color: p.muted)),
              ),
              const SizedBox(width: 8),
              TextButton(
                onPressed: onShowAll,
                style: _linkStyle,
                child: Text(s.usageTipsAll,
                    style: TextStyle(fontSize: 12, color: p.accent)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              CompanionPortrait(
                entry: speaker,
                style: style,
                mood: mood,
                imagePath: imageFor(speaker.appKey, style),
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
                          padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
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
                                  spoken.text.isEmpty
                                      ? s.companionEmptyLine
                                      : spoken.text,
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
              scrollDirection: Axis.horizontal,
              child: Row(
                children: <Widget>[
                  _avatarFor(context, roster.host, mood),
                  for (final guest in roster.guests) _avatarFor(context, guest, mood),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _avatarFor(
      BuildContext context, CompanionRosterEntry entry, CompanionMood mood) {
    final entryMood = companionMood(
      entry: entry,
      roster: roster,
      now: DateTime.now(),
      isSpeaking: false,
    );
    final key = selectedKey ?? spoken.appKey;
    final selected = entry.isHost
        ? key == kCompanionHostId || key == 'generic'
        : key == entry.appKey;
    return CompanionAvatar(
      entry: entry,
      style: style,
      mood: entryMood,
      selected: selected,
      imagePath: imageFor(entry.appKey, style),
      onTap: () => onSelect(entry.appKey),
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
                  for (final guest in widget.roster.guests) _guestRow(p, s, guest),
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
