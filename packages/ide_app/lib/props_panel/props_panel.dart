/// 属性面板：显示选中节点的意图属性与覆盖层状态。
library;

import 'package:fide_core/fide_core.dart';
import 'package:fide_material_sdk/fide_material_sdk.dart';

import '../app/shell_state.dart';

import '../app/ui.dart';
import '../app/tokens.dart';

class PropsPanel extends StatelessWidget {
  const PropsPanel({
    super.key,
    required this.page,
    required this.selectedNodeId,
    required this.selectionDetail,
    required this.blocks,
    required this.breakpoint,
    required this.onOverride,
    required this.onClearOverrides,
  });

  final FidePageSnapshot? page;
  final String? selectedNodeId;
  final String? selectionDetail;
  final FideBlockRegistry? blocks;
  final String breakpoint;
  final ValueChanged<FideOverride> onOverride;
  final ValueChanged<String> onClearOverrides;

  @override
  Widget build(BuildContext context) {
    final node = selectedNodeId == null ? null : page?.node(selectedNodeId!);
    if (node == null) {
      return const _PropsEmpty();
    }

    final overrides = page!.delta.overrides.values
        .where((FideOverride o) => o.nodeId == node.id)
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: FideGap.x3),
          alignment: Alignment.centerLeft,
          child: Text(
            node.id,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: fideText(13, weight: 500, color: FideColors.ink),
          ),
        ),
        const Divider(height: 1, color: FideColors.lineSoft),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(FideGap.x3),
            children: [
              if (selectionDetail != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: FideGap.x3),
                  child: Text(
                    selectionDetail!,
                    style: fideText(11, color: FideColors.inkSecondary),
                  ),
                ),
              const _GroupLabel('身份'),
              _PropRow(label: 'kind', value: node.kind.name),
              const SizedBox(height: FideGap.x2),
              _PropRow(label: 'widget', value: node.widget ?? '—'),
              const SizedBox(height: FideGap.x4),
              _GroupLabel('内容 · 当前档位 $breakpoint'),
              for (final entry in node.props.entries) ...[
                _EditablePropRow(
                  label: entry.key,
                  baseValue: entry.value,
                  effective: _effective(node.id, entry.key, entry.value, page!, breakpoint),
                  spec: blocks?.byId(node.widget ?? '')?.props[entry.key],
                  tokenValues: blocks?.byId(node.widget ?? '')?.tokensFor(entry.key) ??
                      const <String>[],
                  onChanged: (value) => onOverride(FideOverride(
                    nodeId: node.id,
                    breakpoint: breakpoint,
                    path: 'props.${entry.key}',
                    value: value,
                  )),
                ),
                const SizedBox(height: FideGap.x2),
              ],
              if (node.props.isEmpty)
                const _PropRow(label: 'props', value: '（无）'),
              const SizedBox(height: FideGap.x2),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => onClearOverrides(node.id),
                  icon: const Icon(Icons.restart_alt, size: 14),
                  label: const Text('回收此节点全部覆盖'),
                ),
              ),
              const SizedBox(height: FideGap.x4),
              const _GroupLabel('响应式'),
              _PropRow(label: 'foldTo', value: node.foldTo?.name ?? '—'),
              const SizedBox(height: FideGap.x2),
              _PropRow(label: 'priority', value: '${node.priority}'),
              const SizedBox(height: FideGap.x4),
              _OverrideNotice(overrides: overrides),
            ],
          ),
        ),
      ],
    );
  }

  static Object? _effective(
    String nodeId,
    String prop,
    Object? base,
    FidePageSnapshot page,
    String breakpoint,
  ) {
    final resolved = FideCodegen.resolve(
      nodeId: nodeId,
      breakpoint: breakpoint,
      path: 'props.$prop',
      base: base,
      delta: page.delta,
    );
    return resolved.effective;
  }
}

class _GroupLabel extends StatelessWidget {
  const _GroupLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: FideGap.x2),
    child: Text(text, style: fideText(11, weight: 500, color: FideColors.inkTertiary)),
  );
}

class _PropRow extends StatelessWidget {
  const _PropRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SizedBox(
        width: 92,
        child: Padding(
          padding: const EdgeInsets.only(top: 7),
          child: Text(label, style: fideText(12, color: FideColors.inkSecondary)),
        ),
      ),
      Expanded(
        child: Container(
          height: 30,
          padding: const EdgeInsets.symmetric(horizontal: FideGap.x2),
          decoration: BoxDecoration(
            color: FideColors.surface,
            borderRadius: BorderRadius.circular(FideRadii.sm),
            border: Border.all(color: FideColors.line),
          ),
          alignment: Alignment.centerLeft,
          child: Row(
            children: [
              Flexible(
                child: Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: fideText(12, color: FideColors.ink),
                ),
              ),
            ],
          ),
        ),
      ),
    ],
  );
}

/// 按物料 spec 选择编辑器：bool 用开关、enum/tokenRef 用下拉、数字/字符串用输入。
///
/// 输入时即时写内存 delta；用户点「保存」才落盘。显示值取当前档位的
/// 有效值（base + delta），因此同一面板切档就能看到不同结果。
class _EditablePropRow extends StatefulWidget {
  const _EditablePropRow({
    required this.label,
    required this.baseValue,
    required this.effective,
    required this.spec,
    required this.tokenValues,
    required this.onChanged,
  });

  final String label;
  final Object? baseValue;
  final Object? effective;
  final FidePropSpec? spec;
  final List<String> tokenValues;
  final ValueChanged<Object?> onChanged;

  @override
  State<_EditablePropRow> createState() => _EditablePropRowState();
}

class _EditablePropRowState extends State<_EditablePropRow> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: '${widget.effective ?? ''}');
  }

  @override
  void didUpdateWidget(covariant _EditablePropRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    final text = '${widget.effective ?? ''}';
    if (widget.effective != oldWidget.effective && _controller.text != text) {
      _controller.text = text;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _commit(String raw) {
    final type = widget.spec?.type ?? FidePropType.string;
    final Object? value = switch (type) {
      FidePropType.int => int.tryParse(raw.trim()) ?? widget.baseValue,
      FidePropType.double => double.tryParse(raw.trim()) ?? widget.baseValue,
      FidePropType.bool => raw.trim().toLowerCase() == 'true',
      _ => raw,
    };
    widget.onChanged(value);
  }

  @override
  Widget build(BuildContext context) {
    final spec = widget.spec;
    final type = spec?.type;
    final options = switch (type) {
      FidePropType.enumeration => spec!.values,
      FidePropType.tokenRef => widget.tokenValues,
      _ => const <String>[],
    };
    final value = '${widget.effective ?? ''}';

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 92,
          child: Padding(
            padding: const EdgeInsets.only(top: 7),
            child: Text(widget.label,
                style: fideText(12, color: FideColors.inkSecondary)),
          ),
        ),
        Expanded(
          child: options.isNotEmpty
              ? Container(
                  height: 32,
                  padding: const EdgeInsets.symmetric(horizontal: FideGap.x2),
                  decoration: BoxDecoration(
                    color: FideColors.surface,
                    borderRadius: BorderRadius.circular(FideRadii.sm),
                    border: Border.all(color: FideColors.line),
                  ),
                  child: DropdownButton<String>(
                    value: options.contains(value) ? value : options.first,
                    isExpanded: true,
                    underline: const SizedBox(),
                    items: [
                      for (final option in options)
                        DropdownMenuItem(value: option, child: Text(option)),
                    ],
                    onChanged: (v) => widget.onChanged(v),
                  ),
                )
              : type == FidePropType.bool
                  ? SizedBox(
                      height: 32,
                      child: Switch(
                        value: widget.effective == true,
                        onChanged: (v) => widget.onChanged(v),
                      ),
                    )
                  : TextField(
                      controller: _controller,
                      onSubmitted: _commit,
                      onEditingComplete: () => _commit(_controller.text),
                      style: fideText(12, color: FideColors.ink),
                      decoration: InputDecoration(
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: FideGap.x2, vertical: 6),
                        border: const OutlineInputBorder(),
                        suffixIcon: widget.effective != widget.baseValue
                            ? const Icon(Icons.edit, size: 12)
                            : null,
                      ),
                    ),
        ),
      ],
    );
  }
}

class _OverrideNotice extends StatelessWidget {
  const _OverrideNotice({required this.overrides});
  final List<FideOverride> overrides;

  @override
  Widget build(BuildContext context) {
    if (overrides.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(FideGap.x2),
        decoration: BoxDecoration(
          color: FideColors.canvas,
          borderRadius: BorderRadius.circular(FideRadii.sm),
        ),
        child: Text(
          '没有覆盖，所有属性跟随生成基线。',
          style: fideText(11, color: FideColors.inkTertiary),
        ),
      );
    }
    return Container(
      padding: const EdgeInsets.all(FideGap.x2),
      decoration: BoxDecoration(
        color: FideColors.inset,
        borderRadius: BorderRadius.circular(FideRadii.sm),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${overrides.length} 处覆盖', style: fideText(12, weight: 500, color: FideColors.ink)),
          for (final o in overrides)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                '${o.breakpoint} · ${o.path} = ${o.value}',
                style: fideText(11, color: FideColors.inkSecondary),
              ),
            ),
        ],
      ),
    );
  }
}

class _PropsEmpty extends StatelessWidget {
  const _PropsEmpty();

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(FideGap.x5),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.tune, size: 28, color: FideColors.inkDisabled),
          const SizedBox(height: FideGap.x3),
          Text('没有选中节点', style: fideText(13, weight: 500, color: FideColors.inkSecondary)),
          const SizedBox(height: FideGap.x1),
          Text(
            '在大纲里点一个节点，这里显示它的属性与覆盖层。',
            textAlign: TextAlign.center,
            style: fideText(11, color: FideColors.inkTertiary, height: 16 / 11),
          ),
        ],
      ),
    ),
  );
}
