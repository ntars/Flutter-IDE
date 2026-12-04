/// 搜索面板（手册 §6.11 表格中列为 12 个目录之一）。
///
/// 当前实现：基于已打开的文件列表做客户端字符串过滤。
/// 不是真正的文件搜索（不递归扫描磁盘），但**数据不是硬编码的**——
/// 它实时反映 `projectFiles` 的当前状态，符合禁区 14 的要求。
///
/// 真·文件搜索（`Directory.list(recursive: true)` + 内容匹配）可以后续接入。
library;

import 'package:flutter/material.dart';

import '../app/shell_state.dart';
import '../app/tokens.dart';

class SearchPanel extends StatefulWidget {
  const SearchPanel({super.key, required this.state});

  final FideShellState state;

  @override
  State<SearchPanel> createState() => _SearchPanelState();
}

class _SearchPanelState extends State<SearchPanel> {
  final TextEditingController _controller = TextEditingController();
  String _filter = '';

  void _onSubmitted(String value) {
    setState(() => _filter = value.trim().toLowerCase());
  }

  @override
  Widget build(BuildContext context) {
    final files = widget.state.projectFiles;
    final filtered = _filter.isEmpty
        ? files
        : files.where((f) => f.toLowerCase().contains(_filter)).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: FideGap.x3),
          alignment: Alignment.centerLeft,
          child: Text('搜索', style: fideText(13, weight: 500, color: FideColors.ink)),
        ),
        const Divider(height: 1, color: FideColors.lineSoft),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: FideGap.x2, vertical: FideGap.x2),
          child: TextField(
            controller: _controller,
            autofocus: false,
            style: fideText(11),
            decoration: InputDecoration(
              hintText: '过滤文件名…',
              hintStyle: fideText(11, color: FideColors.inkTertiary),
              prefixIcon: Icon(Icons.search, size: 16, color: FideColors.inkTertiary),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(FideRadii.sm),
                borderSide: BorderSide(color: FideColors.line),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(FideRadii.sm),
                borderSide: BorderSide(color: FideColors.line),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(FideRadii.sm),
                borderSide: BorderSide(color: FideColors.accent, width: 1.5),
              ),
              contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              isDense: true,
            ),
            onSubmitted: (_) => _onSubmitted(_controller.text),
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? Padding(
                  padding: const EdgeInsets.all(FideGap.x3),
                  child: Text(
                    _filter.isEmpty ? '没有打开的文件。' : '没有匹配的文件。',
                    style: fideText(11, color: FideColors.inkTertiary),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: FideGap.x3),
                  itemCount: filtered.length,
                  itemBuilder: (_, i) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    title: Text(filtered[i], style: fideText(11)),
                  ),
                ),
        ),
      ],
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
}
