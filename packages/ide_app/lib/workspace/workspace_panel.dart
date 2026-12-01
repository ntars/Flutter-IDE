/// 项目文件树 + 文本标签页 + 输出日志。
library;

import 'dart:io';

import 'package:flutter/services.dart';

import '../app/shell_state.dart';
import '../app/tokens.dart';
import '../app/ui.dart';

class WorkspacePanel extends StatelessWidget {
  const WorkspacePanel({
    super.key,
    required this.state,
    required this.onOpenFile,
  });

  final FideShellState state;
  final ValueChanged<String> onOpenFile;

  @override
  Widget build(BuildContext context) {
    final files = state.projectFiles;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: FideGap.x3),
          alignment: Alignment.centerLeft,
          child: Text('项目文件', style: fideText(13, weight: 500)),
        ),
        const Divider(height: 1, color: FideColors.lineSoft),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(vertical: FideGap.x1),
            itemCount: files.length,
            itemBuilder: (context, index) {
              final file = files[index];
              return InkWell(
                onTap: () => onOpenFile(file),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: FideGap.x3,
                    vertical: FideGap.x1,
                  ),
                  child: Row(
                    children: [
                      Icon(_iconFor(file), size: 14, color: FideColors.inkTertiary),
                      const SizedBox(width: FideGap.x2),
                      Expanded(
                        child: Tooltip(
                          message: file,
                          child: Text(
                            file.split(Platform.pathSeparator).last,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: fideText(11),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  static IconData _iconFor(String path) {
    if (path.endsWith('.yaml')) return Icons.description_outlined;
    if (path.endsWith('.dart')) return Icons.code;
    if (path.endsWith('.md')) return Icons.article_outlined;
    return Icons.insert_drive_file_outlined;
  }
}

class TextEditorTabs extends StatefulWidget {
  const TextEditorTabs({super.key, required this.state});

  final FideShellState state;

  @override
  State<TextEditorTabs> createState() => _TextEditorTabsState();
}

class _TextEditorTabsState extends State<TextEditorTabs> {
  final FocusNode _editorFocus = FocusNode();
  final TextEditingController _controller = TextEditingController();
  String? _loadedPath;

  @override
  void dispose() {
    _editorFocus.dispose();
    _controller.dispose();
    super.dispose();
  }

  /// 把编辑器内容与「待跳转行」同步到当前标签。
  ///
  /// 跳转实现依赖 `EditableText` 自己把光标滚进可视区：设置 selection 到目标
  /// 行行首即可，不需要自建行号与滚动偏移的映射（那份映射会随换行符、
  /// 软换行、字号立刻失真）。
  void _sync(FideShellState state) {
    final tabs = state.textTabs;
    final active = state.activeTextTab;
    if (active < 0 || active >= tabs.length) return;
    final current = tabs[active];

    if (_loadedPath != current.path) {
      _loadedPath = current.path;
      _controller.value = TextEditingValue(
        text: current.content,
        selection: TextSelection.collapsed(offset: 0),
      );
    } else if (_controller.text != current.content) {
      // 撤销 / 保存后磁盘重新载入会走到这里。
      _controller.value = TextEditingValue(
        text: current.content,
        selection: TextSelection.collapsed(offset: current.content.length),
      );
    }

    final jump = state.pendingJumpLine;
    if (jump == null) return;
    state.consumeJumpLine();
    final lines = current.content.split('\n');
    final index = (jump - 1).clamp(0, lines.length - 1);
    var offset = 0;
    for (var i = 0; i < index; i++) {
      offset += lines[i].length + 1;
    }
    _controller.selection = TextSelection.collapsed(offset: offset);
    _editorFocus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final tabs = state.textTabs;
    final active = state.activeTextTab;
    if (tabs.isEmpty) {
      return Center(
        child: Text(
          '从左侧项目文件打开 intent / delta / Dart 源码',
          style: fideText(11, color: FideColors.inkTertiary),
        ),
      );
    }
    final current = tabs[active.clamp(0, tabs.length - 1)];
    _sync(state);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 36,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            itemCount: tabs.length,
            itemBuilder: (context, index) {
              final tab = tabs[index];
              final selected = index == active;
              return Material(
                color: selected ? FideColors.inset : Colors.transparent,
                child: InkWell(
                  onTap: () => state.activateTextTab(index),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: FideGap.x2),
                    child: Row(
                      children: [
                        Text(
                          '${tab.path.split('/').last}${tab.dirty ? ' •' : ''}',
                          style: fideText(11, weight: selected ? 500 : 330),
                        ),
                        IconButton(
                          onPressed: () => state.closeTextTab(index),
                          icon: const Icon(Icons.close, size: 12),
                          visualDensity: VisualDensity.compact,
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: FideGap.x3, vertical: FideGap.x1),
          child: Text(current.path, style: fideText(10, color: FideColors.inkTertiary)),
        ),
        Expanded(
          child: CallbackShortcuts(
            bindings: {
              const SingleActivator(LogicalKeyboardKey.keyS, control: true): state.saveActiveText,
              const SingleActivator(LogicalKeyboardKey.keyS, meta: true): state.saveActiveText,
              const SingleActivator(LogicalKeyboardKey.keyZ, control: true): state.undoActiveText,
              const SingleActivator(LogicalKeyboardKey.keyZ, meta: true): state.undoActiveText,
              const SingleActivator(LogicalKeyboardKey.keyY, control: true): state.redoActiveText,
              const SingleActivator(LogicalKeyboardKey.keyY, meta: true): state.redoActiveText,
              const SingleActivator(LogicalKeyboardKey.keyZ, meta: true, shift: true): state.redoActiveText,
            },
            child: TextField(
            key: ValueKey<String>('${current.path}-$active'),
            controller: _controller,
            focusNode: _editorFocus,
            maxLines: null,
            expands: true,
            style: fideText(12, height: 18 / 12),
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              contentPadding: EdgeInsets.all(FideGap.x2),
            ),
            onChanged: state.updateActiveText,
            ),
          ),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: Padding(
            padding: const EdgeInsets.all(FideGap.x2),
            child: TextButton(
              onPressed: state.saveActiveText,
              child: const Text('保存此文件'),
            ),
          ),
        ),
      ],
    );
  }
}
