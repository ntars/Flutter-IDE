/// 校验器。**失败即拒绝，不产出半成品。**
///
/// 校验项全部来自方案 §5.1 的三条硬规则与 §8.1 的物料协议，一条不多一条不少：
///
/// 1. `children` 顺序即语义顺序 —— 不可校验（它是纪律，不是约束），只在文档写明；
/// 2. **叶子节点没有布局权** —— `leaf` 带 `layout` 直接 error；
/// 3. **`foldTo` 必填** —— 缺失即 error。
///
/// 另外三类校验也在这里，因为它们的失败模式同样是「产物看似正常但已经错了」：
///
/// - 节点 id 全局唯一（重复 id 会让写回改错节点，这是最严重的一类）；
/// - 物料 id 已注册（否则 codegen 会生成不存在的 Widget）；
/// - `token-ref` 指向的令牌存在（拼错令牌名不会崩，只会静默回退默认值）。
///
/// 「哪些属性是 token-ref」不是内核的知识，是**物料协议的知识**。校验器通过
/// [FideBlockRegistry] 问协议，而不是自己记一份属性名清单——这是
/// 「第三方能写物料而不改引擎」在校验层的落点。所以构造校验器时要带上注册表。
library;

import 'package:fide_design/fide_design.dart';
import 'package:fide_material_sdk/fide_material_sdk.dart';

import '../project_model/intent.dart';

/// 一条校验规则。
///
/// 用接口而不是一个大函数：规则可以单独开关、单独测，将来第三方想加自己的
/// 规则也不用改内核——与物料协议「让第三方能写物料而不改引擎」同一个思路。
abstract interface class FideRule {
  /// 规则名，出现在诊断信息里，便于用户搜索。
  String get name;

  /// 执行校验，把发现的问题追加进 [sink]。
  void check(FidePage page, void Function(FideDiagnostic) sink);
}

/// 容器：跑一组规则，汇总诊断。
final class FideValidator {
  const FideValidator({required this.rules});

  final List<FideRule> rules;

  /// 默认规则集。顺序无关，每条规则只看自己关心的字段。
  ///
  /// [blocks] 是项目的物料注册表：`token-ref` 规则必须问它「哪些属性要查令牌」，
  /// 内核不持有这份清单。默认空表意味着「没有物料协议可依」——此时
  /// 令牌校验会自动跳过，而不是拿一份硬编码属性名冒充协议。
  factory FideValidator.standard({
    FideBlockRegistry blocks = const FideBlockRegistry({}),
  }) => FideValidator(
    rules: [
      const LeafHasNoLayoutRule(),
      const FoldToRequiredRule(),
      const UniqueIdRule(),
      const PriorityRangeRule(),
      const ContainerHasChildrenRule(),
      BlockRegisteredRule(blocks: blocks),
      TokenRefRule(blocks: blocks),
    ],
  );

  /// 校验一页。返回全部诊断（可能有 warning，不阻断）。
  ///
  /// 规则只负责产出「哪里错、怎么改」，**规则名由这里统一盖上**：让每条规则
  /// 自己填名字，就会有十条规则十处重复、迟早有一处写错。
  List<FideDiagnostic> validate(FidePage page) {
    final out = <FideDiagnostic>[];
    for (final rule in rules) {
      rule.check(page, (d) => out.add(d.withRule(rule.name)));
    }
    return out;
  }

  /// 是否存在阻断性错误。调用方用它决定要不要继续 codegen。
  bool hasBlockingError(List<FideDiagnostic> diagnostics) =>
      diagnostics.any((d) => d.severity.blocks);
}

/// 规则 1：叶子节点不得声明 `layout`。
///
/// 方案 §5.1 第 2 条原文：「叶子节点没有布局权，校验器直接拒绝叶子上的 layout 键」。
/// 报的是 error 而不是 warning：叶子的 layout 会被 codegen 静默忽略，
/// 用户以为改了布局、实际没改，这种「改了但没生效」比报错更难接受。
final class LeafHasNoLayoutRule implements FideRule {
  const LeafHasNoLayoutRule();

  @override
  String get name => 'leaf-has-no-layout';

  @override
  void check(FidePage page, void Function(FideDiagnostic) sink) {
    for (final node in page.walk()) {
      if (node.isLeaf && node.layout != null) {
        sink(
          FideDiagnostic(
            severity: FideSeverity.error,
            message: '叶子节点 ${node.id} 声明了 layout。',
            nodeId: node.id,
            hint: '把 layout 移到包住它的容器上；叶子只声明 widget 与 props。',
          ),
        );
      }
    }
  }
}

/// 规则 2：`foldTo` 必填。
///
/// 方案 §5.1 第 3 条：「折叠不等于删除，去哪必须说清」，所以没有默认值。
/// 即使 `none` 也必须显式写——「永不折叠」是一个需要被记录的决定。
final class FoldToRequiredRule implements FideRule {
  const FoldToRequiredRule();

  @override
  String get name => 'foldto-required';

  @override
  void check(FidePage page, void Function(FideDiagnostic) sink) {
    for (final node in page.walk()) {
      if (node.foldTo == null) {
        sink(
          FideDiagnostic(
            severity: FideSeverity.error,
            message: '节点 ${node.id} 缺少 foldTo。',
            nodeId: node.id,
            hint:
                '填 overflow / icon / tooltip / collapse / none 之一；'
                '不想折叠就明确写 none。',
          ),
        );
      }
    }
  }
}

/// 规则 3：节点 id 全局唯一。
///
/// 重复 id 是危害最大的一类错误：写回靠 id 定位源码，重复时可能改到另一个
/// 节点，而文件语法完全正常——`dart analyze` 也不会报。所以这条必须 error。
final class UniqueIdRule implements FideRule {
  const UniqueIdRule();

  @override
  String get name => 'unique-id';

  @override
  void check(FidePage page, void Function(FideDiagnostic) sink) {
    final seen = <String>{};
    for (final node in page.walk()) {
      if (!seen.add(node.id)) {
        sink(
          FideDiagnostic(
            severity: FideSeverity.error,
            message: '节点 id 重复：${node.id}。',
            nodeId: node.id,
            hint: 'id 用于源码写回定位，必须唯一；给其中一个加语义后缀。',
          ),
        );
      }
    }
  }
}

/// 规则 4：`priority` 必须在 1–3 之间。
///
/// 这个字段决定窄屏折叠顺序，越界值不会崩，但会让排序结果不可解释。
final class PriorityRangeRule implements FideRule {
  const PriorityRangeRule();

  @override
  String get name => 'priority-range';

  @override
  void check(FidePage page, void Function(FideDiagnostic) sink) {
    for (final node in page.walk()) {
      if (node.priority < 1 || node.priority > 3) {
        sink(
          FideDiagnostic(
            severity: FideSeverity.error,
            message: '节点 ${node.id} 的 priority 为 ${node.priority}，超出 1–3。',
            nodeId: node.id,
            hint: '1 最重要、3 最次要。',
          ),
        );
      }
    }
  }
}

/// 规则 5：容器没有子节点 → warning。
///
/// 只警告不阻断：空容器是合法的中间态（刚拖进来还没放东西），但它几乎总是
/// 意味着被误删了子节点，所以要提出来。
final class ContainerHasChildrenRule implements FideRule {
  const ContainerHasChildrenRule();

  @override
  String get name => 'container-has-children';

  @override
  void check(FidePage page, void Function(FideDiagnostic) sink) {
    for (final node in page.walk()) {
      if (node.isContainer && node.children.isEmpty) {
        sink(
          FideDiagnostic(
            severity: FideSeverity.warning,
            message: '容器 ${node.id} 没有子节点。',
            nodeId: node.id,
            hint: '若是有意留空可忽略；否则检查是否误删了 children。',
          ),
        );
      }
    }
  }
}

/// 规则 6：叶子引用的物料必须已在物料库注册。
///
/// 这条不是「锦上添花」：`widget: ntars.does_not_exist` 在语法层完全合法，
/// `dart analyze` 也不会报（生成的代码里类不存在，报错发生在很远的地方）。
/// 更糟的是不校验就轮到令牌规则——它查不到 spec，只能静默跳过，于是
/// **未注册物料的 token-ref 永远不被检查**，用户会以为「通过了就是对的」。
/// 所以注册检查必须排在令牌检查之前，且缺物料库时不猜。
final class BlockRegisteredRule implements FideRule {
  const BlockRegisteredRule({required this.blocks});

  /// 项目的物料注册表。空表 = 没有协议可依，规则静默跳过。
  final FideBlockRegistry blocks;

  @override
  String get name => 'block-registered';

  @override
  void check(FidePage page, void Function(FideDiagnostic) sink) {
    if (blocks.specs.isEmpty) return;

    for (final node in page.walk()) {
      if (!node.isLeaf) continue;
      final widget = node.widget;
      // widget 缺失由解析阶段报过，这里不重复。
      if (widget == null || blocks.contains(widget)) continue;

      sink(
        FideDiagnostic(
          severity: FideSeverity.error,
          message: '节点 ${node.id} 引用了未注册物料：$widget。',
          nodeId: node.id,
          hint: _hint(widget),
        ),
      );
    }
  }

  /// 拼错物料 id 时给出最接近的已注册 id。
  ///
  /// 判定用「点分后最后一段的编辑距离 ≤ 2」这种粗糙规则，而不是引入一个
  /// 模糊匹配库：物料 id 通常只错一两个字符，粗糙规则足够，也不给
  /// 「猜得太聪明反而误导」留空间。找不到近似项就退回列举全部已注册 id。
  String _hint(String widget) {
    final known = blocks.specs.keys.toList(growable: false)..sort();
    final lastSegment = widget.contains('.')
        ? widget.substring(widget.lastIndexOf('.') + 1)
        : widget;

    final close = known
        .where((k) {
          final tail = k.contains('.')
              ? k.substring(k.lastIndexOf('.') + 1)
              : k;
          return _distance(tail, lastSegment) <= 2;
        })
        .toList(growable: false);

    if (close.isNotEmpty) {
      return '最接近的已注册物料：${close.take(3).join('、')}。';
    }
    return '已注册物料：${known.take(6).join('、')}。'
        '第三方物料放进 blocks/<name>/spec.yaml 即可被发现。';
  }

  /// 两个字符串的编辑距离（插入/删除/替换各算 1）。
  static int _distance(String a, String b) {
    final prev = List<int>.generate(b.length + 1, (i) => i);
    final cur = List<int>.filled(b.length + 1, 0);
    for (var i = 1; i <= a.length; i++) {
      cur[0] = i;
      for (var j = 1; j <= b.length; j++) {
        final cost = a[i - 1] == b[j - 1] ? 0 : 1;
        final del = prev[j] + 1;
        final ins = cur[j - 1] + 1;
        final sub = prev[j - 1] + cost;
        cur[j] = del < ins ? (del < sub ? del : sub) : (ins < sub ? ins : sub);
      }
      for (var j = 0; j <= b.length; j++) {
        prev[j] = cur[j];
      }
    }
    return prev[b.length];
  }
}

/// 规则 7：`token-ref` 必须指向已注册令牌。
///
/// **判定依据完全来自物料协议**：某属性是不是 token-ref，由该节点的物料
/// `spec.yaml` 声明（`type: token-ref`），内核不认识任何属性名。所以这条规则
/// 必须拿着物料注册表工作；没有注册表时它什么都不报——不知道就别猜。
///
/// 报 error 的两类写法：
/// - 值不是字符串（写了 `24` 这种裸值）——协议说这属性只收令牌名；
/// - 值是字符串但没注册（拼错令牌名）——运行时不会崩，只会静默回退默认值。
///
/// 刻意**不校验令牌种类**（字号属性写成颜色令牌不报错）：协议里没有声明
/// 「这个属性只收哪一组令牌」，提前加约束会让物料写不出来。
final class TokenRefRule implements FideRule {
  const TokenRefRule({required this.blocks});

  /// 项目的物料注册表。空表 = 没有协议可依，规则静默跳过。
  final FideBlockRegistry blocks;

  @override
  String get name => 'token-ref';

  @override
  void check(FidePage page, void Function(FideDiagnostic) sink) {
    if (blocks.specs.isEmpty) return;

    for (final node in page.walk()) {
      if (!node.isLeaf) continue;

      final widget = node.widget;
      if (widget == null) continue;
      final spec = blocks.byId(widget);
      // 物料未注册：无法知道它有哪些 token-ref 属性，留给「物料已注册」这类
      // 规则去报，不在这里猜。
      if (spec == null) continue;

      for (final propName in spec.tokenRefProps) {
        if (!node.props.containsKey(propName)) continue;
        final value = node.props[propName];

        if (value is! String) {
          sink(
            FideDiagnostic(
              severity: FideSeverity.error,
              message:
                  '节点 ${node.id} 的 $propName 必须是设计令牌名，'
                  '实际是 ${value.runtimeType}（$value）。',
              nodeId: node.id,
              hint: '物料 ${spec.id} 把 $propName 声明为 token-ref，只收令牌名，'
                  '不要填裸值。${_suggestion('')}',
            ),
          );
          continue;
        }

        if (!FideTokens.contains(value)) {
          sink(
            FideDiagnostic(
              severity: FideSeverity.error,
              message: '节点 ${node.id} 的 $propName 指向未注册令牌：$value。',
              nodeId: node.id,
              hint: _suggestion(value),
            ),
          );
        }
      }
    }
  }

  /// 拼错时的建议：优先给同前缀（`display/` 段）的已注册名，让用户一眼看出
  /// 是拼写问题；前缀也对不上时退回几条样例，至少给个格式参照。
  static String _suggestion(String badValue) {
    final slash = badValue.indexOf('/');
    if (slash > 0) {
      final prefix = badValue.substring(0, slash);
      final sameGroup = FideTokens.all.keys
          .where((k) => k.startsWith('$prefix/'))
          .toList(growable: false);
      if (sameGroup.isNotEmpty) {
        return '同组已注册令牌：${sameGroup.take(4).join('、')}。';
      }
    }
    final samples = FideTokens.all.keys.take(3).join('、');
    return '令牌名形如 group/variant，例如 $samples。';
  }
}
