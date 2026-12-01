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
  'ntars.divider': const _DividerEmitter(),
  'ntars.sizedbox': const _SizedBoxEmitter(),
  'ntars.center': const _CenterEmitter(),
  'ntars.padding': const _PaddingEmitter(),
  'ntars.align': const _AlignEmitter(),
  'ntars.stack': const _StackEmitter(),
  'ntars.wrap': const _WrapEmitter(),
  'ntars.container': const _ContainerEmitter(),
  'ntars.richtext': const _RichTextEmitter(),
  'ntars.icon': const _IconEmitter(),
  'ntars.image': const _ImageEmitter(),
  'ntars.listtile': const _ListTileEmitter(),
  'ntars.datatable': const _DataTableEmitter(),
  'ntars.chip': const _ChipEmitter(),
  'ntars.elevated_button':
      const _ButtonFamilyEmitter('ntars.elevated_button', 'ElevatedButton'),
  'ntars.outlined_button':
      const _ButtonFamilyEmitter('ntars.outlined_button', 'OutlinedButton'),
  'ntars.text_button':
      const _ButtonFamilyEmitter('ntars.text_button', 'TextButton'),
  'ntars.icon_button': const _IconButtonEmitter(),
  'ntars.segmented_button': const _SegmentedButtonEmitter(),
  'ntars.fab': const _FabEmitter(),
  'ntars.textfield': const _TextFieldEmitter(),
  'ntars.textformfield': const _TextFormFieldEmitter(),
  'ntars.checkbox': const _CheckboxEmitter(),
  'ntars.checkboxlisttile': const _CheckboxListTileEmitter(),
  'ntars.radio': const _RadioEmitter(),
  'ntars.radiolisttile': const _RadioListTileEmitter(),
  'ntars.switch': const _SwitchEmitter(),
  'ntars.switchlisttile': const _SwitchListTileEmitter(),
  'ntars.slider': const _SliderEmitter(),
  'ntars.dropdown_button': const _DropdownButtonEmitter(),
  'ntars.dropdown_button_form_field': const _DropdownButtonFormFieldEmitter(),
  'ntars.dropdown_menu': const _DropdownMenuEmitter(),
  'ntars.range_slider': const _RangeSliderEmitter(),
  'ntars.search_bar': const _SearchBarEmitter(),
  'ntars.autocomplete': const _AutocompleteEmitter(),
  'ntars.alert_dialog': const _AlertDialogEmitter(),
  'ntars.simple_dialog': const _SimpleDialogEmitter(),
  'ntars.dialog': const _DialogEmitter(),
  'ntars.bottom_sheet': const _BottomSheetEmitter(),
  'ntars.snackbar': const _SnackBarEmitter(),
  'ntars.tooltip': const _TooltipEmitter(),
  'ntars.app_bar': const _AppBarEmitter(),
  'ntars.navigation_bar': const _NavigationBarEmitter(),
  'ntars.navigation_rail': const _NavigationRailEmitter(),
  'ntars.navigation_drawer': const _NavigationDrawerEmitter(),
  'ntars.tab_bar': const _TabBarEmitter(),
  'ntars.tab_bar_view': const _TabBarViewEmitter(),
  'ntars.bottom_app_bar': const _BottomAppBarEmitter(),
  'ntars.stepper': const _StepperEmitter(),
  'ntars.circular_progress_indicator':
      const _CircularProgressIndicatorEmitter(),
  'ntars.linear_progress_indicator': const _LinearProgressIndicatorEmitter(),
  'ntars.badge': const _BadgeEmitter(),
  'ntars.banner': const _BannerEmitter(),
  'ntars.placeholder': const _PlaceholderEmitter(),
  'ntars.refresh_indicator': const _RefreshIndicatorEmitter(),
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
        '  ${_argLine('style', _textStyle(fontSize, weight), 2)},\n'
        ')';
  }

  @override
  String emitContainer(FideNode node, List<String> children) =>
      throw UnsupportedError('ntars.text 是叶子物料，不能作为容器生成。');
}

/// 主按钮：`FilledButton(child: Text(...))`。
final class _ButtonEmitter implements FideEmitter {
  const _ButtonEmitter();

  @override
  String get widgetId => 'ntars.button';

  @override
  String emitLeaf(FideNode node, Map<String, FideResolvedValue> resolved) =>
      _buttonBody('FilledButton', node, resolved);

  @override
  String emitContainer(FideNode node, List<String> children) =>
      throw UnsupportedError('ntars.button 是叶子物料，不能作为容器生成。');
}

/// 其余三种文字按钮：类名不同，属性与产物形状与主按钮完全一样。
///
/// 用参数化而不是三个类：三份 `onPressed + child` 的拼装只要有一处漏了
/// `enabled` 分支，那一个物料的禁用态就会静默失效。
final class _ButtonFamilyEmitter implements FideEmitter {
  const _ButtonFamilyEmitter(this.widgetId, this.widgetName);

  @override
  final String widgetId;

  /// 生成的 Dart 类名，如 `ElevatedButton`。
  final String widgetName;

  @override
  String emitLeaf(FideNode node, Map<String, FideResolvedValue> resolved) =>
      _buttonBody(widgetName, node, resolved);

  @override
  String emitContainer(FideNode node, List<String> children) =>
      throw UnsupportedError('$widgetId 是叶子物料，不能作为容器生成。');
}

/// 三个文字按钮共用的一段产物拼装。
String _buttonBody(
  String widgetName,
  FideNode node,
  Map<String, FideResolvedValue> resolved,
) {
  final label = _string(resolved['label']?.effective, 'label', node.id);
  final enabled = _bool(resolved['enabled']?.effective ?? true, 'enabled');
  return '$widgetName(\n'
      '  onPressed: ${enabled ? '() {}' : 'null'},\n'
      '  child: Text(${_stringLiteral(label)}),\n'
      ')';
}

/// 图标按钮：`IconButton(icon:, tooltip:, onPressed:)`。
///
/// `tooltip` 是图标按钮唯一的语义来源，缺省不编一个「按钮」出来——
/// 编了读屏听到的就是废话。
final class _IconButtonEmitter implements FideEmitter {
  const _IconButtonEmitter();

  @override
  String get widgetId => 'ntars.icon_button';

  @override
  String emitLeaf(FideNode node, Map<String, FideResolvedValue> resolved) {
    final icon = _enum(resolved['icon']?.effective, fideIconNames, 'icon');
    final tooltip = resolved['tooltip']?.effective;
    final size = _fontSizeOrNull(resolved['size']?.effective);
    final enabled = _bool(resolved['enabled']?.effective ?? true, 'enabled');

    final iconArgs = size == null
        ? 'Icons.$icon'
        : 'Icons.$icon, size: ${_numLiteral(size)}';
    final args = <String>[
      'onPressed: ${enabled ? '() {}' : 'null'}',
      'icon: Icon($iconArgs)',
      if (tooltip is String && tooltip.isNotEmpty)
        'tooltip: ${_stringLiteral(tooltip)}',
    ];
    return 'IconButton(\n  ${args.join(',\n  ')},\n)';
  }

  @override
  String emitContainer(FideNode node, List<String> children) =>
      throw UnsupportedError('ntars.icon_button 是叶子物料，不能作为容器生成。');
}

/// 分段按钮：`SegmentedButton<int>(segments:, selected:, onSelectionChanged:)`。
final class _SegmentedButtonEmitter implements FideEmitter {
  const _SegmentedButtonEmitter();

  @override
  String get widgetId => 'ntars.segmented_button';

  @override
  String emitLeaf(FideNode node, Map<String, FideResolvedValue> resolved) {
    final segments = _stringList(resolved['segments']?.effective, 'segments');
    if (segments.isEmpty) {
      throw ArgumentError.value(
        resolved['segments']?.effective,
        'segments',
        '节点 ${node.id} 的分段按钮至少要有一段。',
      );
    }
    final selected = _int(resolved['selected']?.effective ?? 0, 'selected');
    if (selected < 0 || selected >= segments.length) {
      throw ArgumentError.value(
        selected,
        'selected',
        '节点 ${node.id} 的选中下标 $selected 超出 0..${segments.length - 1}。',
      );
    }
    final enabled = _bool(resolved['enabled']?.effective ?? true, 'enabled');

    final lines = [
      for (var index = 0; index < segments.length; index++)
        'ButtonSegment<int>('
            'value: $index, '
            'label: Text(${_stringLiteral(segments[index])}))',
    ].join(',\n');

    return 'SegmentedButton<int>(\n'
        '  segments: [\n'
        '${_indent(lines, 4)},\n'
        '  ],\n'
        '  selected: const {$selected},\n'
        '  onSelectionChanged: ${enabled ? '(selection) {}' : 'null'},\n'
        ')';
  }

  @override
  String emitContainer(FideNode node, List<String> children) =>
      throw UnsupportedError('ntars.segmented_button 是叶子物料，不能作为容器生成。');
}

/// 悬浮按钮：有 `label` 走 `.extended`，没有则紧凑形态。
final class _FabEmitter implements FideEmitter {
  const _FabEmitter();

  @override
  String get widgetId => 'ntars.fab';

  @override
  String emitLeaf(FideNode node, Map<String, FideResolvedValue> resolved) {
    final icon = _enum(resolved['icon']?.effective, fideIconNames, 'icon');
    final label = resolved['label']?.effective;
    final enabled = _bool(resolved['enabled']?.effective ?? true, 'enabled');
    final onPressed = 'onPressed: ${enabled ? '() {}' : 'null'}';

    if (label is String && label.isNotEmpty) {
      return 'FloatingActionButton.extended(\n'
          '  $onPressed,\n'
          '  icon: Icon(Icons.$icon),\n'
          '  label: Text(${_stringLiteral(label)}),\n'
          ')';
    }
    return 'FloatingActionButton(\n'
        '  $onPressed,\n'
        '  child: Icon(Icons.$icon),\n'
        ')';
  }

  @override
  String emitContainer(FideNode node, List<String> children) =>
      throw UnsupportedError('ntars.fab 是叶子物料，不能作为容器生成。');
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

/// 列表类物料共用的下标读取：必须在 `0..length-1` 内。
int _indexOf(
  FideNode node,
  Map<String, FideResolvedValue> resolved,
  List<String> items,
  String key,
) {
  final index = _int(resolved[key]?.effective ?? 0, key);
  if (index < 0 || index >= items.length) {
    throw ArgumentError.value(
      index,
      key,
      '节点 ${node.id} 的 $key=$index 超出 0..${items.length - 1}。',
    );
  }
  return index;
}

/// 角标的文字（从节点 props 直接取，容器 emitter 拿不到 resolved 参数）。
String? resolved_label(FideNode node) {
  final raw = node.props['label'];
  if (raw is! String || raw.isEmpty) return null;
  return raw;
}

/// 下拉类物料共用的候选列表读取：空列表直接抛。
List<String> _itemsOf(FideNode node, Map<String, FideResolvedValue> resolved) {
  final items = _stringList(resolved['items']?.effective, 'items');
  if (items.isEmpty) {
    throw ArgumentError.value(
      resolved['items']?.effective,
      'items',
      '节点 ${node.id} 的下拉至少要有一个候选项。',
    );
  }
  return items;
}

/// 下拉类共用的选中值读取：必须是候选之一，否则 Flutter 会断言崩溃。
///
/// 返回可直接写进产物的表达式文本（`null` 或字符串字面量）。
String _selectedOf(
  FideNode node,
  Map<String, FideResolvedValue> resolved,
  List<String> items, {
  bool allowEmpty = false,
}) {
  final raw = resolved['value']?.effective ?? resolved['initialSelection']?.effective;
  if (raw is! String || raw.isEmpty) {
    if (allowEmpty) return 'null';
    return 'null';
  }
  if (!items.contains(raw)) {
    throw ArgumentError.value(
      raw,
      'value',
      '节点 ${node.id} 的选中值「$raw」不在候选项 ${items.join(' / ')} 里。',
    );
  }
  return _stringLiteral(raw);
}

/// 生成 `DropdownMenuItem<String>(...)` 列表的一行行文本。
String _dropdownItems(List<String> items) => items
    .map(
      (item) => 'DropdownMenuItem<String>('
          'value: ${_stringLiteral(item)}, '
          'child: Text(${_stringLiteral(item)}))',
    )
    .join(',\n');

/// `InputDecoration(...)`；两个字段都空时返回 `null`，让调用方整块不写。
String? _inputDecoration(Object? hint, Object? label) {
  final args = <String>[
    if (hint is String && hint.isNotEmpty) 'hintText: ${_stringLiteral(hint)}',
    if (label is String && label.isNotEmpty)
      'labelText: ${_stringLiteral(label)}',
  ];
  if (args.isEmpty) return null;
  return 'InputDecoration(\n${_indent(args.join(',\n'), 4)},\n  )';
}

/// 拼一个「若干具名参数」的构造调用；一个参数都没有时给 `const` 简写。
///
/// 空参数不能写成 `TextField(\n  ,\n)`：多一个逗号就是语法错误，而 `dart
/// format` 不会替你修。
String _argsWidget(String widget, List<String> args) {
  if (args.isEmpty) return 'const $widget()';
  return '$widget(\n  ${args.join(',\n  ')},\n)';
}

String _stringLiteral(String raw) => "'${raw
    .replaceAll(r'\', r'\\')
    .replaceAll("'", r"\'")
    .replaceAll('\n', r'\n')
    .replaceAll('\r', r'\r')
    .replaceAll('\t', r'\t')}'";

/// 分隔线：`Divider(thickness:, height:)`。
final class _DividerEmitter implements FideEmitter {
  const _DividerEmitter();

  @override
  String get widgetId => 'ntars.divider';

  @override
  String emitLeaf(FideNode node, Map<String, FideResolvedValue> resolved) {
    final thickness = _double(
      resolved['thickness']?.effective ?? 1.0,
      'thickness',
    );
    final spacing = _double(resolved['spacing']?.effective ?? 1.0, 'spacing');
    return 'Divider(\n'
        '  thickness: ${_numLiteral(thickness)},\n'
        '  height: ${_numLiteral(spacing)},\n'
        ')';
  }

  @override
  String emitContainer(FideNode node, List<String> children) =>
      throw UnsupportedError('ntars.divider 是叶子物料，不能作为容器生成。');
}

/// 固定尺寸占位：`SizedBox(width:, height:)`。
///
/// 宽高都缺省时写 `const SizedBox.shrink()`：`SizedBox()` 在 `const` 树里
/// 是允许的，但它没有约束，等于一个空节点；`shrink()` 至少说明「这里
/// 什么都不占」。
final class _SizedBoxEmitter implements FideEmitter {
  const _SizedBoxEmitter();

  @override
  String get widgetId => 'ntars.sizedbox';

  @override
  String emitLeaf(FideNode node, Map<String, FideResolvedValue> resolved) {
    final width = _spaceOrNull(resolved['width']?.effective);
    final height = _spaceOrNull(resolved['height']?.effective);
    if (width == null && height == null) return 'const SizedBox.shrink()';
    final args = <String>[
      if (width != null) 'width: ${_numLiteral(width)}',
      if (height != null) 'height: ${_numLiteral(height)}',
    ];
    return 'SizedBox(${args.join(', ')})';
  }

  @override
  String emitContainer(FideNode node, List<String> children) =>
      throw UnsupportedError('ntars.sizedbox 是叶子物料，不能作为容器生成。');
}

/// 居中容器：`Center(child: …)`。
///
/// 多个子节点时包一层 `Flex` 而不是只取第一个：静默丢掉意图里写下的节点，
/// 是最难查的一类「生成结果和我写的不一样」。
final class _CenterEmitter implements FideEmitter {
  const _CenterEmitter();

  @override
  String get widgetId => 'ntars.center';

  @override
  String emitLeaf(FideNode node, Map<String, FideResolvedValue> resolved) =>
      throw UnsupportedError('ntars.center 是容器物料，不能作为叶子生成。');

  @override
  String emitContainer(FideNode node, List<String> children) {
    final horizontalOnly = _bool(
      node.props['horizontalOnly'] ?? false,
      'horizontalOnly',
    );
    if (children.isEmpty) {
      return horizontalOnly
          ? 'const Align(alignment: Alignment.centerLeft)'
          : 'const Center()';
    }
    final inner = children.length == 1
        ? children.single
        : 'Flex(\n'
            '  direction: Axis.vertical,\n'
            '  mainAxisSize: MainAxisSize.min,\n'
            '  children: [\n'
            '${children.map((e) => _indent(e, 4)).join(',\n')}\n'
            '  ],\n'
            ')';
    if (horizontalOnly) {
      return 'Align(\n'
          '  alignment: Alignment.centerLeft,\n'
          '  ${_childLine(inner, 2)},\n'
          ')';
    }
    return 'Center(\n'
        '  ${_childLine(inner, 2)},\n'
        ')';
  }
}

/// 内边距：有分量就用 `EdgeInsets.symmetric`，否则 `EdgeInsets.all`。
final class _PaddingEmitter implements FideEmitter {
  const _PaddingEmitter();

  @override
  String get widgetId => 'ntars.padding';

  @override
  String emitLeaf(FideNode node, Map<String, FideResolvedValue> resolved) =>
      throw UnsupportedError('ntars.padding 是容器物料，不能作为叶子生成。');

  @override
  String emitContainer(FideNode node, List<String> children) {
    final horizontal = _spaceOrNull(node.props['horizontal']);
    final vertical = _spaceOrNull(node.props['vertical']);
    // 分量优先于 all：`horizontal` 写了而 `all` 也写了时，用户最可能想表达
    // 「左右按 horizontal、上下按 all」这种组合，而不是让 all 整体压过分量。
    final bool symmetric;
    final double a;
    final double b;
    if (horizontal != null || vertical != null) {
      symmetric = true;
      a = horizontal ?? _spaceOrNull(node.props['all']) ?? 0.0;
      b = vertical ?? _spaceOrNull(node.props['all']) ?? 0.0;
    } else {
      symmetric = false;
      a = _spaceOrNull(node.props['all']) ?? FideSpaceRaw.x4;
      b = 0.0;
    }

    final padding = symmetric
        ? 'EdgeInsets.symmetric(horizontal: ${_numLiteral(a)}, '
            'vertical: ${_numLiteral(b)})'
        : 'EdgeInsets.all(${_numLiteral(a)})';

    return 'Padding(\n'
        '  padding: $padding,\n'
        '  ${_childLine(_singleChild(children), 2)},\n'
        ')';
  }
}

/// 对齐：`Align(alignment: Alignment.x)`。
final class _AlignEmitter implements FideEmitter {
  const _AlignEmitter();

  @override
  String get widgetId => 'ntars.align';

  @override
  String emitLeaf(FideNode node, Map<String, FideResolvedValue> resolved) =>
      throw UnsupportedError('ntars.align 是容器物料，不能作为叶子生成。');

  @override
  String emitContainer(FideNode node, List<String> children) {
    final alignment = _enum(
      node.props['alignment'] ?? 'centerLeft',
      const [
        'topLeft', 'topCenter', 'topRight',
        'centerLeft', 'center', 'centerRight',
        'bottomLeft', 'bottomCenter', 'bottomRight',
      ],
      'alignment',
    );
    return 'Align(\n'
        '  alignment: Alignment.$alignment,\n'
        '  ${_childLine(_singleChild(children), 2)},\n'
        ')';
  }
}

/// 层叠：`Stack(children: [...])`，子节点允许重叠。
final class _StackEmitter implements FideEmitter {
  const _StackEmitter();

  @override
  String get widgetId => 'ntars.stack';

  @override
  String emitLeaf(FideNode node, Map<String, FideResolvedValue> resolved) =>
      throw UnsupportedError('ntars.stack 是容器物料，不能作为叶子生成。');

  @override
  String emitContainer(FideNode node, List<String> children) {
    if (children.isEmpty) return 'const Stack()';
    final alignment = _enum(
      node.props['alignment'] ?? 'topLeft',
      const [
        'topLeft', 'topCenter', 'topRight',
        'centerLeft', 'center', 'centerRight',
        'bottomLeft', 'bottomCenter', 'bottomRight',
      ],
      'alignment',
    );
    return 'Stack(\n'
        '  alignment: Alignment.$alignment,\n'
        '  children: [\n'
        '${children.map((e) => _indent(e, 4)).join(',\n')}\n'
        '  ],\n'
        ')';
  }
}

/// 换行：`Wrap(spacing:, runSpacing:, children: [...])`。
final class _WrapEmitter implements FideEmitter {
  const _WrapEmitter();

  @override
  String get widgetId => 'ntars.wrap';

  @override
  String emitLeaf(FideNode node, Map<String, FideResolvedValue> resolved) =>
      throw UnsupportedError('ntars.wrap 是容器物料，不能作为叶子生成。');

  @override
  String emitContainer(FideNode node, List<String> children) {
    if (children.isEmpty) return 'const Wrap()';
    final spacing = _spaceOrNull(node.props['spacing']) ?? FideSpaceRaw.x2;
    // runSpacing 缺省跟随 spacing：两行贴在一起比一行挤着更难读。
    final runSpacing = _spaceOrNull(node.props['runSpacing']) ?? spacing;
    final direction = _enum(
      node.props['direction'] ?? 'horizontal',
      const ['horizontal', 'vertical'],
      'direction',
    );
    return 'Wrap(\n'
        '  direction: Axis.$direction,\n'
        '  spacing: ${_numLiteral(spacing)},\n'
        '  runSpacing: ${_numLiteral(runSpacing)},\n'
        '  children: [\n'
        '${children.map((e) => _indent(e, 4)).join(',\n')}\n'
        '  ],\n'
        ')';
  }
}

/// 容器：留白 + 可选固定尺寸。
///
/// 与 `Padding` 的区别只在于「能不能同时给宽高」。写成两个物料而不是
/// 一个带 `hasSize` 开关的物料：开关型物料会让 spec 里出现互斥属性组合，
/// 属性面板就要开始做「填了 A 就不许填 B」的联动，那是 v2 的事。
final class _ContainerEmitter implements FideEmitter {
  const _ContainerEmitter();

  @override
  String get widgetId => 'ntars.container';

  @override
  String emitLeaf(FideNode node, Map<String, FideResolvedValue> resolved) =>
      throw UnsupportedError('ntars.container 是容器物料，不能作为叶子生成。');

  @override
  String emitContainer(FideNode node, List<String> children) {
    final padding = _spaceOrNull(node.props['padding']);
    final width = _spaceOrNull(node.props['width']);
    final height = _spaceOrNull(node.props['height']);

    final args = <String>[];
    if (padding != null) {
      args.add('padding: EdgeInsets.all(${_numLiteral(padding)})');
    }
    if (width != null) args.add('width: ${_numLiteral(width)}');
    if (height != null) args.add('height: ${_numLiteral(height)}');
    args.add(_childLine(_singleChild(children), 2));

    if (args.length == 1) {
      // 只有一个 child 时 Container 没有任何作用，退化成直接包 child，
      // 免得产物里出现一串无意义的 `Container(child: Container(…))`。
      return _singleChild(children);
    }
    return 'Container(\n  ${args.join(',\n  ')},\n)';
  }
}

/// 图标名的白名单，与 `blocks/icon/spec.yaml` 的 `values` 逐项相等。
///
/// 生成器不假设「校验器一定拦住」：物料协议可以被替换，而 `Icons.不存在`
/// 是编译错误，不是运行时缺图。所以这里再挡一次。两处一致性由
/// `packages/ide_core/test/icon_names_test.dart` 读 spec 比对，防止漂移。
const List<String> fideIconNames = <String>[
  'home',
  'settings',
  'search',
  'person',
  'favorite',
  'add',
  'close',
  'check',
  'arrow_back',
  'arrow_forward',
  'more_horiz',
  'menu',
  'notifications',
  'delete',
  'edit',
  'info',
];

/// 图标：`Icon(Icons.name, size:, semanticLabel:)`。
final class _IconEmitter implements FideEmitter {
  const _IconEmitter();

  @override
  String get widgetId => 'ntars.icon';

  @override
  String emitLeaf(FideNode node, Map<String, FideResolvedValue> resolved) {
    final name = _enum(resolved['name']?.effective, fideIconNames, 'name');
    final size = _fontSizeOrNull(resolved['size']?.effective);
    final label = resolved['semanticLabel']?.effective;

    final args = <String>['Icons.$name'];
    if (size != null) args.add('size: ${_numLiteral(size)}');
    if (label is String && label.isNotEmpty) {
      args.add('semanticLabel: ${_stringLiteral(label)}');
    }
    return 'Icon(\n  ${args.join(',\n  ')},\n)';
  }

  @override
  String emitContainer(FideNode node, List<String> children) =>
      throw UnsupportedError('ntars.icon 是叶子物料，不能作为容器生成。');
}

/// 富文本：`RichText(text: TextSpan(children: [...]))`。
///
/// 一致性由测试守住：同一段文字里 `highlight` 出现几次，产物里就有几个
/// 带独立样式的 `TextSpan`。只切第一处是刻意的——多段强调需要 (文本, 样式)
/// 二元组，而 v1.0 的 list 属性只收字符串。
final class _RichTextEmitter implements FideEmitter {
  const _RichTextEmitter();

  @override
  String get widgetId => 'ntars.richtext';

  @override
  String emitLeaf(FideNode node, Map<String, FideResolvedValue> resolved) {
    final text = _string(resolved['text']?.effective, 'text', node.id);
    final styleName = resolved['style']?.effective;
    final baseSize = _fontSize(styleName, node.id);
    final baseWeight = _fontWeight(styleName);
    final maxLines = _int(resolved['maxLines']?.effective ?? 2, 'maxLines');

    final hiStyleName = resolved['highlightStyle']?.effective;
    final hiSize = hiStyleName == null
        ? baseSize
        : _fontSize(hiStyleName, node.id);
    // 没给强调字号时至少加粗：用户勾了「强调」却看不出差别，等于没做。
    final hiWeight = hiStyleName == null
        ? FideWeightRaw.strong
        : _fontWeight(hiStyleName);

    final raw = resolved['highlight']?.effective;
    final highlight = raw is String ? raw : '';

    final segments = <(String, bool)>[];
    final at = highlight.isEmpty ? -1 : text.indexOf(highlight);
    if (at < 0) {
      segments.add((text, false));
    } else {
      if (at > 0) segments.add((text.substring(0, at), false));
      segments.add((text.substring(at, at + highlight.length), true));
      final rest = text.substring(at + highlight.length);
      if (rest.isNotEmpty) segments.add((rest, false));
    }

    final children = segments.map((segment) {
      final (body, isHit) = segment;
      if (!isHit) {
        return 'TextSpan(text: ${_stringLiteral(body)})';
      }
      final style = _argLine('style', _textStyle(hiSize, hiWeight), 2);
      return 'TextSpan(\n  text: ${_stringLiteral(body)},\n  $style,\n)';
    }).join(',\n');

    final span = 'TextSpan(\n'
        '  ${_argLine('style', _textStyle(baseSize, baseWeight), 2)},\n'
        '  children: [\n'
        '${_indent(children, 4)},\n'
        '  ],\n'
        ')';

    return 'RichText(\n'
        '  maxLines: $maxLines,\n'
        '  overflow: TextOverflow.ellipsis,\n'
        '  ${_argLine('text', span, 2)},\n'
        ')';
  }

  @override
  String emitContainer(FideNode node, List<String> children) =>
      throw UnsupportedError('ntars.richtext 是叶子物料，不能作为容器生成。');
}

/// 图片：`Image.asset(path, fit:, width:, height:, semanticLabel:)`。
///
/// 路径不存在不会被这里拦住——内核不碰文件系统。这是
/// `validator/asset_check.dart` 的职责，由调用方注入「文件是否存在」的判定。
final class _ImageEmitter implements FideEmitter {
  const _ImageEmitter();

  @override
  String get widgetId => 'ntars.image';

  @override
  String emitLeaf(FideNode node, Map<String, FideResolvedValue> resolved) {
    final path = _string(resolved['path']?.effective, 'path', node.id);
    final fit = _enum(
      resolved['fit']?.effective ?? 'cover',
      ['cover', 'contain', 'fill', 'fitWidth', 'fitHeight', 'none'],
      'fit',
    );
    final width = _spaceOrNull(resolved['width']?.effective);
    final height = _spaceOrNull(resolved['height']?.effective);
    final label = resolved['semanticLabel']?.effective;

    final args = <String>[
      _stringLiteral(path),
      'fit: BoxFit.$fit',
      if (width != null) 'width: ${_numLiteral(width)}',
      if (height != null) 'height: ${_numLiteral(height)}',
      if (label is String && label.isNotEmpty)
        'semanticLabel: ${_stringLiteral(label)}',
    ];
    return 'Image.asset(\n  ${args.join(',\n  ')},\n)';
  }

  @override
  String emitContainer(FideNode node, List<String> children) =>
      throw UnsupportedError('ntars.image 是叶子物料，不能作为容器生成。');
}

/// 列表项：`ListTile(leading:, title:, subtitle:, trailing:, enabled:)`。
final class _ListTileEmitter implements FideEmitter {
  const _ListTileEmitter();

  @override
  String get widgetId => 'ntars.listtile';

  @override
  String emitLeaf(FideNode node, Map<String, FideResolvedValue> resolved) {
    final title = _string(resolved['title']?.effective, 'title', node.id);
    final leading = resolved['leadingIcon']?.effective;
    final subtitle = resolved['subtitle']?.effective;
    final trailing = resolved['trailingText']?.effective;
    final enabled = resolved['enabled']?.effective ?? true;

    final args = <String>[];
    if (leading is String && leading.isNotEmpty) {
      final icon = _enum(leading, fideIconNames, 'leadingIcon');
      args.add('leading: Icon(Icons.$icon)');
    }
    args.add('title: Text(${_stringLiteral(title)})');
    if (subtitle is String && subtitle.isNotEmpty) {
      args.add('subtitle: Text(${_stringLiteral(subtitle)})');
    }
    if (trailing is String && trailing.isNotEmpty) {
      args.add('trailing: Text(${_stringLiteral(trailing)})');
    }
    // 只在禁用时写：`enabled: true` 是默认值，写出来只是噪声。
    if (_bool(enabled, 'enabled') == false) args.add('enabled: false');

    return 'ListTile(\n  ${args.join(',\n  ')},\n)';
  }

  @override
  String emitContainer(FideNode node, List<String> children) =>
      throw UnsupportedError('ntars.listtile 是叶子物料，不能作为容器生成。');
}

/// 数据表格：`DataTable(columns: [...], rows: [...])`。
///
/// 行内单元格用 `|` 分隔，格子数必须与表头列数相等；不相等直接抛错并指出
/// 第几行——错位的表格不会崩，只会静默显示错误的数字，比 build 失败更贵。
final class _DataTableEmitter implements FideEmitter {
  const _DataTableEmitter();

  @override
  String get widgetId => 'ntars.datatable';

  @override
  String emitLeaf(FideNode node, Map<String, FideResolvedValue> resolved) {
    final columns = _stringList(resolved['columns']?.effective, 'columns');
    if (columns.isEmpty) {
      throw ArgumentError.value(
        resolved['columns']?.effective,
        'columns',
        '节点 ${node.id} 的表格至少要有一列。',
      );
    }
    // 行缺省是合法状态（先放一张空表进去再填数据），只有列是必需的。
    final rowsRaw = resolved['rows']?.effective;
    final rows = rowsRaw == null ? const <String>[] : _stringList(rowsRaw, 'rows');
    final showHeader = _bool(resolved['showHeader']?.effective ?? true, 'showHeader');
    final spacing = _spaceOrNull(resolved['columnSpacing']?.effective);

    final columnLines = columns
        .map((column) => 'DataColumn(label: Text(${_stringLiteral(column)}))')
        .join(',\n');

    final rowLines = <String>[];
    for (var index = 0; index < rows.length; index++) {
      final cells = rows[index].split('|').map((cell) => cell.trim()).toList();
      if (cells.length != columns.length) {
        throw ArgumentError.value(
          rows[index],
          'rows',
          '节点 ${node.id} 的第 ${index + 1} 行有 ${cells.length} 个单元格，'
              '表头是 ${columns.length} 列。',
        );
      }
      final cellLines = cells
          .map((cell) => 'DataCell(Text(${_stringLiteral(cell)}))')
          .join(',\n');
      rowLines.add(
        'DataRow(\n'
        '  cells: [\n'
        '${_indent(cellLines, 4)},\n'
        '  ],\n'
        ')',
      );
    }

    final args = <String>[
      if (!showHeader) 'headingRowHeight: 0',
      if (spacing != null) 'columnSpacing: ${_numLiteral(spacing)}',
      'columns: [\n${_indent(columnLines, 2)},\n  ]',
      if (rowLines.isNotEmpty)
        'rows: [\n${_indent(rowLines.join(',\n'), 2)},\n  ]',
    ];
    return 'DataTable(\n  ${args.join(',\n  ')},\n)';
  }

  @override
  String emitContainer(FideNode node, List<String> children) =>
      throw UnsupportedError('ntars.datatable 是叶子物料，不能作为容器生成。');
}

/// 标签：`Chip(label:, avatar:, selected:, isEnabled:)`。
final class _ChipEmitter implements FideEmitter {
  const _ChipEmitter();

  @override
  String get widgetId => 'ntars.chip';

  @override
  String emitLeaf(FideNode node, Map<String, FideResolvedValue> resolved) {
    final label = _string(resolved['label']?.effective, 'label', node.id);
    final avatar = resolved['avatarIcon']?.effective;
    final selected = _bool(resolved['selected']?.effective ?? false, 'selected');
    final enabled = _bool(resolved['enabled']?.effective ?? true, 'enabled');

    final args = <String>[];
    if (avatar is String && avatar.isNotEmpty) {
      final icon = _enum(avatar, fideIconNames, 'avatarIcon');
      args.add('avatar: Icon(Icons.$icon, size: 16.0)');
    }
    args.add('label: Text(${_stringLiteral(label)})');
    if (selected) args.add('selected: true');
    if (!enabled) args.add('isEnabled: false');

    return 'Chip(\n  ${args.join(',\n  ')},\n)';
  }

  @override
  String emitContainer(FideNode node, List<String> children) =>
      throw UnsupportedError('ntars.chip 是叶子物料，不能作为容器生成。');
}

/// 输入框：`TextField(decoration:, obscureText:, maxLines:, enabled:)`。
///
/// 不生成 `controller` / `onChanged`：物料协议只表达值，不表达回调。
/// 输入的文字要在手写代码里读——这条边界写在 spec 注释里，不靠口头约定。
final class _TextFieldEmitter implements FideEmitter {
  const _TextFieldEmitter();

  @override
  String get widgetId => 'ntars.textfield';

  @override
  String emitLeaf(FideNode node, Map<String, FideResolvedValue> resolved) {
    final decoration = _inputDecoration(
      resolved['hint']?.effective,
      resolved['label']?.effective,
    );
    final obscure = _bool(resolved['obscure']?.effective ?? false, 'obscure');
    final maxLines = _int(resolved['maxLines']?.effective ?? 1, 'maxLines');
    final enabled = _bool(resolved['enabled']?.effective ?? true, 'enabled');

    return _argsWidget('TextField', <String>[
      if (decoration != null) _argLine('decoration', decoration, 2),
      if (obscure) 'obscureText: true',
      if (maxLines != 1) 'maxLines: $maxLines',
      if (!enabled) 'enabled: false',
    ]);
  }

  @override
  String emitContainer(FideNode node, List<String> children) =>
      throw UnsupportedError('ntars.textfield 是叶子物料，不能作为容器生成。');
}

/// 表单输入框：在 `TextField` 的基础上多一个静态 `initialValue`。
final class _TextFormFieldEmitter implements FideEmitter {
  const _TextFormFieldEmitter();

  @override
  String get widgetId => 'ntars.textformfield';

  @override
  String emitLeaf(FideNode node, Map<String, FideResolvedValue> resolved) {
    final decoration = _inputDecoration(
      resolved['hint']?.effective,
      resolved['label']?.effective,
    );
    final initial = resolved['initialValue']?.effective;
    final obscure = _bool(resolved['obscure']?.effective ?? false, 'obscure');
    final maxLines = _int(resolved['maxLines']?.effective ?? 1, 'maxLines');

    return _argsWidget('TextFormField', <String>[
      if (decoration != null) _argLine('decoration', decoration, 2),
      if (initial is String && initial.isNotEmpty)
        'initialValue: ${_stringLiteral(initial)}',
      if (obscure) 'obscureText: true',
      if (maxLines != 1) 'maxLines: $maxLines',
    ]);
  }

  @override
  String emitContainer(FideNode node, List<String> children) =>
      throw UnsupportedError('ntars.textformfield 是叶子物料，不能作为容器生成。');
}

/// 复选框：`Checkbox(value:, tristate:, onChanged:)`。
final class _CheckboxEmitter implements FideEmitter {
  const _CheckboxEmitter();

  @override
  String get widgetId => 'ntars.checkbox';

  @override
  String emitLeaf(FideNode node, Map<String, FideResolvedValue> resolved) {
    final value = _bool(resolved['value']?.effective ?? false, 'value');
    final tristate = _bool(resolved['tristate']?.effective ?? false, 'tristate');
    final enabled = _bool(resolved['enabled']?.effective ?? true, 'enabled');
    return 'Checkbox(\n'
        '  value: $value,\n'
        '${tristate ? '  tristate: true,\n' : ''}'
        '  onChanged: ${enabled ? '(value) {}' : 'null'},\n'
        ')';
  }

  @override
  String emitContainer(FideNode node, List<String> children) =>
      throw UnsupportedError('ntars.checkbox 是叶子物料，不能作为容器生成。');
}

/// 带文字的复选框：`CheckboxListTile(title:, subtitle:, value:, onChanged:)`。
final class _CheckboxListTileEmitter implements FideEmitter {
  const _CheckboxListTileEmitter();

  @override
  String get widgetId => 'ntars.checkboxlisttile';

  @override
  String emitLeaf(FideNode node, Map<String, FideResolvedValue> resolved) {
    final title = _string(resolved['title']?.effective, 'title', node.id);
    final subtitle = resolved['subtitle']?.effective;
    final value = _bool(resolved['value']?.effective ?? false, 'value');
    final enabled = _bool(resolved['enabled']?.effective ?? true, 'enabled');
    final subtitleLine = subtitle is String && subtitle.isNotEmpty
        ? '  subtitle: Text(${_stringLiteral(subtitle)}),\n'
        : '';
    return 'CheckboxListTile(\n'
        '  value: $value,\n'
        '  title: Text(${_stringLiteral(title)}),\n'
        '$subtitleLine'
        '  onChanged: ${enabled ? '(value) {}' : 'null'},\n'
        ')';
  }

  @override
  String emitContainer(FideNode node, List<String> children) =>
      throw UnsupportedError('ntars.checkboxlisttile 是叶子物料，不能作为容器生成。');
}

/// 单选项：`Radio<bool>(value:, groupValue:, onChanged:)`。
final class _RadioEmitter implements FideEmitter {
  const _RadioEmitter();

  @override
  String get widgetId => 'ntars.radio';

  @override
  String emitLeaf(FideNode node, Map<String, FideResolvedValue> resolved) {
    final value = _bool(resolved['value']?.effective ?? true, 'value');
    final groupValue = _bool(
      resolved['groupValue']?.effective ?? false,
      'groupValue',
    );
    final enabled = _bool(resolved['enabled']?.effective ?? true, 'enabled');
    return 'Radio<bool>(\n'
        '  value: $value,\n'
        '  groupValue: $groupValue,\n'
        '  onChanged: ${enabled ? '(value) {}' : 'null'},\n'
        ')';
  }

  @override
  String emitContainer(FideNode node, List<String> children) =>
      throw UnsupportedError('ntars.radio 是叶子物料，不能作为容器生成。');
}

/// 带文字的单选项：`RadioListTile<bool>(...)`。
final class _RadioListTileEmitter implements FideEmitter {
  const _RadioListTileEmitter();

  @override
  String get widgetId => 'ntars.radiolisttile';

  @override
  String emitLeaf(FideNode node, Map<String, FideResolvedValue> resolved) {
    final title = _string(resolved['title']?.effective, 'title', node.id);
    final subtitle = resolved['subtitle']?.effective;
    final value = _bool(resolved['value']?.effective ?? true, 'value');
    final groupValue = _bool(
      resolved['groupValue']?.effective ?? false,
      'groupValue',
    );
    final enabled = _bool(resolved['enabled']?.effective ?? true, 'enabled');
    final subtitleLine = subtitle is String && subtitle.isNotEmpty
        ? '  subtitle: Text(${_stringLiteral(subtitle)}),\n'
        : '';
    return 'RadioListTile<bool>(\n'
        '  value: $value,\n'
        '  groupValue: $groupValue,\n'
        '  title: Text(${_stringLiteral(title)}),\n'
        '$subtitleLine'
        '  onChanged: ${enabled ? '(value) {}' : 'null'},\n'
        ')';
  }

  @override
  String emitContainer(FideNode node, List<String> children) =>
      throw UnsupportedError('ntars.radiolisttile 是叶子物料，不能作为容器生成。');
}

/// 开关：`Switch(value:, onChanged:)`。
final class _SwitchEmitter implements FideEmitter {
  const _SwitchEmitter();

  @override
  String get widgetId => 'ntars.switch';

  @override
  String emitLeaf(FideNode node, Map<String, FideResolvedValue> resolved) {
    final value = _bool(resolved['value']?.effective ?? false, 'value');
    final enabled = _bool(resolved['enabled']?.effective ?? true, 'enabled');
    return 'Switch(\n'
        '  value: $value,\n'
        '  onChanged: ${enabled ? '(value) {}' : 'null'},\n'
        ')';
  }

  @override
  String emitContainer(FideNode node, List<String> children) =>
      throw UnsupportedError('ntars.switch 是叶子物料，不能作为容器生成。');
}

/// 带文字的开关：`SwitchListTile(title:, subtitle:, value:, onChanged:)`。
final class _SwitchListTileEmitter implements FideEmitter {
  const _SwitchListTileEmitter();

  @override
  String get widgetId => 'ntars.switchlisttile';

  @override
  String emitLeaf(FideNode node, Map<String, FideResolvedValue> resolved) {
    final title = _string(resolved['title']?.effective, 'title', node.id);
    final subtitle = resolved['subtitle']?.effective;
    final value = _bool(resolved['value']?.effective ?? false, 'value');
    final enabled = _bool(resolved['enabled']?.effective ?? true, 'enabled');
    final subtitleLine = subtitle is String && subtitle.isNotEmpty
        ? '  subtitle: Text(${_stringLiteral(subtitle)}),\n'
        : '';
    return 'SwitchListTile(\n'
        '  value: $value,\n'
        '  title: Text(${_stringLiteral(title)}),\n'
        '$subtitleLine'
        '  onChanged: ${enabled ? '(value) {}' : 'null'},\n'
        ')';
  }

  @override
  String emitContainer(FideNode node, List<String> children) =>
      throw UnsupportedError('ntars.switchlisttile 是叶子物料，不能作为容器生成。');
}

/// 滑块：`Slider(value:, label:, onChanged:)`。
///
/// `value` 越界直接抛：Flutter 对越界滑块是断言崩溃，生成阶段报错更有用。
final class _SliderEmitter implements FideEmitter {
  const _SliderEmitter();

  @override
  String get widgetId => 'ntars.slider';

  @override
  String emitLeaf(FideNode node, Map<String, FideResolvedValue> resolved) {
    final value = _double(resolved['value']?.effective ?? 0.5, 'value');
    if (value < 0 || value > 1) {
      throw ArgumentError.value(
        value,
        'value',
        '节点 ${node.id} 的滑块值必须在 0..1 之间。',
      );
    }
    final label = resolved['label']?.effective;
    return 'Slider(\n'
        '  value: ${_numLiteral(value)},\n'
        '${label is String && label.isNotEmpty ? '  label: ${_stringLiteral(label)},\n' : ''}'
        '  onChanged: ${_bool(resolved['enabled']?.effective ?? true, 'enabled') ? '(value) {}' : 'null'},\n'
        ')';
  }

  @override
  String emitContainer(FideNode node, List<String> children) =>
      throw UnsupportedError('ntars.slider 是叶子物料，不能作为容器生成。');
}

/// 下拉选择：`DropdownButton<String>(value:, items:, onChanged:)`。
final class _DropdownButtonEmitter implements FideEmitter {
  const _DropdownButtonEmitter();

  @override
  String get widgetId => 'ntars.dropdown_button';

  @override
  String emitLeaf(FideNode node, Map<String, FideResolvedValue> resolved) {
    final items = _itemsOf(node, resolved);
    final value = _selectedOf(node, resolved, items);
    final enabled = _bool(resolved['enabled']?.effective ?? true, 'enabled');

    return 'DropdownButton<String>(\n'
        '  value: $value,\n'
        '  items: [\n'
        '${_indent(_dropdownItems(items), 4)},\n'
        '  ],\n'
        '  onChanged: ${enabled ? '(value) {}' : 'null'},\n'
        ')';
  }

  @override
  String emitContainer(FideNode node, List<String> children) =>
      throw UnsupportedError('ntars.dropdown_button 是叶子物料，不能作为容器生成。');
}

/// 表单下拉：多一圈边框与浮动标签。
///
/// 用 `initialValue` 而不是 `value`：Flutter 3.29 起 `value` 被弃用，改名为
/// `initialValue`，两者语义相同。
final class _DropdownButtonFormFieldEmitter implements FideEmitter {
  const _DropdownButtonFormFieldEmitter();

  @override
  String get widgetId => 'ntars.dropdown_button_form_field';

  @override
  String emitLeaf(FideNode node, Map<String, FideResolvedValue> resolved) {
    final items = _itemsOf(node, resolved);
    final value = _selectedOf(node, resolved, items);
    final decoration = _inputDecoration(null, resolved['label']?.effective);

    return 'DropdownButtonFormField<String>(\n'
        '  initialValue: $value,\n'
        '${decoration == null ? '' : '  ${_argLine('decoration', decoration, 2)},\n'}'
        '  items: [\n'
        '${_indent(_dropdownItems(items), 4)},\n'
        '  ],\n'
        '  onChanged: (value) {},\n'
        ')';
  }

  @override
  String emitContainer(FideNode node, List<String> children) =>
      throw UnsupportedError('ntars.dropdown_button_form_field 是叶子物料，不能作为容器生成。');
}

/// Material 3 下拉菜单：`dropdownMenuEntries` + `onSelected`。
final class _DropdownMenuEmitter implements FideEmitter {
  const _DropdownMenuEmitter();

  @override
  String get widgetId => 'ntars.dropdown_menu';

  @override
  String emitLeaf(FideNode node, Map<String, FideResolvedValue> resolved) {
    final items = _itemsOf(node, resolved);
    final value = _selectedOf(node, resolved, items, allowEmpty: true);
    final width = _spaceOrNull(resolved['width']?.effective);

    final entries = items
        .map(
          (item) => 'DropdownMenuEntry<String>('
              'value: ${_stringLiteral(item)}, '
              'label: ${_stringLiteral(item)})',
        )
        .join(',\n');

    return 'DropdownMenu<String>(\n'
        '${value == 'null' ? '' : '  initialSelection: $value,\n'}'
        '${width == null ? '' : '  width: ${_numLiteral(width)},\n'}'
        '  dropdownMenuEntries: [\n'
        '${_indent(entries, 4)},\n'
        '  ],\n'
        '  onSelected: (value) {},\n'
        ')';
  }

  @override
  String emitContainer(FideNode node, List<String> children) =>
      throw UnsupportedError('ntars.dropdown_menu 是叶子物料，不能作为容器生成。');
}

/// 范围滑块：`RangeSlider(values: RangeValues(start, end), onChanged:)`。
final class _RangeSliderEmitter implements FideEmitter {
  const _RangeSliderEmitter();

  @override
  String get widgetId => 'ntars.range_slider';

  @override
  String emitLeaf(FideNode node, Map<String, FideResolvedValue> resolved) {
    final start = _double(resolved['start']?.effective ?? 0.2, 'start');
    final end = _double(resolved['end']?.effective ?? 0.8, 'end');
    if (start < 0 || end > 1 || start > end) {
      throw ArgumentError.value(
        '$start..$end',
        'start/end',
        '节点 ${node.id} 的范围必须是 0 ≤ start ≤ end ≤ 1。',
      );
    }
    final enabled = _bool(resolved['enabled']?.effective ?? true, 'enabled');
    return 'RangeSlider(\n'
        '  values: RangeValues(${_numLiteral(start)}, ${_numLiteral(end)}),\n'
        '  onChanged: ${enabled ? '(values) {}' : 'null'},\n'
        ')';
  }

  @override
  String emitContainer(FideNode node, List<String> children) =>
      throw UnsupportedError('ntars.range_slider 是叶子物料，不能作为容器生成。');
}

/// 搜索框：`SearchBar(hintText:, leading:, enabled:)`。
final class _SearchBarEmitter implements FideEmitter {
  const _SearchBarEmitter();

  @override
  String get widgetId => 'ntars.search_bar';

  @override
  String emitLeaf(FideNode node, Map<String, FideResolvedValue> resolved) {
    final hint = resolved['hint']?.effective;
    final leading = resolved['leadingIcon']?.effective;
    final enabled = _bool(resolved['enabled']?.effective ?? true, 'enabled');

    return 'SearchBar(\n'
        '${hint is String && hint.isNotEmpty ? '  hintText: ${_stringLiteral(hint)},\n' : ''}'
        '${leading is String && leading.isNotEmpty ? '  leading: Icon(Icons.${_enum(leading, fideIconNames, 'leadingIcon')}),\n' : ''}'
        '${enabled ? '' : '  enabled: false,\n'}'
        ')';
  }

  @override
  String emitContainer(FideNode node, List<String> children) =>
      throw UnsupportedError('ntars.search_bar 是叶子物料，不能作为容器生成。');
}

/// 自动补全：生成一个真实的静态 `optionsBuilder` 闭包。
///
/// 手册 §6.11.1 代价 2 允许「固定返回空列表 + 注释」的降级，这里做得更进一步：
/// 候选来自 `options`，按输入做大小写无关的包含过滤。空候选时仍退回
/// `const <String>[]`，并在产物里留一行注释说明候选来源要自己补。
final class _AutocompleteEmitter implements FideEmitter {
  const _AutocompleteEmitter();

  @override
  String get widgetId => 'ntars.autocomplete';

  @override
  String emitLeaf(FideNode node, Map<String, FideResolvedValue> resolved) {
    final hint = resolved['hint']?.effective;
    final raw = resolved['options']?.effective;
    final options = raw == null ? const <String>[] : _stringList(raw, 'options');

    final builder = options.isEmpty
        ? 'optionsBuilder: (textEditingValue) => const <String>[],'
        : 'optionsBuilder: (textEditingValue) {\n'
              '  final query = textEditingValue.text.trim().toLowerCase();\n'
              '  if (query.isEmpty) return const <String>[];\n'
              '  return ${fideStringListLiteral(options)}.where(\n'
              '    (option) => option.toLowerCase().contains(query),\n'
              '  );\n'
              '},';

    return 'Autocomplete<String>(\n'
        '  ${_indent(builder, 2)},\n'
        '  fieldViewBuilder: '
        '(context, textController, focusNode, onFieldSubmitted) => TextField(\n'
        '    controller: textController,\n'
        '    focusNode: focusNode,\n'
        '    decoration: const InputDecoration('
        '${hint is String && hint.isNotEmpty ? "hintText: ${_stringLiteral(hint)}" : ''}),\n'
        '  ),\n'
        ')';
  }

  @override
  String emitContainer(FideNode node, List<String> children) =>
      throw UnsupportedError('ntars.autocomplete 是叶子物料，不能作为容器生成。');
}

/// 警告对话框的静态形态。
final class _AlertDialogEmitter implements FideEmitter {
  const _AlertDialogEmitter();

  @override
  String get widgetId => 'ntars.alert_dialog';

  @override
  String emitLeaf(FideNode node, Map<String, FideResolvedValue> resolved) {
    final title = _string(resolved['title']?.effective, 'title', node.id);
    final content = resolved['content']?.effective;
    final confirm = resolved['confirmLabel']?.effective;
    final label = confirm is String && confirm.isNotEmpty ? confirm : '确定';

    return 'AlertDialog(\n'
        '  title: Text(${_stringLiteral(title)}),\n'
        '${content is String && content.isNotEmpty ? '  content: Text(${_stringLiteral(content)}),\n' : ''}'
        '  actions: [\n'
        '    TextButton(\n'
        '      onPressed: () {},\n'
        '      child: Text(${_stringLiteral(label)}),\n'
        '    ),\n'
        '  ],\n'
        ')';
  }

  @override
  String emitContainer(FideNode node, List<String> children) =>
      throw UnsupportedError('ntars.alert_dialog 是叶子物料，不能作为容器生成。');
}

/// 简单选项对话框：每个选项一个 `SimpleDialogOption`。
final class _SimpleDialogEmitter implements FideEmitter {
  const _SimpleDialogEmitter();

  @override
  String get widgetId => 'ntars.simple_dialog';

  @override
  String emitLeaf(FideNode node, Map<String, FideResolvedValue> resolved) {
    final options = _stringList(resolved['options']?.effective, 'options');
    if (options.isEmpty) {
      throw ArgumentError.value(
        resolved['options']?.effective,
        'options',
        '节点 ${node.id} 的简单对话框至少要有一个选项。',
      );
    }
    final title = resolved['title']?.effective;
    final lines = options
        .map(
          (option) => 'SimpleDialogOption(\n'
              '  onPressed: () {},\n'
              '  child: Text(${_stringLiteral(option)}),\n'
              ')',
        )
        .join(',\n');

    return 'SimpleDialog(\n'
        '${title is String && title.isNotEmpty ? '  title: Text(${_stringLiteral(title)}),\n' : ''}'
        '  children: [\n'
        '${_indent(lines, 4)},\n'
        '  ],\n'
        ')';
  }

  @override
  String emitContainer(FideNode node, List<String> children) =>
      throw UnsupportedError('ntars.simple_dialog 是叶子物料，不能作为容器生成。');
}

/// 通用对话框：一块带内边距的内容区。
final class _DialogEmitter implements FideEmitter {
  const _DialogEmitter();

  @override
  String get widgetId => 'ntars.dialog';

  @override
  String emitLeaf(FideNode node, Map<String, FideResolvedValue> resolved) {
    final content = _string(resolved['content']?.effective, 'content', node.id);
    final padding = _spaceOrNull(resolved['padding']?.effective) ?? FideSpaceRaw.x4;

    return 'Dialog(\n'
        '  child: Padding(\n'
        '    padding: const EdgeInsets.all(${_numLiteral(padding)}),\n'
        '    child: Text(${_stringLiteral(content)}),\n'
        '  ),\n'
        ')';
  }

  @override
  String emitContainer(FideNode node, List<String> children) =>
      throw UnsupportedError('ntars.dialog 是叶子物料，不能作为容器生成。');
}

/// 底部面板：静态可构造（`onClosing` 必填，`animationController` 可空）。
final class _BottomSheetEmitter implements FideEmitter {
  const _BottomSheetEmitter();

  @override
  String get widgetId => 'ntars.bottom_sheet';

  @override
  String emitLeaf(FideNode node, Map<String, FideResolvedValue> resolved) =>
      throw UnsupportedError('ntars.bottom_sheet 是容器物料，不能作为叶子生成。');

  @override
  String emitContainer(FideNode node, List<String> children) {
    final padding = _spaceOrNull(node.props['padding']) ?? FideSpaceRaw.x4;
    final body = _singleChild(children);
    return 'BottomSheet(\n'
        '  onClosing: () {},\n'
        '  builder: (context) => Padding(\n'
        '    padding: const EdgeInsets.all(${_numLiteral(padding)}),\n'
        '    ${_childLine(body, 4)},\n'
        '  ),\n'
        ')';
  }
}

/// 提示条：`SnackBar(content:, action:)`。
final class _SnackBarEmitter implements FideEmitter {
  const _SnackBarEmitter();

  @override
  String get widgetId => 'ntars.snackbar';

  @override
  String emitLeaf(FideNode node, Map<String, FideResolvedValue> resolved) {
    final message = _string(resolved['message']?.effective, 'message', node.id);
    final action = resolved['actionLabel']?.effective;

    return 'SnackBar(\n'
        '  content: Text(${_stringLiteral(message)}),\n'
        '${action is String && action.isNotEmpty ? '  action: SnackBarAction(\n'
                '    label: ${_stringLiteral(action)},\n'
                '    onPressed: () {},\n'
                '  ),\n' : ''}'
        ')';
  }

  @override
  String emitContainer(FideNode node, List<String> children) =>
      throw UnsupportedError('ntars.snackbar 是叶子物料，不能作为容器生成。');
}

/// 气泡提示：`Tooltip(message:, placement:, child:)`。
final class _TooltipEmitter implements FideEmitter {
  const _TooltipEmitter();

  @override
  String get widgetId => 'ntars.tooltip';

  @override
  String emitLeaf(FideNode node, Map<String, FideResolvedValue> resolved) =>
      throw UnsupportedError('ntars.tooltip 是容器物料，不能作为叶子生成。');

  @override
  String emitContainer(FideNode node, List<String> children) {
    final message = _string(node.props['message'], 'message', node.id);
    final placement = _enum(
      node.props['placement'] ?? 'top',
      ['top', 'bottom', 'left', 'right'],
      'placement',
    );
    return 'Tooltip(\n'
        '  message: ${_stringLiteral(message)},\n'
        '  placement: TooltipPlacement.$placement,\n'
        '  ${_childLine(_singleChild(children), 2)},\n'
        ')';
  }
}

/// 顶栏：`AppBar(title:, leading:)`。
final class _AppBarEmitter implements FideEmitter {
  const _AppBarEmitter();

  @override
  String get widgetId => 'ntars.app_bar';

  @override
  String emitLeaf(FideNode node, Map<String, FideResolvedValue> resolved) {
    final title = _string(resolved['title']?.effective, 'title', node.id);
    final showBack = _bool(resolved['showBack']?.effective ?? true, 'showBack');
    return 'AppBar(\n'
        '  title: Text(${_stringLiteral(title)}),\n'
        '${showBack ? '  leading: IconButton(\n'
                '    onPressed: () {},\n'
                '    icon: Icon(Icons.arrow_back),\n'
                '  ),\n' : ''}'
        ')';
  }

  @override
  String emitContainer(FideNode node, List<String> children) =>
      throw UnsupportedError('ntars.app_bar 是叶子物料，不能作为容器生成。');
}

/// 底部导航：`NavigationBar(destinations:, selectedIndex:)`。
final class _NavigationBarEmitter implements FideEmitter {
  const _NavigationBarEmitter();

  @override
  String get widgetId => 'ntars.navigation_bar';

  @override
  String emitLeaf(FideNode node, Map<String, FideResolvedValue> resolved) {
    final items = _itemsOf(node, resolved);
    final index = _indexOf(node, resolved, items, 'selectedIndex');
    final icon = _enum(
      resolved['icon']?.effective ?? 'home',
      fideIconNames,
      'icon',
    );

    final lines = items
        .map(
          (item) => 'NavigationDestination('
              'icon: Icon(Icons.$icon), '
              'label: ${_stringLiteral(item)})',
        )
        .join(',\n');

    return 'NavigationBar(\n'
        '  selectedIndex: $index,\n'
        '  destinations: [\n'
        '${_indent(lines, 4)},\n'
        '  ],\n'
        '  onDestinationSelected: (index) {},\n'
        ')';
  }

  @override
  String emitContainer(FideNode node, List<String> children) =>
      throw UnsupportedError('ntars.navigation_bar 是叶子物料，不能作为容器生成。');
}

/// 侧边导航：`NavigationRail(destinations:, selectedIndex:)`。
final class _NavigationRailEmitter implements FideEmitter {
  const _NavigationRailEmitter();

  @override
  String get widgetId => 'ntars.navigation_rail';

  @override
  String emitLeaf(FideNode node, Map<String, FideResolvedValue> resolved) {
    final items = _itemsOf(node, resolved);
    final index = _indexOf(node, resolved, items, 'selectedIndex');
    final lines = items
        .map(
          (item) => 'NavigationRailDestination('
              'icon: Icon(Icons.circle), '
              'label: Text(${_stringLiteral(item)}))',
        )
        .join(',\n');

    return 'NavigationRail(\n'
        '  selectedIndex: $index,\n'
        '  destinations: [\n'
        '${_indent(lines, 4)},\n'
        '  ],\n'
        '  onDestinationSelected: (index) {},\n'
        ')';
  }

  @override
  String emitContainer(FideNode node, List<String> children) =>
      throw UnsupportedError('ntars.navigation_rail 是叶子物料，不能作为容器生成。');
}

/// 抽屉导航：children 只能是 `NavigationDrawerDestination` 或 `Divider`。
final class _NavigationDrawerEmitter implements FideEmitter {
  const _NavigationDrawerEmitter();

  @override
  String get widgetId => 'ntars.navigation_drawer';

  @override
  String emitLeaf(FideNode node, Map<String, FideResolvedValue> resolved) {
    final items = _itemsOf(node, resolved);
    final index = _indexOf(node, resolved, items, 'selectedIndex');
    final lines = items
        .map(
          (item) => 'NavigationDrawerDestination('
              'icon: Icon(Icons.circle), '
              'label: Text(${_stringLiteral(item)}))',
        )
        .join(',\n');

    return 'NavigationDrawer(\n'
        '  selectedIndex: $index,\n'
        '  children: [\n'
        '${_indent(lines, 4)},\n'
        '  ],\n'
        '  onDestinationSelected: (index) {},\n'
        ')';
  }

  @override
  String emitContainer(FideNode node, List<String> children) =>
      throw UnsupportedError('ntars.navigation_drawer 是叶子物料，不能作为容器生成。');
}

/// 标签栏：`TabBar(tabs: [...])`，需要外层 `DefaultTabController`。
final class _TabBarEmitter implements FideEmitter {
  const _TabBarEmitter();

  @override
  String get widgetId => 'ntars.tab_bar';

  @override
  String emitLeaf(FideNode node, Map<String, FideResolvedValue> resolved) {
    final items = _itemsOf(node, resolved);
    final lines = items
        .map((item) => 'Tab(text: ${_stringLiteral(item)})')
        .join(',\n');
    return 'TabBar(\n'
        '  tabs: [\n'
        '${_indent(lines, 4)},\n'
        '  ],\n'
        ')';
  }

  @override
  String emitContainer(FideNode node, List<String> children) =>
      throw UnsupportedError('ntars.tab_bar 是叶子物料，不能作为容器生成。');
}

/// 标签内容区：`TabBarView(children: [...])`。
final class _TabBarViewEmitter implements FideEmitter {
  const _TabBarViewEmitter();

  @override
  String get widgetId => 'ntars.tab_bar_view';

  @override
  String emitLeaf(FideNode node, Map<String, FideResolvedValue> resolved) =>
      throw UnsupportedError('ntars.tab_bar_view 是容器物料，不能作为叶子生成。');

  @override
  String emitContainer(FideNode node, List<String> children) {
    // 空 children 的 TabBarView 会在运行时崩（它要一页至少一个子节点）。
    final body = children.isEmpty ? 'const SizedBox.shrink()' : children.join(',\n');
    return 'TabBarView(\n'
        '  children: [\n'
        '${_indent(body, 4)},\n'
        '  ],\n'
        ')';
  }
}

/// 底栏：`BottomAppBar(child:)`。
final class _BottomAppBarEmitter implements FideEmitter {
  const _BottomAppBarEmitter();

  @override
  String get widgetId => 'ntars.bottom_app_bar';

  @override
  String emitLeaf(FideNode node, Map<String, FideResolvedValue> resolved) =>
      throw UnsupportedError('ntars.bottom_app_bar 是容器物料，不能作为叶子生成。');

  @override
  String emitContainer(FideNode node, List<String> children) {
    final padding = _spaceOrNull(node.props['padding']);
    return 'BottomAppBar(\n'
        '${padding == null ? '' : '  padding: EdgeInsets.all(${_numLiteral(padding)}),\n'}'
        '  ${_childLine(_singleChild(children), 2)},\n'
        ')';
  }
}

/// 步骤条：`Stepper(steps:, currentStep:)`。
final class _StepperEmitter implements FideEmitter {
  const _StepperEmitter();

  @override
  String get widgetId => 'ntars.stepper';

  @override
  String emitLeaf(FideNode node, Map<String, FideResolvedValue> resolved) {
    final steps = _stringList(resolved['steps']?.effective, 'steps');
    if (steps.isEmpty) {
      throw ArgumentError.value(
        resolved['steps']?.effective,
        'steps',
        '节点 ${node.id} 的步骤条至少要有一个步骤。',
      );
    }
    final current = _indexOf(node, resolved, steps, 'currentStep');
    final lines = steps
        .map(
          (step) => 'Step('
              'title: Text(${_stringLiteral(step)}), '
              'content: const SizedBox.shrink())',
        )
        .join(',\n');

    return 'Stepper(\n'
        '  currentStep: $current,\n'
        '  steps: [\n'
        '${_indent(lines, 4)},\n'
        '  ],\n'
        ')';
  }

  @override
  String emitContainer(FideNode node, List<String> children) =>
      throw UnsupportedError('ntars.stepper 是叶子物料，不能作为容器生成。');
}

/// 环形进度：不确定态不写 `value`。
final class _CircularProgressIndicatorEmitter implements FideEmitter {
  const _CircularProgressIndicatorEmitter();

  @override
  String get widgetId => 'ntars.circular_progress_indicator';

  @override
  String emitLeaf(FideNode node, Map<String, FideResolvedValue> resolved) {
    final indeterminate = _bool(
      resolved['indeterminate']?.effective ?? true,
      'indeterminate',
    );
    final value = _double(resolved['value']?.effective ?? 0.5, 'value');
    final stroke = _double(resolved['strokeWidth']?.effective ?? 4, 'strokeWidth');
    return 'CircularProgressIndicator(\n'
        '${indeterminate ? '' : '  value: ${_numLiteral(value)},\n'}'
        '  strokeWidth: ${_numLiteral(stroke)},\n'
        ')';
  }

  @override
  String emitContainer(FideNode node, List<String> children) =>
      throw UnsupportedError('ntars.circular_progress_indicator 是叶子物料，不能作为容器生成。');
}

/// 条形进度：不确定态不写 `value`。
final class _LinearProgressIndicatorEmitter implements FideEmitter {
  const _LinearProgressIndicatorEmitter();

  @override
  String get widgetId => 'ntars.linear_progress_indicator';

  @override
  String emitLeaf(FideNode node, Map<String, FideResolvedValue> resolved) {
    final indeterminate = _bool(
      resolved['indeterminate']?.effective ?? true,
      'indeterminate',
    );
    final value = _double(resolved['value']?.effective ?? 0.5, 'value');
    final minHeight = _double(resolved['minHeight']?.effective ?? 4, 'minHeight');
    return 'LinearProgressIndicator(\n'
        '${indeterminate ? '' : '  value: ${_numLiteral(value)},\n'}'
        '  minHeight: ${_numLiteral(minHeight)},\n'
        ')';
  }

  @override
  String emitContainer(FideNode node, List<String> children) =>
      throw UnsupportedError('ntars.linear_progress_indicator 是叶子物料，不能作为容器生成。');
}

/// 角标：文字优先，其次数字，都没有就是纯装饰。
final class _BadgeEmitter implements FideEmitter {
  const _BadgeEmitter();

  @override
  String get widgetId => 'ntars.badge';

  @override
  String emitLeaf(FideNode node, Map<String, FideResolvedValue> resolved) =>
      throw UnsupportedError('ntars.badge 是容器物料，不能作为叶子生成。');

  @override
  String emitContainer(FideNode node, List<String> children) {
    final label = resolved_label(node);
    final count = _int(node.props['count'] ?? 0, 'count');
    final child = _childLine(_singleChild(children), 2);

    if (label != null) {
      return 'Badge(\n'
          '  label: Text(${_stringLiteral(label)}),\n'
          '  $child,\n'
          ')';
    }
    if (count > 0) {
      return 'Badge.count(\n'
          '  count: $count,\n'
          '  $child,\n'
          ')';
    }
    return 'Badge(\n  $child,\n)';
  }
}

/// 横幅：`MaterialBanner(content:, actions:)`。
final class _BannerEmitter implements FideEmitter {
  const _BannerEmitter();

  @override
  String get widgetId => 'ntars.banner';

  @override
  String emitLeaf(FideNode node, Map<String, FideResolvedValue> resolved) {
    final message = _string(resolved['message']?.effective, 'message', node.id);
    final action = resolved['actionLabel']?.effective;
    final label = action is String && action.isNotEmpty ? action : '知道了';
    return 'MaterialBanner(\n'
        '  content: Text(${_stringLiteral(message)}),\n'
        '  actions: [\n'
        '    TextButton(\n'
        '      onPressed: () {},\n'
        '      child: Text(${_stringLiteral(label)}),\n'
        '    ),\n'
        '  ],\n'
        ')';
  }

  @override
  String emitContainer(FideNode node, List<String> children) =>
      throw UnsupportedError('ntars.banner 是叶子物料，不能作为容器生成。');
}

/// 占位块：`Placeholder(fallbackWidth:, fallbackHeight:)`。
final class _PlaceholderEmitter implements FideEmitter {
  const _PlaceholderEmitter();

  @override
  String get widgetId => 'ntars.placeholder';

  @override
  String emitLeaf(FideNode node, Map<String, FideResolvedValue> resolved) {
    final width = _spaceOrNull(resolved['width']?.effective);
    final height = _spaceOrNull(resolved['height']?.effective);
    return 'Placeholder(\n'
        '${width == null ? '' : '  fallbackWidth: ${_numLiteral(width)},\n'}'
        '${height == null ? '' : '  fallbackHeight: ${_numLiteral(height)},\n'}'
        ')';
  }

  @override
  String emitContainer(FideNode node, List<String> children) =>
      throw UnsupportedError('ntars.placeholder 是叶子物料，不能作为容器生成。');
}

/// 下拉刷新：`RefreshIndicator(onRefresh:, child:)`。
final class _RefreshIndicatorEmitter implements FideEmitter {
  const _RefreshIndicatorEmitter();

  @override
  String get widgetId => 'ntars.refresh_indicator';

  @override
  String emitLeaf(FideNode node, Map<String, FideResolvedValue> resolved) =>
      throw UnsupportedError('ntars.refresh_indicator 是容器物料，不能作为叶子生成。');

  @override
  String emitContainer(FideNode node, List<String> children) =>
      'RefreshIndicator(\n'
      '  onRefresh: () async {},\n'
      '  ${_childLine(_singleChild(children), 2)},\n'
      ')';
}

/// 只有一个子节点的容器：0 个给占位，1 个直接用，多个包一层纵向 Flex。
///
/// 抽出来是因为 center / padding / align 三处规则完全相同；复制三份时
/// 只要有一处忘记处理「0 个」，产物里就会出现 `child: ,` 这种编不过的行。
String _singleChild(List<String> children) {
  if (children.isEmpty) return 'const SizedBox.shrink()';
  if (children.length == 1) return children.single;
  return 'Flex(\n'
      '  direction: Axis.vertical,\n'
      '  mainAxisSize: MainAxisSize.min,\n'
      '  children: [\n'
      '${children.map((e) => _indent(e, 4)).join(',\n')}\n'
      '  ],\n'
      ')';
}

/// 取一个字号令牌的值；不是已注册的 fontSize 令牌时返回 `null`。
///
/// 与 [_fontSize] 的差别：可选属性缺省是合法状态，不该抛。图标尺寸、
/// 强调字号都属于「给就用、不给就继承」。
double? _fontSizeOrNull(Object? style) {
  if (style is! String) return null;
  final token = FideTokens.all[style];
  if (token != null &&
      token.kind == FideTokenKind.fontSize &&
      token.value is double) {
    return token.value as double;
  }
  return null;
}

/// `TextStyle(...)` 块，字重走 `fontVariations` 的可变字重轴。
///
/// 抽出来给 `Text` 与 `RichText` 共用：两处各写一份，改行高或字重轴时
/// 必然只改一处，产物里就出现两种 TextStyle 写法。
String _textStyle(double fontSize, double weight) => 'TextStyle(\n'
    '  fontSize: ${_numLiteral(fontSize)},\n'
    "  fontVariations: [FontVariation('wght', ${_numLiteral(weight)})],\n"
    ')';

/// 取一个字符串列表；不是列表时抛，元素不是字符串时也抛。
///
/// 不静默过滤非法元素：`['a', 3]` 变成 `['a']` 会让用户以为第三个值没生效，
/// 而真正的原因在类型上。
List<String> _stringList(Object? value, String key) {
  if (value is List) {
    final result = <String>[];
    for (final item in value) {
      if (item is! String) {
        throw ArgumentError.value(value, key, '$key 的元素必须是字符串。');
      }
      result.add(item);
    }
    return result;
  }
  throw ArgumentError.value(value, key, '$key 必须是字符串列表。');
}

/// 取一个间距令牌的值；不是已注册的 space 令牌时返回 `null`。
///
/// 返回 `null` 而不是抛异常：宽高都是可选属性，缺省是合法状态。
double? _spaceOrNull(Object? raw) {
  if (raw is! String) return null;
  final token = FideTokens.all[raw];
  if (token != null && token.kind == FideTokenKind.space && token.value is double) {
    return token.value as double;
  }
  return null;
}

double _double(Object? value, String key) {
  if (value is num) return value.toDouble();
  throw ArgumentError.value(value, key, '$key 必须是数字。');
}

/// 字符串列表字面量：`['a', 'b']`。
///
/// 空列表写 `const <String>[]` 而不是 `[]`：`[]` 在 `const` 树里会被推断成
/// `List<dynamic>`，赋给 `List<String>` 参数就编不过。显式类型参数把这一步
/// 交给生成器，而不是留给 Dart 的推断。
///
/// 公开而不是私有：第三方物料也可能有 list 属性，重写一份必然在转义上跑偏
/// （单引号、反斜杠、换行三种情况，第一版总会漏一个）。
String fideStringListLiteral(List<String> values) => values.isEmpty
    ? 'const <String>[]'
    : '[${values.map(_stringLiteral).join(', ')}]';

String _numLiteral(num value) => value is double
    ? (value == value.truncateToDouble()
        ? value.toStringAsFixed(1)
        : value.toString())
    : value.toString();

/// 把多行值拼成 `name: …`：首行紧跟冒号，后续行才加缩进。
///
/// 不能直接用 [_indent]：它会给首行也补空格，产物里就出现
/// `child:   const Center()` 这种三个空格的行，dart format 之后又会变，
/// 于是「生成结果」和「格式化结果」永远对不上。
String _argLine(String name, String inner, int spaces) {
  final pad = ' ' * spaces;
  return '$name: ${inner.split('\n').join('\n$pad')}';
}

String _childLine(String inner, int spaces) => _argLine('child', inner, spaces);

String _indent(String text, int spaces) {
  final pad = ' ' * spaces;
  return text.split('\n').map((line) => '$pad$line').join('\n');
}
