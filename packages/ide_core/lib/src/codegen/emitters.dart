/// 官方物料的 emitter 集合。
///
/// 生成器本身只认 `FideEmitter` 接口，不认识任何具体物料；把官方实现放在
/// 单独文件，第三方可以按同一接口注册自己的 emitter，不改 ide_core。
library;

import 'package:fide_design/fide_design.dart';

import '../project_model/node.dart';
import 'codegen.dart';

/// 注册全部官方物料 emitter。
Map<String, FideEmitter> fideOfficialEmitters() => <String, FideEmitter>{
  'ntars.text': const _TextEmitter(),
  'ntars.button': const _ButtonEmitter(),
  'ntars.card': const _CardEmitter(),
};

/// 文本：Text(value, style: TextStyle(...))。
final class _TextEmitter implements FideEmitter {
  const _TextEmitter();

  @override
  String get widgetId => 'ntars.text';

  @override
  String emitLeaf(FideNode node, Map<String, FideResolvedValue> resolved) {
    final value = _string(resolved['value']?.effective, 'value', node.id);
    final maxLines = _int(resolved['maxLines']?.effective ?? 2, 'maxLines');
    final overflow = _enum(
      resolved['overflow']?.effective ?? 'ellipsis',
      ['clip', 'ellipsis', 'fade'],
      'overflow',
    );

    final styleName = resolved['style']?.effective;
    final fontSize = _fontSize(styleName, node.id);
    final weight = _fontWeight(styleName);

    return 'Text(\n'
        '  ${_stringLiteral(value)},\n'
        '  maxLines: $maxLines,\n'
        '  overflow: TextOverflow.$overflow,\n'
        '  style: TextStyle(\n'
        '    fontSize: ${_numLiteral(fontSize)},\n'
        '    fontVariations: [FontVariation(\'wght\', ${_numLiteral(weight)})],\n'
        '  ),\n'
        ')';
  }

  @override
  String emitContainer(FideNode node, List<String> children) =>
      throw UnsupportedError('ntars.text 是叶子物料，不能作为容器生成。');
}

/// 按钮：FilledButton(label) 或 OutlinedButton/TextButton。
final class _ButtonEmitter implements FideEmitter {
  const _ButtonEmitter();

  @override
  String get widgetId => 'ntars.button';

  @override
  String emitLeaf(FideNode node, Map<String, FideResolvedValue> resolved) {
    final label = _string(resolved['label']?.effective, 'label', node.id);
    final variant = _enum(
      resolved['variant']?.effective ?? 'filled',
      ['filled', 'outlined', 'text'],
      'variant',
    );
    final enabled = _bool(resolved['enabled']?.effective ?? true, 'enabled');
    final widget = switch (variant) {
      'outlined' => 'OutlinedButton',
      'text' => 'TextButton',
      _ => 'FilledButton',
    };

    return '$widget(\n'
        '  onPressed: ${enabled ? '() {}' : 'null'},\n'
        '  child: Text(${_stringLiteral(label)}),\n'
        ')';
  }

  @override
  String emitContainer(FideNode node, List<String> children) =>
      throw UnsupportedError('ntars.button 是叶子物料，不能作为容器生成。');
}

/// 卡片容器：外层 Card，内部仍由 Flex 排布子节点。
final class _CardEmitter implements FideEmitter {
  const _CardEmitter();

  @override
  String get widgetId => 'ntars.card';

  @override
  String emitLeaf(FideNode node, Map<String, FideResolvedValue> resolved) =>
      throw UnsupportedError('ntars.card 是容器物料，不能作为叶子生成。');

  @override
  String emitContainer(FideNode node, List<String> children) {
    final layout = node.layout;
    if (layout == null) {
      throw ArgumentError.value(node.id, 'node.layout', '卡片容器缺少 layout。');
    }
    final gap = layout.gap > 0
        ? 'SizedBox(${layout.dir == FideLayoutDir.row ? 'width' : 'height'}: ${_numLiteral(layout.gap)})'
        : null;
    final spaced = <String>[];
    for (final child in children) {
      if (spaced.isNotEmpty && gap != null) spaced.add(gap);
      spaced.add(child);
    }

    final axis = layout.dir == FideLayoutDir.row
        ? 'Axis.horizontal'
        : 'Axis.vertical';
    final inner = 'Flex(\n'
        '  direction: $axis,\n'
        '  mainAxisSize: MainAxisSize.min,\n'
        '  children: [\n'
        '${spaced.map((e) => _indent(e, 4)).join(',\n')}\n'
        '  ],\n'
        ')';

    return 'Card(\n'
        '  clipBehavior: Clip.antiAlias,\n'
        '  child: Padding(\n'
        '    padding: const EdgeInsets.all(${_numLiteral(_padding(node))}),\n'
        '    child: ${_indent(inner, 4)},\n'
        '  ),\n'
        ')';
  }

  static double _padding(FideNode node) {
    final raw = node.props['padding'];
    if (raw is String) {
      final token = FideTokens.all[raw];
      if (token != null &&
          token.kind == FideTokenKind.space &&
          token.value is double) {
        return token.value as double;
      }
    }
    return FideSpaceRaw.x4;
  }
}

String _string(Object? value, String key, String nodeId) {
  if (value is String) return value;
  throw ArgumentError.value(value, key, '节点 $nodeId 的 $key 必须是字符串。');
}

int _int(Object? value, String key) {
  if (value is int) return value;
  if (value is double && value == value.truncateToDouble()) return value.toInt();
  throw ArgumentError.value(value, key, '$key 必须是整数。');
}

bool _bool(Object? value, String key) {
  if (value is bool) return value;
  throw ArgumentError.value(value, key, '$key 必须是布尔值。');
}

String _enum(Object? value, List<String> allowed, String key) {
  if (value is String && allowed.contains(value)) return value;
  throw ArgumentError.value(value, key, '$key 必须是 ${allowed.join('/')} 之一。');
}

double _fontSize(Object? style, String nodeId) {
  if (style is String) {
    final token = FideTokens.all[style];
    if (token != null &&
        token.kind == FideTokenKind.fontSize &&
        token.value is double) {
      return token.value as double;
    }
  }
  throw ArgumentError.value(
    style,
    'props.style',
    '节点 $nodeId 的 style 必须是已注册的字号令牌。',
  );
}

double _fontWeight(Object? style) {
  if (style is String) {
    final group = style.split('/').first;
    final prefix = switch (group) {
      'display' || 'title' => 'weight/title',
      'body' || 'label' => 'weight/body',
      _ => 'weight/body',
    };
    final token = FideTokens.all[prefix];
    if (token != null && token.value is double) return token.value as double;
  }
  return FideWeightRaw.body;
}

String _stringLiteral(String raw) => "'${raw
    .replaceAll(r'\', r'\\')
    .replaceAll("'", r"\'")
    .replaceAll('\n', r'\n')
    .replaceAll('\r', r'\r')
    .replaceAll('\t', r'\t')}'";

String _numLiteral(num value) => value is double
    ? (value == value.truncateToDouble()
        ? value.toStringAsFixed(1)
        : value.toString())
    : value.toString();

String _indent(String text, int spaces) {
  final pad = ' ' * spaces;
  return text.split('\n').map((line) => '$pad$line').join('\n');
}
