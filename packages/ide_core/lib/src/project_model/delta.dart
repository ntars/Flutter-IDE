/// 覆盖层（Delta）：人手微调只记差异，不复制整页（方案 §5.3）。
///
/// **这是整个产品最重要的一条设计。** 它替代了「同步按钮」：
///
/// ```
/// 产物 = 生成基线(base) + 覆盖层(delta)
/// ```
///
/// - `base` 每次可重算，随时可丢（改一次大纲就重新生成）；
/// - `delta` 永久保留，体积极小（只记「哪个节点、哪个断点、哪个属性、什么值」）；
/// - 二者叠加天然等于「既跟上了上游变更，又保住了我的微调」。
///
/// 所以不需要同步。同步是默认行为，真正需要的是**冲突仲裁**——即当 base 的
/// 新值与 delta 的旧值指向同一处时，让人来选。
library;

import 'package:fide_design/fide_design.dart';
import 'package:yaml/yaml.dart';

import 'yaml_value.dart';

/// 覆盖的粒度：一个节点在某一个断点下的一组属性差异。
///
/// 键的构造规则（全库唯一，生成器与面板都靠它对齐）：
/// `nodeId` + `/` + `breakpointId` + `/` + `propPath`。
/// 例如 `hero.title/compact/props.style.fontSize`。
///
/// 用字符串键而不是嵌套 Map：覆盖层要被序列化进 git，扁平结构 diff 只有一行，
/// 嵌套结构改一个值会产生三行上下文变化。方案 §15 的验收标准「改一个值，
/// git diff 只有一行」就是靠这个扁平化成立的。
final class FideOverride {
  const FideOverride({
    required this.nodeId,
    required this.breakpoint,
    required this.path,
    required this.value,
  });

  /// 被覆盖的节点 id，对应源码里的 `Semantics(identifier:)`。
  final String nodeId;

  /// 断点档位名（`compact` / `medium` / `expanded` / `large`）。
  ///
  /// 覆盖必须绑断点：同一个字号在手机与桌面本就该不同，不绑断点的覆盖
  /// 等于把一次局部微调放大成全端变更。
  final String breakpoint;

  /// 属性路径，形如 `props.style.fontSize` 或 `layout.dir`。
  final String path;

  /// 新值。类型由属性路径决定，此处保持 `Object?` 交给校验器判。
  final Object? value;

  /// 覆盖层内的唯一键。见类文档。
  String get key => '$nodeId/$breakpoint/$path';

  @override
  String toString() => 'FideOverride($key = $value)';
}

/// 一页的完整覆盖层。
final class FideDelta {
  const FideDelta({
    required this.version,
    required this.page,
    this.overrides = const {},
  });

  final int version;

  /// 覆盖层所属页面 id。
  final String page;

  /// 键为 [FideOverride.key]，保证同一处只有一个覆盖值。
  ///
  /// Map 而非 List：覆盖的语义是「这个位置的值是 X」，重复条目没有意义。
  /// 用 List 会让「同键两条」变成一种可能被静默接受的状态。
  final Map<String, FideOverride> overrides;

  /// 该节点在该断点下被覆盖的属性路径集合。冲突仲裁面板按它筛。
  ///
  /// 这是「delta 命中的属性，生成器永不许静默覆盖」（方案 §8.2 第 1 条）
  /// 的检索入口：codegen 每写一个属性前都查一次。
  Set<String> pathsOf(String nodeId, String breakpoint) {
    final result = <String>{};
    for (final o in overrides.values) {
      if (o.nodeId == nodeId && o.breakpoint == breakpoint) {
        result.add(o.path);
      }
    }
    return result;
  }

  /// 取某处的覆盖值，没有覆盖返回 `null`。
  FideOverride? pick(String nodeId, String breakpoint, String path) =>
      overrides['$nodeId/$breakpoint/$path'];

  /// 设置一处覆盖，返回新的 delta。
  ///
  /// 用同键替换而不是重复追加：覆盖的语义是「这个位置的值是 X」，
  /// 同一个位置永远只有一条记录，这也是「改一个值 git diff 只有一行」的前提。
  FideDelta withOverride({
    required String nodeId,
    required String breakpoint,
    required String path,
    required Object? value,
  }) {
    if (nodeId.isEmpty || nodeId.contains('/')) {
      throw ArgumentError.value(nodeId, 'nodeId', '节点 id 必须是非空且不含斜杠。');
    }
    if (FideBreakpoints.byId(breakpoint) == null) {
      throw ArgumentError.value(breakpoint, 'breakpoint', '档位名不在断点策略表内。');
    }
    if (path.isEmpty || path.contains('/')) {
      throw ArgumentError.value(path, 'path', '属性路径必须是非空且不含斜杠。');
    }
    final override = FideOverride(
      nodeId: nodeId,
      breakpoint: breakpoint,
      path: path,
      value: value,
    );
    final next = Map<String, FideOverride>.of(overrides)
      ..[override.key] = override;
    return FideDelta(
      version: version,
      page: page,
      overrides: Map.unmodifiable(next),
    );
  }

  /// 清空某节点的全部覆盖，返回新的 delta。
  ///
  /// 方案 §8.3 的「回收动作」：单节点 delta 一键清空回 `auto`。
  /// 没有回收机制，系统一定会烂在「没人敢改」。
  FideDelta clearNode(String nodeId) {
    final next = <String, FideOverride>{};
    for (final entry in overrides.entries) {
      if (entry.value.nodeId != nodeId) next[entry.key] = entry.value;
    }
    return FideDelta(
      version: version,
      page: page,
      overrides: Map.unmodifiable(next),
    );
  }

  /// 删除一处覆盖，返回新的 delta。
  ///
  /// 与 [clearNode] 的区别是粒度：冲突面板的「回收微调」只回收**这一处**
  /// （这一个节点、这一个档位、这一个属性路径），不能顺手把同节点其它档位的
  /// 微调一起删掉。因此三个维度都要给全，不接受「只按路径删」那种省事写法。
  FideDelta withoutOverride({
    required String nodeId,
    required String breakpoint,
    required String path,
  }) {
    final key = '$nodeId/$breakpoint/$path';
    if (!overrides.containsKey(key)) return this;
    final next = Map<String, FideOverride>.of(overrides)..remove(key);
    return FideDelta(
      version: version,
      page: page,
      overrides: Map.unmodifiable(next),
    );
  }

  /// 空覆盖层。新建页面时用它占位，避免 codegen 到处判 null。
  static FideDelta empty(String page) =>
      FideDelta(version: 1, page: page, overrides: const {});

  /// 从 YAML 解析。
  ///
  /// 磁盘上写的是**可读的嵌套结构**（人要在 git 里看懂），
  /// 内存里存的是**扁平 Map**（查得快、同键唯一）。两者形状不同是刻意的：
  ///
  /// ```yaml
  /// overrides:
  ///   hero.title:
  ///     compact:
  ///       props.style: display/small
  /// ```
  ///
  /// 展开后得到一条 `hero.title/compact/props.style = display/small`。
  ///
  /// 解析规则与 [toYaml] 必须严格互逆，否则「打开再保存」会改写用户文件——
  /// 那是最不可接受的一类 bug，所以两边一起实现、一起测。
  ///
  /// 格式非法时抛 [FideDeltaFormatException]（消息是中文、可直接展示）。
  /// 不返回半成品：半个覆盖层会被 codegen 当真，产出的代码看似正常却少了
  /// 用户微调，比直接报错更难排查。
  static FideDelta parse(String yamlSource) {
    final Object? doc;
    try {
      doc = loadYaml(yamlSource);
    } on YamlException catch (e) {
      throw FideDeltaFormatException('覆盖层 YAML 语法错误：${e.message}');
    }

    if (doc is! YamlMap) {
      throw const FideDeltaFormatException('覆盖层的根节点必须是映射（map）。');
    }

    final version = doc['version'];
    if (version is! int) {
      throw const FideDeltaFormatException(
        '覆盖层缺少 version，或它不是整数。',
        hint: '填 1；将来结构变更时靠它做迁移。',
      );
    }

    final page = doc['page'];
    if (page is! String || page.isEmpty) {
      throw const FideDeltaFormatException(
        '覆盖层缺少 page，或它不是非空字符串。',
        hint: '填这一页的页面 id，例如 home。',
      );
    }

    final overridesRaw = doc['overrides'];
    if (overridesRaw == null) {
      return FideDelta(version: version, page: page, overrides: const {});
    }
    if (overridesRaw is! YamlMap) {
      throw const FideDeltaFormatException('overrides 必须是映射。');
    }

    final flat = <String, FideOverride>{};
    for (final nodeEntry in overridesRaw.entries) {
      final nodeId = nodeEntry.key;
      if (nodeId is! String || nodeId.isEmpty) {
        throw const FideDeltaFormatException('overrides 下的节点 id 必须是非空字符串。');
      }
      // 键用 `/` 拼装，所以任何一段含 `/` 都会让「定位」变成二义。
      // 在解析时拦住，而不是等 codegen 去猜。
      if (nodeId.contains('/')) {
        throw FideDeltaFormatException(
          '节点 id「$nodeId」不能包含斜杠。',
          hint: '覆盖键用 / 分隔 nodeId、档位、属性路径三段。',
        );
      }

      final byBreakpoint = nodeEntry.value;
      if (byBreakpoint is! YamlMap) {
        throw FideDeltaFormatException('节点「$nodeId」下必须是「档位 → 属性」的映射。');
      }

      for (final bpEntry in byBreakpoint.entries) {
        final breakpoint = bpEntry.key;
        if (breakpoint is! String) {
          throw FideDeltaFormatException('节点「$nodeId」下的档位名必须是字符串。');
        }
        // 档位名非法不会报错、只会永远不生效——那是最难查的一类问题，
        // 所以在解析阶段就拒绝，并列出合法值。
        if (FideBreakpoints.byId(breakpoint) == null) {
          throw FideDeltaFormatException(
            '节点「$nodeId」的档位名「$breakpoint」不在断点策略表内。',
            hint: '合法值：${FideBreakpoints.ids.join(' / ')}。',
          );
        }

        final byPath = bpEntry.value;
        if (byPath is! YamlMap) {
          throw FideDeltaFormatException(
            '节点「$nodeId」在档位「$breakpoint」下必须是「属性路径 → 值」的映射。',
          );
        }

        for (final pathEntry in byPath.entries) {
          final path = pathEntry.key;
          if (path is! String || path.isEmpty) {
            throw FideDeltaFormatException(
              '节点「$nodeId」在档位「$breakpoint」下的属性路径必须是非空字符串。',
            );
          }
          if (path.contains('/')) {
            throw FideDeltaFormatException(
              '属性路径「$path」不能包含斜杠。',
              hint: '写成 props.style 这种点分形式；令牌值里的 / 属于值，不属于路径。',
            );
          }

          final override = FideOverride(
            nodeId: nodeId,
            breakpoint: breakpoint,
            path: path,
            value: plainYamlValue(pathEntry.value),
          );
          // 同键两条在嵌套结构里写不出来（YAML 的 map 键唯一），
          // 这里再加一层保险：真出现就报错，不静默取后写的那条。
          if (flat.containsKey(override.key)) {
            throw FideDeltaFormatException('覆盖键重复：${override.key}。');
          }
          flat[override.key] = override;
        }
      }
    }

    return FideDelta(
      version: version,
      page: page,
      overrides: Map.unmodifiable(flat),
    );
  }

  /// 序列化成 YAML 文本，与 [parse] 严格互逆。
  ///
  /// 输出刻意做成**稳定顺序**：节点 id 升序、档位按断点表从窄到宽、路径升序。
  /// 顺序稳定，git diff 才只反映「真的改了哪个值」——否则换台机器打开一次
  /// 就会重排全文，把一次微调淹没在几十行噪声里。
  ///
  /// 值的写法：标量走最小引号规则（能不加引号就不加，但 `123` 这种字符串
  /// 必须加，否则读回来变成 int）；嵌套容器走流式 `{a: 1}` / `[1, 2]`。
  /// 覆盖层的值是「一个属性的新值」，天然很小，流式写法不会长到难读。
  String toYaml() {
    final buffer = StringBuffer()
      ..writeln('version: $version')
      ..writeln('page: ${_scalar(page)}');

    if (overrides.isEmpty) {
      buffer.writeln('overrides: {}');
      return buffer.toString();
    }

    // nodeId → 档位 → 路径 → 值，先在内存里重建出嵌套形状。
    final nested = <String, Map<String, Map<String, Object?>>>{};
    for (final override in overrides.values) {
      nested
          .putIfAbsent(override.nodeId, () => {})
          .putIfAbsent(override.breakpoint, () => {})[override.path] =
          override.value;
    }

    buffer.writeln('overrides:');
    final nodeIds = nested.keys.toList()..sort();
    for (final nodeId in nodeIds) {
      buffer.writeln('  ${_scalar(nodeId)}:');
      final byBreakpoint = nested[nodeId]!;
      // 按断点表顺序输出（窄 → 宽），而不是字母序：读的时候「先手机后桌面」
      // 跟人想事情的顺序一致。
      final breakpoints = byBreakpoint.keys.toList()
        ..sort(
          (a, b) => FideBreakpoints.ids.indexOf(a)
              .compareTo(FideBreakpoints.ids.indexOf(b)),
        );
      for (final breakpoint in breakpoints) {
        buffer.writeln('    ${_scalar(breakpoint)}:');
        final byPath = byBreakpoint[breakpoint]!;
        final paths = byPath.keys.toList()..sort();
        for (final path in paths) {
          buffer.writeln(
            '      ${_scalar(path)}: ${_value(byPath[path])}',
          );
        }
      }
    }
    return buffer.toString();
  }

  /// 标量写法。能裸写就裸写，裸写会被读成别的东西时加引号。
  static String _scalar(String raw) {
    if (raw.isEmpty) return "''";
    final plain = RegExp(r'^[A-Za-z0-9_.\-+/%]+$');
    final looksReserved = const {
      'true',
      'false',
      'null',
      'yes',
      'no',
      'on',
      'off',
      'y',
      'n',
    }.contains(raw.toLowerCase());
    // 纯数字 / 浮点形态的字符串必须加引号，否则读回来类型就变了。
    final looksNumeric = double.tryParse(raw) != null;
    if (plain.hasMatch(raw) && !looksReserved && !looksNumeric) return raw;
    return "'${raw.replaceAll("'", "''")}'";
  }

  /// 任意值的写法。容器走流式，标量交给 [_scalar]。
  static String _value(Object? value) {
    if (value == null) return 'null';
    if (value is bool) return value ? 'true' : 'false';
    if (value is num) {
      // double 保留小数点：`16` 与 `16.0` 在 YAML 里类型不同，写丢小数点
      // 会让「原来给的 16.0」变成 int，下游 `is double` 就落空了。
      if (value is double && value == value.truncateToDouble()) {
        return value.toStringAsFixed(1);
      }
      return value.toString();
    }
    if (value is String) {
      // 含换行或控制字符时用双引号转义：单引号在 YAML 里会把换行折叠成空格，
      // 值会静默变形。
      if (value.contains('\n') || value.contains('\r') || value.contains('\t')) {
        return '"${value
            .replaceAll(r'\', r'\\')
            .replaceAll('"', r'\"')
            .replaceAll('\n', r'\n')
            .replaceAll('\r', r'\r')
            .replaceAll('\t', r'\t')}"';
      }
      return _scalar(value);
    }
    if (value is List) {
      return '[${value.map(_value).join(', ')}]';
    }
    if (value is Map) {
      final entries = value.entries
          .where((e) => e.key is String)
          .map((e) => '${_scalar(e.key as String)}: ${_value(e.value)}');
      return '{${entries.join(', ')}}';
    }
    // 走到这里说明值不是 YAML 能表达的类型（比如自定义对象）。
    // 不 toString 蒙混过去——那会写进一个读不回来的值。
    throw FideDeltaFormatException(
      '属性值类型无法序列化：${value.runtimeType}。',
      hint: '覆盖层的值只支持 null / 布尔 / 数字 / 字符串 / 列表 / 映射。',
    );
  }
}

/// 覆盖层格式错误。
///
/// 单独一个类型而不是 `FormatException`：调用方要能在 catch 时区分
/// 「用户的 delta 写错了」和「程序自己出 bug」，前者提示怎么改，后者要报错。
final class FideDeltaFormatException implements Exception {
  const FideDeltaFormatException(this.message, {this.hint});

  /// 说清哪里错了。
  final String message;

  /// 说清怎么改。校验/报错必须可执行，否则用户只能猜。
  final String? hint;

  @override
  String toString() => hint == null ? message : '$message 建议：$hint';
}
