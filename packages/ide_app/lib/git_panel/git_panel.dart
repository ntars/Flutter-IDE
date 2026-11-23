/// Git 面板：显示项目 Git 状态和常用操作
library;

import 'package:flutter/material.dart';
import '../app/tokens.dart';

class GitPanel extends StatelessWidget {
  const GitPanel({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: FideGap.x3),
          alignment: Alignment.centerLeft,
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(color: FideColors.lineSoft, width: 1),
            ),
          ),
          child: Row(
            children: [
              const Icon(Icons.source_outlined, size: 16),
              const SizedBox(width: FideGap.x2),
              Text('Git', style: fideText(13, weight: 500)),
              const Spacer(),
              Text('main', style: fideText(12, color: FideColors.accent)),
            ],
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              StatusSection(),
              const Divider(height: 1),
              ChangedFilesSection(),
            ],
          ),
        ),
      ],
    );
  }
}

class StatusSection extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(FideGap.x3),
      child: Row(
        children: [
          Icon(Icons.check_circle_outlined, size: 16, color: Colors.green),
          const SizedBox(width: FideGap.x2),
          Text('分支: main', style: fideText(12)),
          const Spacer(),
          Text('无更改', style: fideText(12, color: FideColors.warning)),
        ],
      ),
    );
  }
}

class ChangedFilesSection extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(FideGap.x3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('已暂存', style: fideText(12, weight: 500)),
              Text('0', style: fideText(12)),
            ],
          ),
          const SizedBox(height: FideGap.x1),
          Text('已修改', style: fideText(12, weight: 500)),
          const SizedBox(height: FideGap.x1),
          Text('未跟踪', style: fideText(12, weight: 500)),
        ],
      ),
    );
  }
}
