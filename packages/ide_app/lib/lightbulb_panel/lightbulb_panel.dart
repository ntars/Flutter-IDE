/// 快速修复面板：LightBulb 提示和自动修复建议
library;

import 'package:flutter/material.dart';
import '../app/tokens.dart';

class LightBulbPanel extends StatelessWidget {
  const LightBulbPanel({super.key});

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
              const Icon(Icons.lightbulb, size: 16),
              const SizedBox(width: FideGap.x2),
              Text('快速修复', style: fideText(13, weight: 500)),
            ],
          ),
        ),
        Expanded(
          child: Column(
            children: [
              FixItem(
                '导入包 "dart:math"',
                Icons.add_circle_outlined,
                () {
                  debugPrint('导入 dart:math');
                },
              ),
              FixItem(
                '转换为 const 构造函数',
                Icons.auto_fix_high_outlined,
                () {
                  debugPrint('转换为 const');
                },
              ),
              FixItem(
                '添加参数 "key"',
                Icons.add_box_outlined,
                () {
                  debugPrint('添加 key 参数');
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class FixItem extends StatelessWidget {
  final String title;
  final IconData icon;
  final VoidCallback onTap;

  const FixItem(this.title, this.icon, this.onTap);

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(FideGap.x3),
        child: Row(
          children: [
            Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: Colors.yellow.withAlpha(30),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 16, color: Colors.yellow),
            ),
            const SizedBox(width: FideGap.x3),
            Expanded(
              child: Text(title, style: fideText(12)),
            ),
          ],
        ),
      ),
    );
  }
}
