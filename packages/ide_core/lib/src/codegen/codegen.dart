/// 代码生成：`intent + delta → Dart 源码片段`（方案 §5.3、§7.5）。
///
/// 本层**只产出字符串，不碰文件系统**。写盘是 `ast_writer` 的事。
/// 这条界让 codegen 可以纯函数式测试：给定同一输入，逐字节比对输出。
/// 方案 §15 的三条验收标准里「同一输入两次生成结果一致」就靠这个边界成立。
///
/// 生成期 AI 的唯一介入点也在这里（方案 §7.5）：模型输出的是「某个 section 的
/// 实现片段」，本层负责把它接进产物，并交给校验器与 golden test。运行时零 AI。
library;

import 'package:fide_design/fide_design.dart';

import '../project_model/delta.dart';
import '../project_model/intent.dart';
import '../project_model/node.dart';

/// 一个待写回的产物。
///
/// 刻意不含文件名：文件名由 `ast_writer` 按节点 id 推导。codegen 不知道
/// 代码放在哪个文件里，也就不会在重构目录结构时跟着改一遍。
final class FideGeneratedFragment {
  const FideGeneratedFragment({
    required this.nodeId,
    required this.source,
    required this.semanticsIdentifier,
  });

  /// 对应的意图节点。
  final String nodeId;

  /// Dart 源码片段。**不含 import，不含文件头**——它只是表达式级片段，
  /// 由 ast_writer 插进已有的 widget 树。
  final String source;

  /// 写进 `Semantics(identifier:)` 的值，等于 [nodeId]。
  ///
  /// 双锚点的另一半（方案 §5.2）：`creationLocation` 精确但 release 不保留，
  /// 这个字符串跨版本稳定，是写回时找目标的依据。
  final String semanticsIdentifier;
}

/// 合成结果：一个属性最终取什么值，以及它来自 base 还是 delta。
///
/// 冲突仲裁面板（方案 §8.2）需要同时展示 base 与 delta，所以这里不只给
/// 最终值，还给出两侧来源——「不许让用户盲选」的前提是两边的值都在手上。
final class FideResolvedValue {
  const FideResolvedValue({
    required this.nodeId,
    required this.breakpoint,
    required this.path,
    required this.base,
    required this.delta,
    required this.effective,
  });

  /// 被合成的节点 id。
  ///
  /// 冲突仲裁与覆盖回收都要按「节点 + 档位 + 路径」精确定位：只拿路径去反查
  /// delta 会在两个节点同名属性上删错东西，而 `path` 本身不含节点信息。
  final String nodeId;

  /// 断点档位名。
  ///
  /// 曾经缺这个字段（手册 §6.8 记为 M1 欠账）：`discardMine` 只能按
  /// 「路径 + 值」反查，等于把 compact 的覆盖连同 expanded 的一起删。
  final String breakpoint;

  /// 属性路径，如 `props.style.fontSize`。
  final String path;

  /// 生成基线算出来的值。
  final Object? base;

  /// 覆盖层给的微调值，没有覆盖时为 `null`。
  final Object? delta;

  /// 实际生效的值。
  final Object? effective;

  /// 是否存在冲突：base 与 delta 都非空且不相等。
  ///
  /// 这个判定是「同步率」与「冲突数」共同的来源，只在这里算一次。
  bool get hasConflict => delta != null && base != null && base != delta;

  /// 值的来源。
  ///
  /// 三态由数据本身判定，不另存标志位： `base == null && delta != null`
  /// 只可能来自「覆盖层指向的位置在基线里已经不存在」——那正是 orphan。
  FideValueOrigin get origin {
    if (delta == null) return FideValueOrigin.auto;
    if (base == null) return FideValueOrigin.orphan;
    return FideValueOrigin.patch;
  }

  /// 是否是无主覆盖（基线已不存在，只剩 delta 残留）。
  bool get isOrphan => origin == FideValueOrigin.orphan;
}

/// 三个状态（方案 §9 第 3 条）。
///
/// 大多数工具做「同步 / 独立」二态，实际需要的是三态——第三种 `orphan`
/// 指的是源码被手改到已无对应覆盖、也无对应基线的状态，它必须能被看见，
/// 否则会变成永久的技术债。
enum FideValueOrigin {
  /// 完全由生成器决定。
  auto,

  /// 被覆盖层微调过。
  patch,

  /// 既无基线也无覆盖，只在源码里存在。
  orphan,
}

/// 生成器。按物料 id 分派到具体的 emitter。
final class FideCodegen {
  const FideCodegen({required this.emitters});

  /// 物料 id → 片段生成器。第三方物料只要注册到这里就能被生成，
  /// 不需要改内核——这是物料协议存在的意义（方案 §8.1）。
  final Map<String, FideEmitter> emitters;

  /// 生成一页的全部片段。
  ///
  /// 步骤（方案 §5.3 的合成公式）：
  /// 1. 按断点档位切分，逐档生成基线；
  /// 2. 用 delta 覆盖基线中被命中的属性；
  /// 3. 产出「每断点一份」的片段列表。
  List<FideGeneratedFragment> generate(FideIntent intent, FideDelta delta) {
    if (intent.page.id != delta.page) {
      throw ArgumentError.value(
        delta.page,
        'delta.page',
        '覆盖层属于页面 ${delta.page}，不能生成页面 ${intent.page.id}。',
      );
    }

    final out = <FideGeneratedFragment>[];
    for (final breakpoint in FideBreakpoints.all) {
      final sectionExpressions = <String>[
        for (final section in intent.page.sections)
          _layoutBuilder(
            _emitNode(node: section, breakpoint: breakpoint.id, delta: delta),
          ),
      ];

      final body = sectionExpressions.isEmpty
          ? 'const SizedBox.shrink()'
          : 'Column(\n'
              '  crossAxisAlignment: CrossAxisAlignment.stretch,\n'
              '  children: [\n'
              '${sectionExpressions.map((e) => _indent(e, 4)).join(',\n')}\n'
              '  ],\n'
              ')';

      out.add(
        FideGeneratedFragment(
          nodeId: '${intent.page.id}/${breakpoint.id}',
          source: body,
          semanticsIdentifier: '${intent.page.id}/${breakpoint.id}',
        ),
      );
    }
    return out;
  }

  String _emitNode({
    required FideNode node,
    required String breakpoint,
    required FideDelta delta,
  }) {
    final effective = _applyDelta(node, breakpoint, delta);
    final widget = effective.isLeaf
        ? _emitLeaf(effective, breakpoint, delta)
        : _emitContainer(effective, breakpoint, delta);

    return 'Semantics(\n'
        "  identifier: '${_escapeDartString(node.id)}',\n"
        '  child: ${_indentAfterFirst(widget, 2)},\n'
        ')';
  }

  FideNode _applyDelta(FideNode node, String breakpoint, FideDelta delta) {
    final nextProps = Map<String, Object?>.of(node.props);
    var nextLayout = node.layout;

    for (final path in delta.pathsOf(node.id, breakpoint)) {
      final value = delta.pick(node.id, breakpoint, path)!.value;
      if (path.startsWith('props.')) {
        final name = path.substring('props.'.length);
        if (name.isEmpty || name.contains('.')) {
          throw ArgumentError.value(path, 'delta.path', '不支持的属性路径。');
        }
        nextProps[name] = value;
        continue;
      }

      if (path.startsWith('layout.')) {
        if (!node.isContainer || nextLayout == null) {
          throw ArgumentError.value(
            path,
            'delta.path',
            '叶子节点 ${node.id} 不能覆盖 layout 属性。',
          );
        }
        final field = path.substring('layout.'.length);
        nextLayout = switch (field) {
          'dir' => FideLayout(
            dir: _parseLayoutDir(value, node.id),
            gap: nextLayout.gap,
            span: nextLayout.span,
          ),
          'gap' => FideLayout(
            dir: nextLayout.dir,
            gap: _number(value, node.id, path),
            span: nextLayout.span,
          ),
          _ => throw ArgumentError.value(
            path,
            'delta.path',
            '不支持的 layout 字段。',
          ),
        };
        continue;
      }

      throw ArgumentError.value(path, 'delta.path', '不支持的覆盖路径。');
    }

    return node.withProps(nextProps).withLayout(nextLayout);
  }

  String _emitLeaf(FideNode node, String breakpoint, FideDelta delta) {
    final widgetId = node.widget;
    if (widgetId == null) {
      throw ArgumentError.value(node.id, 'node.widget', '叶子缺少物料 id。');
    }
    final emitter = emitters[widgetId];
    if (emitter == null) {
      throw ArgumentError.value(
        widgetId,
        'node.widget',
        '没有注册对应的 emitter。',
      );
    }

    final resolved = <String, FideResolvedValue>{};
    for (final entry in node.props.entries) {
      resolved[entry.key] = FideCodegen.resolve(
        nodeId: node.id,
        breakpoint: breakpoint,
        path: 'props.${entry.key}',
        base: entry.value,
        delta: delta,
      );
    }
    return emitter.emitLeaf(node, resolved);
  }

  String _emitContainer(FideNode node, String breakpoint, FideDelta delta) {
    final layout = node.layout;
    if (layout == null) {
      throw ArgumentError.value(node.id, 'node.layout', '容器缺少 layout。');
    }

    final children = <String>[
      for (final child in node.children)
        _emitNode(node: child, breakpoint: breakpoint, delta: delta),
    ];

    final emitter = node.widget == null ? null : emitters[node.widget];
    if (emitter != null) {
      return emitter.emitContainer(node, children);
    }
    return _flex(layout, children);
  }

  String _flex(FideLayout layout, List<String> children) {
    final axis = layout.dir == FideLayoutDir.row
        ? 'Axis.horizontal'
        : 'Axis.vertical';
    final cross = layout.dir == FideLayoutDir.row
        ? 'CrossAxisAlignment.center'
        : 'CrossAxisAlignment.stretch';
    final spaced = <String>[];
    for (final child in children) {
      if (spaced.isNotEmpty && layout.gap > 0) {
        final gap = _numLiteral(layout.gap);
        spaced.add(
          layout.dir == FideLayoutDir.row
              ? 'SizedBox(width: $gap)'
              : 'SizedBox(height: $gap)',
        );
      }
      spaced.add(child);
    }

    return 'Flex(\n'
        '  direction: $axis,\n'
        '  crossAxisAlignment: $cross,\n'
        '  mainAxisSize: MainAxisSize.min,\n'
        '  children: [\n'
        '${spaced.map((e) => _indent(e, 4)).join(',\n')}\n'
        '  ],\n'
        ')';
  }

  String _layoutBuilder(String child) =>
      'LayoutBuilder(\n'
      '  builder: (context, constraints) {\n'
      '    return ConstrainedBox(\n'
      '      constraints: const BoxConstraints(),\n'
      '      child: ${_indentAfterFirst(child, 6)},\n'
      '    );\n'
      '  },\n'
      ')';

  static String _indent(String text, int spaces) {
    final pad = ' ' * spaces;
    return text.split('\n').map((line) => '$pad$line').join('\n');
  }

  /// 只缩进后续行：用于 `child: <expr>` 这种首行已经有前缀的位置。
  static String _indentAfterFirst(String text, int spaces) {
    final pad = ' ' * spaces;
    final lines = text.split('\n');
    for (var i = 1; i < lines.length; i++) {
      lines[i] = '$pad${lines[i]}';
    }
    return lines.join('\n');
  }

  static String _escapeDartString(String raw) => raw
      .replaceAll(r'\', r'\\')
      .replaceAll("'", r"\'")
      .replaceAll('\n', r'\n')
      .replaceAll('\r', r'\r')
      .replaceAll('\t', r'\t');

  static String _numLiteral(num value) => value is double
      ? (value == value.truncateToDouble()
          ? value.toStringAsFixed(1)
          : value.toString())
      : value.toString();

  static double _number(Object? value, String nodeId, String path) {
    if (value is num) return value.toDouble();
    throw ArgumentError.value(value, path, '节点 $nodeId 的 $path 必须是数字。');
  }

  static FideLayoutDir _parseLayoutDir(Object? value, String nodeId) {
    if (value is String) {
      final dir = FideLayoutDir.parse(value);
      if (dir != null) return dir;
    }
    throw ArgumentError.value(
      value,
      'layout.dir',
      '节点 $nodeId 的 layout.dir 必须是 row/column/wrap/grid 之一。',
    );
  }

  /// 把一页的全部属性与布局合成成一张读数表，供同步率与冲突面板使用。
  ///
  /// **这是 `metrics` 的唯一数据入口**（R-FID-12：同步率由数据派生，不许手填）。
  /// 统计范围是「每个节点 × 每个断点 × 每个属性」，外加两条布局读数和
  /// 「覆盖指向已消失位置」的 orphan 记录。
  ///
  /// ### orphan 的判定
  ///
  /// 不靠节点是否存活这一条：节点还在、但它的某个属性被删掉，那条覆盖同样
  /// 是无主的（生成器再也读不到它）。所以判据是**基线里有没有这个位置**：
  ///
  /// ```text
  /// 节点不存在              → orphan
  /// props.X 已不在该节点上   → orphan
  /// 容器已没有 layout       → orphan
  /// ```
  ///
  /// ### 为什么布局也算进读数
  ///
  /// 只统计 `props.*` 会让「只改了布局」的微调在面板上完全不可见——
  /// 用户明明动了手，patch 比例一动不动，那是在骗他。
  static List<FideResolvedValue> resolveDocument({
    required FidePage page,
    required FideDelta delta,
  }) {
    final values = <FideResolvedValue>[];
    final live = <String, FideNode>{};

    for (final node in page.walk()) {
      live[node.id] = node;
      final layout = node.layout;
      for (final breakpoint in FideBreakpoints.all) {
        for (final entry in node.props.entries) {
          values.add(
            resolve(
              nodeId: node.id,
              breakpoint: breakpoint.id,
              path: 'props.${entry.key}',
              base: entry.value,
              delta: delta,
            ),
          );
        }
        if (layout == null) continue;
        values
          ..add(
            resolve(
              nodeId: node.id,
              breakpoint: breakpoint.id,
              path: 'layout.dir',
              base: layout.dir.name,
              delta: delta,
            ),
          )
          ..add(
            resolve(
              nodeId: node.id,
              breakpoint: breakpoint.id,
              path: 'layout.gap',
              base: layout.gap,
              delta: delta,
            ),
          );
      }
    }

    // 覆盖层里指向基线已消失位置的那些键。它们必须在读数里出现，
    // 否则「有人绕过系统」这件事会被计数悄悄吞掉（手册 §6.7）。
    for (final override in delta.overrides.values) {
      if (_baseExists(live[override.nodeId], override.path)) continue;
      values.add(
        FideResolvedValue(
          nodeId: override.nodeId,
          breakpoint: override.breakpoint,
          path: override.path,
          base: null,
          delta: override.value,
          effective: override.value,
        ),
      );
    }

    return values;
  }

  /// 基线里是否存在这个覆盖路径对应的位置。
  static bool _baseExists(FideNode? node, String path) {
    if (node == null) return false;
    if (path.startsWith('props.')) {
      return node.props.containsKey(path.substring('props.'.length));
    }
    if (path.startsWith('layout.')) return node.layout != null;
    return false;
  }

  /// 合成单个属性：`产物 = base + delta`。
  ///
  /// **这条是纯函数，已实现**，因为它承载了整套设计的正确性证明：
  /// 命中 delta 的属性必须用 delta 值，未被命中的用 base，
  /// 而且两者都留在返回值里供冲突面板展示。
  static FideResolvedValue resolve({
    required String nodeId,
    required String breakpoint,
    required String path,
    required Object? base,
    required FideDelta delta,
  }) {
    final override = delta.pick(nodeId, breakpoint, path);
    return FideResolvedValue(
      nodeId: nodeId,
      breakpoint: breakpoint,
      path: path,
      base: base,
      delta: override?.value,
      // delta 命中即胜出。方案 §8.2 第 1 条：「delta 命中的属性，生成器
      // 永不许静默覆盖」——所以这里没有「哪个更新」的判断，delta 无条件优先。
      effective: override != null ? override.value : base,
    );
  }
}

/// 单个物料的片段生成器。
///
/// 物料作者实现这个接口就能被生成。契约只有一条：**输出必须是静态 Dart，
/// 不许引入任何运行时请求**（方案 §7.5 铁律第 2 条）。
abstract interface class FideEmitter {
  /// 物料 id，必须与 `spec.yaml` 的 `id` 一致。
  String get widgetId;

  /// 为一个叶子节点产出表达式级 Dart 片段。
  ///
  /// [resolved] 是已经合成完毕的属性集合，emitter 不需要（也不应该）
  /// 自己再去查 delta——合成只在一个地方发生。
  String emitLeaf(FideNode node, Map<String, FideResolvedValue> resolved);

  /// 为一个容器节点产出片段，子节点片段由 [children] 传入。
  String emitContainer(FideNode node, List<String> children);
}
