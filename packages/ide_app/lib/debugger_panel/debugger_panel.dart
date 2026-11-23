/// 调试器面板：Dart VM Service 集成
library;

import 'package:flutter/material.dart';
import '../app/tokens.dart';

class DebuggerPanel extends StatelessWidget {
  const DebuggerPanel({super.key});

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
              const Icon(Icons.bug_report_outlined, size: 16),
              const SizedBox(width: FideGap.x2),
              Text('调试器', style: fideText(13, weight: 500)),
              const Spacer(),
              Row(
                children: [
                  _buildStatus('断开', Colors.red),
                  const SizedBox(width: FideGap.x2),
                  _buildButton('连接', Icons.power),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: Row(
            children: [
              const BreakpointsPanel(),
              const VerticalDivider(width: 1),
              Expanded(
                child: Column(
                  children: [
                    VariablesPanel(),
                    const Divider(height: 1),
                    const CallStackPanel(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStatus(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: FideGap.x2, vertical: 4),
      decoration: BoxDecoration(
        color: color.withAlpha(30),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color,
            ),
          ),
          const SizedBox(width: 4),
          Text(text, style: fideText(12)),
        ],
      ),
    );
  }

  Widget _buildButton(String text, IconData icon) {
    return ElevatedButton(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.all(FideColors.accent),
      ),
      onPressed: () {
        // TODO: 连接 VM Service
        debugPrint('连接调试器');
      },
      child: Row(
        children: [
          Icon(icon, size: 16),
          const SizedBox(width: FideGap.x2),
          Text(text, style: fideText(12)),
        ],
      ),
    );
  }
}

class BreakpointsPanel extends StatelessWidget {
  const BreakpointsPanel({super.key});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(FideGap.x3),
        constraints: const BoxConstraints(maxWidth: 200),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('断点', style: fideText(12, weight: 500)),
            const SizedBox(height: FideGap.x1),
            Container(
              padding: const EdgeInsets.all(FideGap.x2),
              decoration: BoxDecoration(
                border: Border.all(color: FideColors.lineSoft),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Icon(Icons.circle, size: 10, color: Colors.red),
                      const SizedBox(width: FideGap.x2),
                      Text('main.dart:15', style: fideText(11)),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class VariablesPanel extends StatelessWidget {
  const VariablesPanel({super.key});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(FideGap.x3),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('变量', style: fideText(12, weight: 500)),
            const SizedBox(height: FideGap.x1),
            VariableItem('count', '42'),
            VariableItem('name', '"Flutter"'),
            VariableItem('items', '[...3 items]'),
          ],
        ),
      ),
    );
  }
}

class VariableItem extends StatelessWidget {
  final String name;
  final String value;

  const VariableItem(this.name, this.value);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Text('$name:', style: fideText(12)),
          const SizedBox(width: FideGap.x2),
          Text(value, style: fideText(12, color: FideColors.inkTertiary)),
        ],
      ),
    );
  }
}

class CallStackPanel extends StatelessWidget {
  const CallStackPanel({super.key});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(FideGap.x3),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('调用栈', style: fideText(12, weight: 500)),
            const SizedBox(height: FideGap.x1),
            StackFrame('main', 'main.dart', 20),
            StackFrame('_runMainZoned', 'zone.dart', 1456),
          ],
        ),
      ),
    );
  }
}

class StackFrame extends StatelessWidget {
  final String name;
  final String file;
  final int line;

  const StackFrame(this.name, this.file, this.line);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(name, style: fideText(12)),
          Text('  at $file:$line', style: fideText(11, color: FideColors.inkTertiary)),
        ],
      ),
    );
  }
}
