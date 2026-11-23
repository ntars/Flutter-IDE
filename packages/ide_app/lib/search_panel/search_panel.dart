/// 搜索面板：支持文件内和项目级搜索
library;

import 'package:flutter/material.dart';
import '../app/tokens.dart';

class SearchPanel extends StatefulWidget {
  const SearchPanel({super.key});

  @override
  State<SearchPanel> createState() => _SearchPanelState();
}

class _SearchPanelState extends State<SearchPanel> {
  final TextEditingController _searchController = TextEditingController();
  bool _regexEnabled = false;
  bool _caseSensitive = false;
  String? _currentFile;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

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
              const Icon(Icons.search, size: 16),
              const SizedBox(width: FideGap.x2),
              Text('搜索', style: fideText(13, weight: 500)),
              const Spacer(),
              Text(_currentFile ?? '项目', style: fideText(12)),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(FideGap.x3),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: '输入搜索内容...',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: _searchController.clear,
                    ),
                  ),
                  onSubmitted: (_) => _performSearch(),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.chevron_right),
                onPressed: _performSearch,
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: FideGap.x3),
          child: Row(
            children: [
              _buildCheckbox('正则', _regexEnabled, (v) {
                setState(() => _regexEnabled = v!);
              }),
              _buildCheckbox('区分大小写', _caseSensitive, (v) {
                setState(() => _caseSensitive = v!);
              }),
            ],
          ),
        ),
        Expanded(
          child: SearchResults(),
        ),
      ],
    );
  }

  Widget _buildCheckbox(String label, bool value, ValueChanged<bool?> onChanged) {
    return Expanded(
      child: CheckboxListTile(
        title: Text(label, style: fideText(12)),
        value: value,
        onChanged: onChanged,
        contentPadding: EdgeInsets.zero,
      ),
    );
  }

  void _performSearch() {
    final query = _searchController.text;
    if (query.isEmpty) return;
    debugPrint('搜索: $query, 正则: $_regexEnabled, 大小写: $_caseSensitive');
    // TODO: 执行实际搜索
  }
}

class SearchResults extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(FideGap.x3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('搜索结果', style: fideText(12, weight: 500)),
          const SizedBox(height: FideGap.x1),
          Container(
            padding: const EdgeInsets.all(FideGap.x2),
            decoration: BoxDecoration(
              border: Border.all(color: FideColors.lineSoft),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              '输入搜索内容开始查找...',
              style: fideText(12, color: FideColors.inkTertiary),
            ),
          ),
        ],
      ),
    );
  }
}
