/// 大纲面板：意图树的可拖拽投影。children 顺序 = 语义顺序。
library;

import 'package:fide_core/fide_core.dart';

import '../app/shell_state.dart';

import '../app/ui.dart';
import '../app/tokens.dart';

class OutlinePanel extends StatefulWidget {
  const OutlinePanel({
    super.key,
    required this.page,
    required this.selectedNodeId,
    required this.onSelect,
    required this.onMove,
    required this.onAdd,
    required this.availableBlockIds,
  });

  final FidePageSnapshot? page;
  final String? selectedNodeId;
  final ValueChanged<String?> onSelect;
  final void Function(String nodeId, String parentId, int index) onMove;
  final void Function(String parentId, String nodeId, String blockId) onAdd;
  final List<String> availableBlockIds;

  @override
  State<OutlinePanel> createState() => _OutlinePanelState();
}

class _OutlinePanelState extends State<OutlinePanel> {
  String? _draggingNodeId;

  @override
  Widget build(BuildContext context) {
    final page = widget.page;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PanelHeader(
          title: '大纲',
          hint: 'children 顺序 = 读屏顺序',
          onAdd: page == null
              ? null
              : () => _showAddDialog(context, page),
        ),
        const Divider(height: 1, color: FideColors.lineSoft),
        Expanded(
          child: page == null
              ? const _Empty(text: '没有加载意图大纲')
              : ListView(
                  padding: const EdgeInsets.symmetric(vertical: FideGap.x2),
                  children: [
                    for (final section in page.intent.page.sections)
                      for (final row in _flatten(section))
                        _OutlineRow(
                          nodeId: row.node.id,
                          label: row.node.isLeaf
                              ? '${row.node.id.split('.').last} · ${row.node.widget ?? '?'}'
                              : '${row.node.id} · container',
                          depth: row.depth,
                          isLeaf: row.node.isLeaf,
                          selected: widget.selectedNodeId == row.node.id,
                          onTap: () => widget.onSelect(row.node.id),
                          onDragStarted: () => _draggingNodeId = row.node.id,
                          onDragEnd: (_) => _draggingNodeId = null,
                          onWillAcceptWithDetails: (_) =>
                              _draggingNodeId != null &&
                              _draggingNodeId != row.node.id,
                          onAcceptWithDetails: (_) {
                            final source = _draggingNodeId;
                            _draggingNodeId = null;
                            final target = page.node(row.node.id);
                            if (source == null || target == null || !target.isContainer) {
                              return;
                            }
                            widget.onMove(source, target.id, target.children.length);
                          },
                        ),
                  ],
                ),
        ),
        const Divider(height: 1, color: FideColors.lineSoft),
        const Padding(
          padding: EdgeInsets.all(FideGap.x3),
          child: Text(
            '顺序即语义。拖到容器上改位置，点 + 添加物料；改动需点「保存」。',
            style: TextStyle(fontSize: 11, color: FideColors.inkTertiary),
          ),
        ),
      ],
    );
  }

  Future<void> _showAddDialog(BuildContext context, FidePageSnapshot page) async {
    final parent = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('选择父容器'),
        children: [
          for (final node in page.intent.page.walk().where((n) => n.isContainer))
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, node.id),
              child: Text(node.id),
            ),
        ],
      ),
    );
    if (parent == null) return;
    if (!context.mounted) return;
    final block = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('选择物料'),
        children: [
          for (final id in widget.availableBlockIds)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, id),
              child: Text(id),
            ),
        ],
      ),
    );
    if (block == null) return;
    if (!context.mounted) return;
    final nodeId = await showDialog<String>(
      context: context,
      builder: (context) {
        final controller = TextEditingController(text: '${block.split('.').last}.new');
        return AlertDialog(
          title: const Text('新节点 id'),
          content: TextField(controller: controller, autofocus: true),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('取消')),
            TextButton(
              onPressed: () => Navigator.pop(context, controller.text.trim()),
              child: const Text('添加'),
            ),
          ],
        );
      },
    );
    if (nodeId != null && nodeId.isNotEmpty) {
      widget.onAdd(parent, nodeId, block);
    }
  }

  static List<({FideNode node, int depth})> _flatten(FideNode node, [int depth = 0]) => [
    (node: node, depth: depth),
    for (final child in node.children) ..._flatten(child, depth + 1),
  ];
}

class _Empty extends StatelessWidget {
  const _Empty({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) => Center(
    child: Text(text, style: fideText(12, color: FideColors.inkTertiary)),
  );
}

class _OutlineRow extends StatelessWidget {
  const _OutlineRow({
    required this.nodeId,
    required this.label,
    required this.depth,
    required this.isLeaf,
    required this.selected,
    required this.onTap,
    required this.onDragStarted,
    required this.onDragEnd,
    required this.onWillAcceptWithDetails,
    required this.onAcceptWithDetails,
  });

  final String nodeId;
  final String label;
  final int depth;
  final bool isLeaf;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onDragStarted;
  final DragEndCallback onDragEnd;
  final bool Function(DragDownDetails details) onWillAcceptWithDetails;
  final void Function(DragDownDetails details) onAcceptWithDetails;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? FideColors.inset : Colors.transparent,
      child: Draggable<String>(
        onDragStarted: onDragStarted,
        onDragEnd: onDragEnd,
        feedback: Material(
          color: FideColors.surface,
          child: Padding(
            padding: const EdgeInsets.all(FideGap.x2),
            child: Text(label, style: fideText(11, color: FideColors.ink)),
          ),
        ),
        childWhenDragging: Opacity(opacity: 0.4, child: _rowContent()),
        data: nodeId,
        child: DragTarget<String>(
          onWillAcceptWithDetails: (details) => onWillAcceptWithDetails(
            DragDownDetails(globalPosition: details.offset),
          ),
          onAcceptWithDetails: (details) => onAcceptWithDetails(
            DragDownDetails(globalPosition: details.offset),
          ),
          builder: (context, candidate, rejected) => InkWell(
            onTap: onTap,
            child: _rowContent(),
          ),
        ),
      ),
    );
  }

  Widget _rowContent() {
    return Container(
          height: 30,
          padding: EdgeInsets.only(left: FideGap.x3 + depth * FideGap.x4),
          alignment: Alignment.centerLeft,
          child: Row(
            children: [
              Icon(
                isLeaf ? Icons.crop_square_outlined : Icons.article_outlined,
                size: 14,
                color: FideColors.inkTertiary,
              ),
              const SizedBox(width: FideGap.x2),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: fideText(
                    13,
                    weight: selected ? 500 : 330,
                    color: FideColors.ink,
                  ),
                ),
              ),
            ],
          ),
    );
  }
}

class _PanelHeader extends StatelessWidget {
  const _PanelHeader({required this.title, required this.hint, this.onAdd});
  final String title;
  final String hint;
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) => Container(
    height: 40,
    padding: const EdgeInsets.symmetric(horizontal: FideGap.x3),
    alignment: Alignment.centerLeft,
    child: Row(
      children: [
        Text(title, style: fideText(13, weight: 500, color: FideColors.ink)),
        const SizedBox(width: FideGap.x2),
        Expanded(
          child: Text(
            hint,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: fideText(11, color: FideColors.inkTertiary),
          ),
        ),
        if (onAdd != null)
          IconButton(
            onPressed: onAdd,
            icon: const Icon(Icons.add, size: 16),
            tooltip: '添加物料节点',
            visualDensity: VisualDensity.compact,
          ),
      ],
    ),
  );
}
