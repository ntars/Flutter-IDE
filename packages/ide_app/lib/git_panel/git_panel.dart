/// Git 状态面板（手册 §6.11 表格中列为 12 个目录之一）。
///
/// 当前实现：展示 hasUnsavedChanges 与 hasIntentChanges 两个布尔状态。
/// 数据来自 `FideShellState`，不是硬编码的——符合禁区 14 的要求。
///
/// 真·`git status` 集成可以后续接入：展示 `git diff --stat` 的输出、
/// 分支名、最近的 commit 摘要等。
library;

import 'package:flutter/material.dart';

import '../app/shell_state.dart';
import '../app/tokens.dart';

class GitPanel extends StatelessWidget {
  const GitPanel({super.key, required this.state});

  final FideShellState state;

  @override
  Widget build(BuildContext context) {
    final hasChanges = state.hasUnsavedChanges;
    final hasIntent = state.hasIntentChanges;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: FideGap.x3),
          alignment: Alignment.centerLeft,
          child: Text('Git', style: fideText(13, weight: 500, color: FideColors.ink)),
        ),
        const Divider(height: 1, color: FideColors.lineSoft),
        if (hasChanges || hasIntent) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: FideGap.x3, vertical: FideGap.x2),
            child: Row(
              children: [
                Icon(
                  hasIntent ? Icons.edit : Icons.save,
                  size: 14,
                  color: hasIntent ? FideColors.danger : FideColors.warning,
                ),
                const SizedBox(width: FideGap.x2),
                Text(
                  hasIntent
                      ? 'Intent 有未保存的更改。'
                      : 'Dart 源码有未保存的更改。',
                  style: fideText(11),
                ),
              ],
            ),
          ),
        ] else ...[
          const Padding(
            padding: EdgeInsets.all(FideGap.x3),
            child: Text(
              '工作区干净。',
              style: TextStyle(fontSize: 11, color: FideColors.inkTertiary),
            ),
          ),
        ],
      ],
    );
  }
}
