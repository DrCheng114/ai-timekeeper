// 问记 v2.5 桌宠：把主窗口切成小尺寸置顶窗，只显示内置 AI 娘。
//
// 刻意不读 companions/ 里的用户自定义图片——桌宠只用内置原创立绘，
// 且只在集卡里已解锁的角色之间切换。
// 零新依赖、不改 windows/ 原生侧；进出都通过 window_manager 的可逆 API。

import 'package:material_ui/material_ui.dart';
import 'package:window_manager/legacy.dart' show DragToMoveArea;

import '../i18n.dart';
import '../models.dart';
import '../services/ai_companions.dart';
import '../services/recorder.dart';
import 'app_theme.dart';
import 'companion_painter.dart';

class CompanionPetPage extends StatefulWidget {
  const CompanionPetPage({
    super.key,
    required this.recorder,
    required this.strings,
    required this.style,
    required this.onExitPet,
  });

  final Recorder recorder;
  final Strings strings;
  final CompanionArtStyle style;
  final VoidCallback onExitPet;

  @override
  State<CompanionPetPage> createState() => _CompanionPetPageState();
}

class _CompanionPetPageState extends State<CompanionPetPage> {
  /// 0 = 问记娘（正主），其后按已解锁名单顺序循环。
  int _index = 0;

  /// 集卡：桌宠也只显示已解锁的 AI 娘；列表动态生成，运行中解锁即刻生效。
  List<String> _keys() => <String>[
        kCompanionHostId,
        ...kCompanionSpecs.keys.where(widget.recorder.isCompanionUnlocked),
      ];

  void _next() {
    if (!mounted) return;
    setState(() => _index = (_index + 1) % _keys().length);
  }

  CompanionRosterEntry _entry() {
    final keys = _keys();
    final key = keys[_index % keys.length];
    return CompanionRosterEntry(
      appKey: key,
      spec: key == kCompanionHostId
          ? kCompanionHostSpec
          : kCompanionSpecs[key]!,
      displayName: key,
      todayMillis: 0,
      totalMillis: 0,
      // 桌宠不读磁盘，给个中间等级让头饰与光点不至于太空。
      bond: 3,
      rank: 0,
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final s = widget.strings;
    return ListenableBuilder(
      listenable: widget.recorder,
      builder: (context, _) {
        final snapshot = widget.recorder.snapshot;
        final status = widget.recorder.isPaused
            ? TrackingStatus.paused
            : snapshot.status;
        final statusKey = switch (status) {
          TrackingStatus.typing => 'Typing',
          TrackingStatus.waiting => 'Waiting',
          TrackingStatus.away => 'Away',
          TrackingStatus.paused => 'Paused',
          _ => 'Idle',
        };
        final mood = switch (status) {
          TrackingStatus.typing => CompanionMood.happy,
          TrackingStatus.waiting => CompanionMood.worried,
          TrackingStatus.away => CompanionMood.sleepy,
          TrackingStatus.paused => CompanionMood.neutral,
          _ => CompanionMood.happy,
        };
        final now = DateTime.now();
        final variant = (now.hour + now.day) % 2 + 1;
        final line = s.petLine(statusKey, variant);
        final entry = _entry();
        final name = entry.isHost
            ? s.companionHostName
            : localizedDisplayName(
                entry.appKey,
                kBuiltInAiApps[entry.appKey]?.displayName ?? entry.appKey,
                s.lang.id,
              );

        return Scaffold(
          backgroundColor: Colors.transparent,
          body: Stack(
            children: <Widget>[
              Positioned.fill(
                child: DragToMoveArea(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: <Widget>[
                      Container(
                        width: 186,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 7),
                        decoration: BoxDecoration(
                          color: p.surface.withValues(alpha: 0.92),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: p.line),
                        ),
                        child: Text(
                          line,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            color: p.ink,
                            height: 1.35,
                          ),
                        ),
                      ),
                      const SizedBox(height: 2),
                      CompanionPortrait(
                        // 桌宠只用内置形象：不传 imagePath。
                        entry: entry,
                        style: widget.style,
                        mood: mood,
                        width: 176,
                        height: 190,
                      ),
                      Text(
                        name,
                        style: TextStyle(
                          fontSize: 10,
                          color: p.ink,
                          shadows: <Shadow>[
                            Shadow(
                              color: p.surface,
                              blurRadius: 4,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 2),
                    ],
                  ),
                ),
              ),
              Positioned(
                top: 2,
                left: 2,
                child: _miniButton(
                  icon: Icons.swap_horiz,
                  tooltip: s.petSwitch,
                  onTap: _next,
                ),
              ),
              Positioned(
                top: 2,
                right: 2,
                child: _miniButton(
                  icon: Icons.open_in_full,
                  tooltip: s.petExit,
                  onTap: widget.onExitPet,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _miniButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    final p = context.palette;
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 22,
          height: 22,
          decoration: BoxDecoration(
            color: p.surface.withValues(alpha: 0.9),
            borderRadius: BorderRadius.circular(7),
            border: Border.all(color: p.line),
          ),
          child: Icon(icon, size: 13, color: p.accent),
        ),
      ),
    );
  }
}
