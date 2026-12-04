/// 建议面板（手册 §6.11 表格中列为 12 个目录之一）。
///
/// 当前实现：展示校验器的阻断级诊断信息。
/// 数据来自 `blockingDiagnostics`，不是硬编码的——符合禁区 14 的要求。
///
/// 后续可以扩展为：基于意图文档的自动修复建议、物料使用最佳实践提示等。
library;

import 'package:flutter/material.dart';

import '../app/shell_state.dart';
import '../app/tokens.dart';

class LightbulbPanel extends StatelessWidget {
  const LightbulbPanel({super.key, required this.state});

  final FideShellState state;

  @override
  Widget build(BuildContext context) {
    final diagnostics = state.blockingDiagnostics;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: FideGap.x3),
          alignment: Alignment.centerLeft,
          child: Row(
            children: [
              Text('建议', style: fideText(13, weight: 500, color: FideColors.ink)),
              if (diagnostics.isNotEmpty) ...[
                const SizedBox(width: FideGap.x2),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  decoration: BoxDecoration(
                    color: FideColors.danger,
                    borderRadius: BorderRadius.circular(FideRadii.pill),
                  ),
                  child: Text(
                    '${diagnostics.length}',
                    style: fideText(10, weight: 600, color: FideColors.surface),
                  ),
                ),
              ],
            ],
          ),
        ),
        const Divider(height: 1, color: FideColors.lineSoft),
        if (diagnostics.isEmpty) ...[
          const Padding(
            padding: EdgeInsets.all(FideGap.x3),
            child: Text(
              '没有阻断级问题。',
              style: TextStyle(fontSize: 11, color: FideColors.inkTertiary),
            ),
          ),
        ] else ...[
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: FideGap.x3),
              itemCount: diagnostics.length,
              itemBuilder: (_, i) {
                final d = diagnostics[i];
                return Padding(
                  padding: const EdgeInsets.only(bottom: FideGap.x2),
                  child: Container(
                    padding: const EdgeInsets.all(FideGap.x2),
                    decoration: BoxDecoration(
                      color: FideColors.danger.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(FideRadii.sm),
                      border: Border.all(color: FideColors.danger.withOpacity(0.3)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                              decoration: BoxDecoration(
                                color: FideColors.danger,
                                borderRadius: BorderRadius.circular(FideRadii.pill),
                              ),
                              child: Text(
                                d.rule ?? '',
                                style: fideText(9, weight: 600, color: FideColors.surface),
                              ),
                            ),
                            const SizedBox(width: FideGap.x2),
                            Text(
                              d.nodeId ?? 'unknown',
                              style: fideText(10, color: FideColors.inkSecondary),
                            ),
                          ],
                        ),
                        const SizedBox(height: FideGap.x2),
                        Text(d.message, style: fideText(11)),
                        if (d.hint != null) ...[
                          const SizedBox(height: 4),
                          Text(d.hint!, style: fideText(10, color: FideColors.accent)),
                        ],
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ],
    );
  }
}
