// 问记 v2.7 AI 娘图鉴：全部角色一览，可切换 Q 版 / 正常比例。
//
// 已解锁显示完整立绘、亲密度与初次见面欢迎语；未解锁只给纯色剪影与
// 解锁条件，保留席位但不剧透形象——集卡的悬念和图鉴的完整目录同时成立。

import 'package:material_ui/material_ui.dart';

import '../i18n.dart';
import '../models.dart';
import '../services/ai_companions.dart';
import 'app_theme.dart';
import 'companion_painter.dart';

/// 图鉴弹窗。[unlockedKeys] 是已解锁的 appKey；问记娘永远视为已解锁。
class CompanionGalleryDialog extends StatefulWidget {
  const CompanionGalleryDialog({
    super.key,
    required this.roster,
    required this.style,
    required this.strings,
    required this.unlockedKeys,
    required this.imageFor,
  });

  final CompanionRoster roster;
  final CompanionArtStyle style;
  final Strings strings;
  final Set<String> unlockedKeys;
  final String? Function(String appKey, CompanionArtStyle style) imageFor;

  @override
  State<CompanionGalleryDialog> createState() =>
      _CompanionGalleryDialogState();
}

class _CompanionGalleryDialogState extends State<CompanionGalleryDialog> {
  late CompanionArtStyle _style = widget.style;

  bool _unlocked(CompanionRosterEntry entry) =>
      entry.isHost || widget.unlockedKeys.contains(entry.appKey);

  String _name(CompanionRosterEntry entry) => entry.isHost
      ? widget.strings.companionHostName
      : localizedDisplayName(
          entry.appKey, entry.displayName, widget.strings.lang.id);

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final s = widget.strings;
    final all = <CompanionRosterEntry>[
      widget.roster.host,
      ...widget.roster.guests,
    ];
    final owned = all.where(_unlocked).length;

    return AlertDialog(
      title: Row(
        children: <Widget>[
          Expanded(
            child: Text(s.companionGalleryTitle,
                style: TextStyle(fontSize: 16, color: p.ink)),
          ),
          Text(s.companionGalleryProgress(owned, all.length),
              style: TextStyle(fontSize: 11, color: p.accent)),
        ],
      ),
      content: SizedBox(
        width: 560,
        height: 470,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Text(s.companionStyleSection,
                    style: TextStyle(fontSize: 11, color: p.muted)),
                const SizedBox(width: 8),
                _styleButton(p, s.companionStyleChibi, CompanionArtStyle.chibi),
                const SizedBox(width: 6),
                _styleButton(p, s.companionStyleAdult, CompanionArtStyle.adult),
              ],
            ),
            const SizedBox(height: 6),
            Text(s.companionGalleryHint,
                style: TextStyle(fontSize: 10, color: p.muted, height: 1.4)),
            if (owned <= 1) ...<Widget>[
              const SizedBox(height: 3),
              Text(s.companionGalleryEmpty,
                  style: TextStyle(fontSize: 10, color: p.accent)),
            ],
            const SizedBox(height: 8),
            Expanded(
              child: GridView.builder(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 4,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: 0.68,
                ),
                itemCount: all.length,
                itemBuilder: (BuildContext context, int index) =>
                    _card(context, all[index]),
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

  Widget _styleButton(AppPalette p, String label, CompanionArtStyle value) {
    final selected = _style == value;
    return GestureDetector(
      onTap: () => setState(() => _style = value),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? p.accent : p.surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: selected ? p.accent : p.line),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: selected ? p.onAccent : p.muted,
          ),
        ),
      ),
    );
  }

  Widget _card(BuildContext context, CompanionRosterEntry entry) {
    final p = context.palette;
    final s = widget.strings;
    final unlocked = _unlocked(entry);
    final name = _name(entry);
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: unlocked ? p.surface : p.track.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: unlocked ? p.line : p.line.withValues(alpha: 0.5),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Expanded(
            child: unlocked ? _portrait(entry) : _silhouette(entry, p),
          ),
          const SizedBox(height: 4),
          Row(
            children: <Widget>[
              if (!unlocked)
                Icon(Icons.lock_outline, size: 11, color: p.muted),
              if (!unlocked) const SizedBox(width: 3),
              Expanded(
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: unlocked ? p.ink : p.muted,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            unlocked
                ? '${s.companionGalleryBond} Lv.${entry.bond} · ${s.companionWelcome(entry.appKey)}'
                : s.companionGalleryUnlockHint(name),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 9, color: p.muted, height: 1.3),
          ),
        ],
      ),
    );
  }

  Widget _portrait(CompanionRosterEntry entry) => Center(
        child: CompanionPortrait(
          entry: entry,
          style: _style,
          mood: CompanionMood.happy,
          imagePath: widget.imageFor(entry.appKey, _style),
          width: 108,
          height: 120,
          animate: false,
        ),
      );

  /// 纯色剪影：只保留轮廓，不剧透发色与五官，同时仍能切换两版画风。
  Widget _silhouette(CompanionRosterEntry entry, AppPalette p) => Center(
        child: Stack(
          alignment: Alignment.center,
          children: <Widget>[
            ColorFiltered(
              colorFilter: ColorFilter.mode(
                p.muted.withValues(alpha: 0.55),
                BlendMode.srcIn,
              ),
              child: Image.asset(
                companionAssetFor(entry.spec, _style),
                width: 108,
                height: 120,
                fit: BoxFit.contain,
                filterQuality: FilterQuality.low,
                errorBuilder: (_, _, _) => Icon(
                  Icons.help_outline,
                  size: 40,
                  color: p.muted,
                ),
              ),
            ),
            Icon(Icons.lock, size: 20, color: p.surface),
          ],
        ),
      );
}
