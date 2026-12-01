/// 冲突仲裁面板：同时展示 base 与 delta，不允许盲选。
library;

import 'package:fide_core/fide_core.dart';

import '../app/ui.dart';
import '../app/shell_state.dart';
import '../app/tokens.dart';

class ConflictPanel extends StatelessWidget {
  const ConflictPanel({
    super.key,
    required this.page,
    required this.onAcceptMine,
    required this.onDiscardMine,
  });
  final FidePageSnapshot? page;
  final ValueChanged<FideResolvedValue> onAcceptMine;
  final ValueChanged<FideResolvedValue> onDiscardMine;

  @override
  Widget build(BuildContext context) {
    final conflicts = page?.conflicts ?? const <FideResolvedValue>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: FideGap.x3),
          alignment: Alignment.centerLeft,
          child: Row(
            children: [
              Text('冲突', style: fideText(13, weight: 500, color: FideColors.ink)),
              const SizedBox(width: FideGap.x2),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: FideColors.inset,
                  borderRadius: BorderRadius.circular(FideRadii.pill),
                ),
                child: Text(
                  '${conflicts.length}',
                  style: fideText(10, weight: 500, color: FideColors.inkSecondary),
                ),
              ),
            ],
          ),
        ),
        const Divider(height: 1, color: FideColors.lineSoft),
        Expanded(
          child: conflicts.isEmpty
              ? const Padding(
                  padding: EdgeInsets.all(FideGap.x3),
                  child: Text(
                    '没有冲突。delta 命中的属性与生成基线不同才会出现在这里。',
                    style: TextStyle(fontSize: 11, color: FideColors.inkTertiary),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.all(FideGap.x3),
                  children: [
                    for (final conflict in conflicts)
                      _ConflictCard(
                        conflict: conflict,
                        onAcceptMine: onAcceptMine,
                        onDiscardMine: onDiscardMine,
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

class _ConflictCard extends StatelessWidget {
  const _ConflictCard({
    required this.conflict,
    required this.onAcceptMine,
    required this.onDiscardMine,
  });
  final FideResolvedValue conflict;
  final ValueChanged<FideResolvedValue> onAcceptMine;
  final ValueChanged<FideResolvedValue> onDiscardMine;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: FideGap.x2),
    padding: const EdgeInsets.all(FideGap.x3),
    decoration: BoxDecoration(
      color: FideColors.surface,
      borderRadius: BorderRadius.circular(FideRadii.md),
      border: Border.all(color: FideColors.line),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 节点 · 档位 · 路径三件套缺一不可：只说路径会让人以为这个决定
        // 管了四档，实际上每档可以各留各的取舍。
        Text(
          '${conflict.nodeId} · ${conflict.breakpoint} · ${conflict.path}',
          style: fideText(12, weight: 500, color: FideColors.ink),
        ),
        const SizedBox(height: FideGap.x3),
        Row(
          children: [
            Expanded(
              child: _Choice(
                caption: '新基线（回收微调）',
                value: '${conflict.base}',
                onTap: () => onDiscardMine(conflict),
              ),
            ),
            const SizedBox(width: FideGap.x2),
            Expanded(
              child: _Choice(
                caption: '我的微调（保留）',
                value: '${conflict.delta}',
                emphasized: true,
                onTap: () => onAcceptMine(conflict),
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

class _Choice extends StatelessWidget {
  const _Choice({
    required this.caption,
    required this.value,
    required this.onTap,
    this.emphasized = false,
  });
  final String caption;
  final String value;
  final VoidCallback onTap;
  final bool emphasized;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: InkWell(
      onTap: onTap,
      child: Container(
    padding: const EdgeInsets.all(FideGap.x2),
    decoration: BoxDecoration(
      color: emphasized ? FideColors.inset : FideColors.canvas,
      borderRadius: BorderRadius.circular(FideRadii.sm),
      border: Border.all(color: emphasized ? FideColors.line : FideColors.lineSoft),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(caption, style: fideText(10, color: FideColors.inkTertiary)),
        const SizedBox(height: 2),
        Text(value, style: fideText(14, weight: 500, color: FideColors.ink)),
      ],
    ),
      ),
    ),
  );
}
