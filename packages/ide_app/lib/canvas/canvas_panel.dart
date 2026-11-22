/// 画布：源码驱动的预览 + 真实断点切换。
///
/// 不嵌入另一个 Flutter 进程（那需要平台视图或 VM 截帧，成本高且延迟大）。
/// 这里展示的是「当前 intent + delta 在选中断点下的节点树投影」，
/// 顶部会明确标注「源码预览 · 未连接 VM」，不会让用户误以为看到了运行时真值。
library;

import 'dart:math' as math;

import 'package:fide_core/fide_core.dart';

import '../app/shell_state.dart';
import '../app/ui.dart';
import '../app/tokens.dart';

/// 画布面板。
class CanvasPanel extends StatelessWidget {
  const CanvasPanel({
    super.key,
    required this.breakpoint,
    required this.onBreakpoint,
    required this.nodeCount,
    required this.connected,
    required this.snapshot,
    required this.selectedNodeId,
    required this.onSelect,
    required this.onMove,
    required this.onAdd,
    required this.availableBlockIds,
  });

  final String breakpoint;
  final ValueChanged<String> onBreakpoint;
  final int nodeCount;
  final bool connected;
  final FidePageSnapshot? snapshot;
  final String? selectedNodeId;
  final ValueChanged<String?> onSelect;
  final void Function(String nodeId, String parentId, int index) onMove;
  final void Function(String parentId, String nodeId, String blockId) onAdd;
  final List<String> availableBlockIds;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final compact = box.maxWidth < 520;
        final previewWidth = switch (breakpoint) {
          'compact' => 360.0,
          'medium' => 640.0,
          'expanded' => 1024.0,
          _ => 1440.0,
        };
        final scale = math.min(1.0, (box.maxWidth - 48) / previewWidth);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              height: 40,
              padding: const EdgeInsets.symmetric(horizontal: FideGap.x3),
              child: Row(
                children: [
                  Flexible(
                    child: Text('画布', overflow: TextOverflow.ellipsis,
                        style: fideText(13, weight: 500, color: FideColors.ink)),
                  ),
                  const SizedBox(width: FideGap.x2),
                  Flexible(
                    child: Text(connected ? '源码预览 · 未连接 VM' : '未加载项目',
                        overflow: TextOverflow.ellipsis,
                        style: fideText(11, color: FideColors.inkTertiary)),
                  ),
                  const Spacer(),
                  if (!compact)
                    for (final id in const ['compact', 'medium', 'expanded', 'large'])
                      Padding(
                        padding: const EdgeInsets.only(left: FideGap.x1),
                        child: _SizeChip(
                          label: id,
                          active: id == breakpoint,
                          onTap: () => onBreakpoint(id),
                        ),
                      ),
                ],
              ),
            ),
            const Divider(height: 1, color: FideColors.lineSoft),
            Expanded(
              child: Container(
                color: FideColors.canvas,
                alignment: Alignment.topCenter,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(FideGap.x4),
                  child: Center(
                    child: connected
                        ? Transform.scale(
                      scale: scale,
                      alignment: Alignment.topCenter,
                      child: SizedBox(
                        width: previewWidth,
                        child: _PreviewFrame(
                          breakpoint: breakpoint,
                          snapshot: snapshot,
                          selectedNodeId: selectedNodeId,
                          onSelect: onSelect,
                          onMove: onMove,
                          onAdd: onAdd,
                          availableBlockIds: availableBlockIds,
                        ),
                      ),
                    )
                        : const _Disconnected(),
                  ),
                ),
              ),
            ),
            if (compact)
              Padding(
                padding: const EdgeInsets.all(FideGap.x2),
                child: Wrap(
                  alignment: WrapAlignment.center,
                  spacing: FideGap.x1,
                  children: [
                    for (final id in const ['compact', 'medium', 'expanded', 'large'])
                      _SizeChip(
                        label: id,
                        active: id == breakpoint,
                        onTap: () => onBreakpoint(id),
                      ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

class _Disconnected extends StatelessWidget {
  const _Disconnected();

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      const Icon(Icons.play_circle_outline, size: 32, color: FideColors.inkDisabled),
      const SizedBox(height: FideGap.x3),
      Text('尚未加载项目',
          style: fideText(13, weight: 500, color: FideColors.inkSecondary)),
      const SizedBox(height: FideGap.x1),
      SizedBox(
        width: 320,
        child: Text(
          '在顶部输入项目根目录并点「打开」，这里会显示源码投影预览。',
          textAlign: TextAlign.center,
          style: fideText(11, color: FideColors.inkTertiary, height: 16 / 11),
        ),
      ),
    ],
  );
}

class _PreviewFrame extends StatefulWidget {
  const _PreviewFrame({
    required this.breakpoint,
    required this.snapshot,
    required this.selectedNodeId,
    required this.onSelect,
    required this.onMove,
    required this.onAdd,
    required this.availableBlockIds,
  });
  final String breakpoint;
  final FidePageSnapshot? snapshot;
  final String? selectedNodeId;
  final ValueChanged<String?> onSelect;
  final void Function(String nodeId, String parentId, int index) onMove;
  final void Function(String parentId, String nodeId, String blockId) onAdd;
  final List<String> availableBlockIds;

  @override
  State<_PreviewFrame> createState() => _PreviewFrameState();
}

class _PreviewFrameState extends State<_PreviewFrame> {

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: FideColors.surface,
      borderRadius: BorderRadius.circular(FideRadii.md),
      border: Border.all(color: FideColors.line),
    ),
    padding: const EdgeInsets.all(FideGap.x4),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text('页面投影', style: fideText(14, weight: 500, color: FideColors.ink)),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: FideColors.inset,
                borderRadius: BorderRadius.circular(FideRadii.pill),
              ),
              child: Text('${widget.snapshot?.intent.page.walk().length ?? 0} 节点 · ${widget.breakpoint}',
                  style: fideText(10, color: FideColors.inkSecondary)),
            ),
            const SizedBox(width: FideGap.x2),
            IconButton(
              onPressed: widget.snapshot == null
                  ? null
                  : () => _showAddDialog(widget.snapshot!, widget.availableBlockIds, widget.onAdd),
              icon: const Icon(Icons.add, size: 16),
              tooltip: '向容器添加物料节点',
            ),
          ],
        ),
        const SizedBox(height: FideGap.x3),
        const Divider(height: 1, color: FideColors.lineSoft),
        const SizedBox(height: FideGap.x4),
        if (widget.snapshot != null)
          for (final section in widget.snapshot!.intent.page.sections)
            for (final row in _flatten(section))
              _CanvasNodeRow(
                node: row.node,
                depth: row.depth,
                selected: widget.selectedNodeId == row.node.id,
                onSelect: () => widget.onSelect(row.node.id),
                onMove: widget.onMove,
              ),
      ],
    ),
  );

  static List<({FideNode node, int depth})> _flatten(FideNode node, [int depth = 0]) => [
    (node: node, depth: depth),
    for (final child in node.children) ..._flatten(child, depth + 1),
  ];

  Future<void> _showAddDialog(
    FidePageSnapshot page,
    List<String> blockIds,
    void Function(String parentId, String nodeId, String blockId) onAdd,
  ) async {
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
    if (parent == null || !mounted) return;
    final block = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('选择物料'),
        children: [
          for (final id in blockIds)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, id),
              child: Text(id),
            ),
        ],
      ),
    );
    if (block == null || !mounted) return;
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
    if (nodeId != null && nodeId.isNotEmpty) onAdd(parent, nodeId, block);
  }
}

class _CanvasNodeRow extends StatelessWidget {
  const _CanvasNodeRow({
    required this.node,
    required this.depth,
    required this.selected,
    required this.onSelect,
    required this.onMove,
  });

  final FideNode node;
  final int depth;
  final bool selected;
  final VoidCallback onSelect;
  final void Function(String nodeId, String parentId, int index) onMove;

  @override
  Widget build(BuildContext context) {
    final label = node.isLeaf ? '${node.id} · ${node.widget ?? '?'}' : '${node.id} · container';
    return Padding(
      padding: EdgeInsets.only(left: depth * FideGap.x4, bottom: FideGap.x2),
      child: Draggable<String>(
        data: node.id,
        feedback: Material(
          child: Padding(
            padding: const EdgeInsets.all(FideGap.x2),
            child: Text(label, style: fideText(11)),
          ),
        ),
        childWhenDragging: Opacity(opacity: 0.4, child: _content(label)),
        child: DragTarget<String>(
          onWillAcceptWithDetails: (details) => details.data != node.id && node.isContainer,
          onAcceptWithDetails: (details) => onMove(details.data, node.id, node.children.length),
          builder: (context, candidate, rejected) => InkWell(
            onTap: onSelect,
            child: _content(label, highlight: candidate.isNotEmpty),
          ),
        ),
      ),
    );
  }

  Widget _content(String label, {bool highlight = false}) => Container(
    height: node.isContainer ? 64 : 36,
    decoration: BoxDecoration(
      color: highlight || selected ? FideColors.inset : FideColors.canvas,
      borderRadius: BorderRadius.circular(FideRadii.sm),
      border: Border.all(color: selected ? FideColors.accent : FideColors.lineSoft),
    ),
    alignment: Alignment.centerLeft,
    padding: const EdgeInsets.symmetric(horizontal: FideGap.x3),
    child: Text(label, style: fideText(11, color: FideColors.inkTertiary)),
  );
}

class _SizeChip extends StatelessWidget {
  const _SizeChip({
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(FideRadii.pill),
      child: Container(
        height: 22,
        padding: const EdgeInsets.symmetric(horizontal: FideGap.x2),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active ? FideColors.inset : Colors.transparent,
          borderRadius: BorderRadius.circular(FideRadii.pill),
        ),
        child: Text(
          label,
          style: fideText(
            10,
            weight: active ? 500 : 330,
            color: active ? FideColors.ink : FideColors.inkTertiary,
          ),
        ),
      ),
    ),
  );
}
