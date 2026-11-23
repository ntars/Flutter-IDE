/// 终端面板：集成终端模拟器，支持命令执行和输出显示。
library;

import 'package:flutter/material.dart';
import '../app/tokens.dart';

/// 终端面板
class TerminalPanel extends StatelessWidget {
  const TerminalPanel({super.key});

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
              const Icon(Icons.terminal_outlined, size: 16),
              const SizedBox(width: FideGap.x2),
              Text('终端', style: fideText(13, weight: 500)),
              const Spacer(),
              IconButton(
                icon: const Icon(Icons.refresh, size: 16),
                tooltip: '重新运行',
                onPressed: () {
                  // TODO: 重新执行当前命令
                },
              ),
              IconButton(
                icon: const Icon(Icons.clear, size: 16),
                tooltip: '清空',
                onPressed: () {
                  // TODO: 清空输出
                },
              ),
            ],
          ),
        ),
        Expanded(
          child: Container(
            color: FideColors.canvas,
            padding: const EdgeInsets.all(FideGap.x3),
            child: TerminalOutput(),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: FideGap.x3),
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(color: FideColors.lineSoft, width: 1),
            ),
          ),
          child: const TerminalInput(),
        ),
      ],
    );
  }
}

/// 终端输出区域
class TerminalOutput extends StatefulWidget {
  const TerminalOutput({super.key});

  @override
  State<TerminalOutput> createState() => _TerminalOutputState();
}

class _TerminalOutputState extends State<TerminalOutput> {
  final List<String> _outputLines = [];
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.only(bottom: FideGap.x2),
      itemCount: _outputLines.length,
      itemBuilder: (context, index) {
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Text(
            _outputLines[index],
            style: const TextStyle(
              fontFamily: 'Mono',
              fontSize: 12,
              color: Colors.white,
            ),
          ),
        );
      },
    );
  }

  void addLine(String line) {
    setState(() {
      _outputLines.add(line);
    });
  }

  void clear() {
    setState(() {
      _outputLines.clear();
    });
  }
}

/// 终端输入区域
class TerminalInput extends StatefulWidget {
  const TerminalInput({super.key});

  @override
  State<TerminalInput> createState() => _TerminalInputState();
}

class _TerminalInputState extends State<TerminalInput> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: _controller,
            style: const TextStyle(fontFamily: 'Mono', fontSize: 12),
            decoration: InputDecoration(
              hintText: '输入命令...',
              border: InputBorder.none,
              hintStyle: const TextStyle(color: Colors.grey),
            ),
            onSubmitted: (value) => _executeCommand(value),
          ),
        ),
      ],
    );
  }

  void _executeCommand(String command) {
    if (command.isEmpty) return;

    // TODO: 执行命令并显示输出
    final output = '执行: $command';
    debugPrint(output);

    // 清空输入框
    _controller.clear();
  }
}
