/// AST 写回：analyzer + 区间精确替换（方案 §7.2）。
///
/// **不做整文件重排，做区间替换。** 步骤：
///
/// ```
/// 1. parseString(source) 得到 AST
/// 2. 按 Semantics.identifier 找到目标 Widget 表达式节点
/// 3. 定位目标参数的实参节点，取 offset / length
/// 4. 用新字面量替换该区间文本
/// 5. 仅对该区间跑格式化对齐
/// 6. 写盘 → hot reload
/// ```
///
/// 关于「Dart 没有 recast」这件事，方案 §7.2 的判断基本正确但不完整：
/// `dart_style` 确实会重排整个文件，但 diff 噪声还有第二个来源——**formatter
/// 版本差异**。`dart_style` 3.7 引入 tall-style 格式化器，与 2.x 输出不兼容，
/// 同一份代码在两个版本下 diff 是整文件级别。所以三条纪律之外必须加一条：
/// **锁定 formatter 版本并写进锁文件**，否则 CI 与本地会互相覆盖。
library;

import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/diagnostic/diagnostic.dart';

/// 一处待替换的文本区间。
///
/// 用 offset + length 而不是 start/end：analyzer 的 AST 节点本身就是这个
/// 表示法，转换路径最短，也少一次「end 含不含」的歧义。
final class FideTextEdit {
  const FideTextEdit({
    required this.offset,
    required this.length,
    required this.replacement,
  });

  final int offset;
  final int length;
  final String replacement;

  @override
  String toString() => 'Edit($offset, $length → ${replacement.trim()})';
}

/// 写回结果。
final class FideWriteResult {
  const FideWriteResult({
    required this.success,
    this.source,
    this.error,
    this.edits = const [],
  });

  final bool success;

  /// 替换后的完整源码。失败时为 `null`。
  final String? source;

  /// 失败原因。写成「人话 + 定位」，因为这条信息会直接显示在 IDE 上。
  final String? error;

  /// 实际应用的全部替换。用于「改了哪几处」的确认提示。
  final List<FideTextEdit> edits;
}

/// 定位结果：命中区间 + 未命中/歧义的原因。
///
/// 为什么把「失败原因」和「区间」放在同一个返回值里：
/// `locateByIdentifier` 只返回 `FideRange?`，调用方拿到 null 无法区分
/// 「源码本身有语法错」「锚点不存在」「锚点重复」三种情况，而这三种在界面上
/// 该给的提示完全不同（前者要用户修语法，后两者要重新生成代码）。
final class FideLocateResult {
  const FideLocateResult.found(FideRange this.range) : message = null;

  const FideLocateResult.missed(this.message) : range = null;

  /// 命中的 Widget 表达式区间；未命中或歧义时为 `null`。
  final FideRange? range;

  /// 未命中原因（中文、可直接展示）。命中时为 `null`。
  final String? message;

  bool get isFound => range != null;
}

/// 区间写回器。
abstract final class FideAstWriter {
  /// 定位某个 `Semantics(identifier: 'target')` 包住的 Widget 表达式。
  ///
  /// 返回该表达式的 `(offset, length)`，找不到返回 `null`。
  ///
  /// 为什么按 `identifier` 而不是按变量名或行号：
  /// - 行号在大规模重排后失效；
  /// - 变量名可能被格式化或重命名；
  /// - `Semantics(identifier:)` 是生成时写入源码的稳定字符串，重构后仍有效
  ///   （方案 §5.2 的「双锚点互补」）。
  static FideRange? locateByIdentifier(String source, String identifier) =>
      locateDetailed(source, identifier).range;

  /// 同 [locateByIdentifier]，但同时带回未命中原因，供面板提示使用。
  static FideLocateResult locateDetailed(String source, String identifier) {
    // 先确认这份源码能被解析。语法错的源码里找不到锚点是正常结果，不该抛异常。
    final parsed = parseString(content: source, throwIfDiagnostics: false);
    if (parsed.errors.isNotEmpty) {
      return FideLocateResult.missed(
        '源码存在语法错误，无法定位锚点：${parsed.errors.first.message}',
      );
    }

    final collector = _SemanticsAnchorCollector(identifier);
    parsed.unit.accept(collector);

    // 一个 id 对应多处 = 生成链路出了问题（id 本应唯一，校验器已拦）。
    // 此时宁可不写回，也不能猜一个：猜错会默默改坏另一个组件。
    if (collector.matches.length > 1) {
      return FideLocateResult.missed(
        '锚点 "$identifier" 在源码中出现 ${collector.matches.length} 次，'
        '无法确定改哪一处，已放弃写入。',
      );
    }
    if (collector.matches.isEmpty) {
      return FideLocateResult.missed('源码中未找到锚点 "$identifier"。');
    }
    return FideLocateResult.found(collector.matches.single);
  }

  /// 生成链路写盘前的语法体检。
  ///
  /// 只关注 ERROR / WARNING 级别的诊断；INFO 属于风格建议，不阻塞构建。
  /// 这个方法刻意不抛异常，调用方可以一次拿到全部问题并在 CLI 上列全。
  static List<FideSyntaxIssue> checkSyntax(
    String source, {
    String path = '<dart>',
  }) {
    final parsed = parseString(content: source, throwIfDiagnostics: false);
    return parsed.errors
        .where(
          (e) =>
              e.severity == Severity.error || e.severity == Severity.warning,
        )
        .map(
          (e) => FideSyntaxIssue(
            path: path,
            line: _lineAt(source, e.offset),
            column: _columnAt(source, e.offset),
            message: e.message,
            severity: e.severity,
          ),
        )
        .toList();
  }

  /// 写回前后各跑一次；失败时直接中断，绝不落盘半成品。
  static void assertSyntax(String source, String path) {
    final issues = checkSyntax(source, path: path);
    if (issues.isEmpty) return;
    throw FideSyntaxException(issues);
  }

  /// 生成产物的唯一落盘入口：先语法体检，再创建目录并写入。
  ///
  /// `FideCodegen` 只产出字符串，CLI 不直接 `File.writeAsString`，
  /// 这样「坏代码不进项目」是链路保证，不是每个调用方各自的纪律。
  static Future<File> writeGeneratedFile({
    required String path,
    required String source,
  }) async {
    assertSyntax(source, path);
    final file = File(path);
    await file.parent.create(recursive: true);
    await file.writeAsString(source);
    return file;
  }

  /// 按 `Semantics(identifier:)` 找到节点，再把节点内某个具名参数的值整体替换。
  ///
  /// 这是「点选 → 改值 → 精确写回」的核心：只替换参数表达式区间，
  /// 不格式化整文件，所以一次改动在 git diff 里只多一行。
  static FideWriteResult replaceNodeArgument({
    required String source,
    required String identifier,
    required String argument,
    required String replacement,
  }) {
    final locate = locateDetailed(source, identifier);
    if (!locate.isFound) {
      return FideWriteResult(success: false, error: locate.message);
    }
    final parsed = parseString(content: source, throwIfDiagnostics: false);
    final collector = _SemanticsAnchorCollector(identifier);
    parsed.unit.accept(collector);
    if (collector.matches.length != 1) {
      return const FideWriteResult(success: false, error: '锚点不唯一，已放弃写入。');
    }
    final range = locate.range!;
    final argumentRange = _findArgumentRange(source, range, argument);
    if (argumentRange == null) {
      return FideWriteResult(
        success: false,
        error: '节点 "$identifier" 内没有参数 "$argument"，已放弃写入。',
      );
    }
    return replaceProperty(
      source: source,
      range: argumentRange,
      replacement: replacement,
    );
  }

  static FideRange? _findArgumentRange(
    String source,
    FideRange nodeRange,
    String argument,
  ) {
    // 表达式片段不是合法编译单元。补一层函数壳再解析，让 analyzer 能识别
    // `Text(..., maxLines: 2)` 里的命名参数；随后把区间偏移还原到原文。
    const prefix = 'Widget _f() => ';
    final slice = source.substring(nodeRange.offset, nodeRange.offset + nodeRange.length);
    final parsed = parseString(content: '$prefix$slice;', throwIfDiagnostics: false);
    final collector = _ArgumentCollector(argument);
    parsed.unit.accept(collector);
    if (collector.found == null) return null;
    return FideRange(
      offset: collector.found!.offset - prefix.length + nodeRange.offset,
      length: collector.found!.length,
    );
  }

  /// 把一个属性替换成新值。
  ///
  /// 骨架阶段只实现「整段表达式替换」这一种编辑，也就是把
  /// `fontSize: 24` 里的 `24` 换成 `40`。更复杂的编辑（增删参数）留待后续。
  static FideWriteResult replaceProperty({
    required String source,
    required FideRange range,
    required String replacement,
  }) {
    if (range.offset < 0 || range.offset + range.length > source.length) {
      return const FideWriteResult(
        success: false,
        error: '替换区间越界，已放弃写入（源文件未改动）。',
      );
    }

    final edit = FideTextEdit(
      offset: range.offset,
      length: range.length,
      replacement: replacement,
    );

    final next = source.replaceRange(
      edit.offset,
      edit.offset + edit.length,
      edit.replacement,
    );

    // 写回后必须自检：区间算错会产出语法错误的文件，而这种错误在编辑器里
    // 可能被缓存掩盖，等到 `flutter run` 才炸。方案 §11.2 的应对是
    // 「写回前后跑 dart analyze，失败自动回滚」——这里先做语法级自检，
    // 完整的 analyze 由调用方在写盘后执行。
    final check = parseString(content: next, throwIfDiagnostics: false);
    if (check.errors.isNotEmpty) {
      return FideWriteResult(
        success: false,
        error: '替换后源码存在语法错误，已放弃写入：${check.errors.first.message}',
      );
    }

    return FideWriteResult(success: true, source: next, edits: [edit]);
  }
}

/// 收集具名参数的实参区间。
class _ArgumentCollector extends RecursiveAstVisitor<void> {
  _ArgumentCollector(this.name);
  final String name;
  FideRange? found;

  @override
  void visitNamedArgument(NamedArgument node) {
    if (node.name.lexeme == name && found == null) {
      found = FideRange(offset: node.argumentExpression.offset, length: node.argumentExpression.length);
    }
    super.visitNamedArgument(node);
  }
}

/// 单一语法诊断，构建输出可直接打印。
final class FideSyntaxIssue {
  const FideSyntaxIssue({
    required this.path,
    required this.line,
    required this.column,
    required this.message,
    required this.severity,
  });

  final String path;
  final int line;
  final int column;
  final String message;
  final Severity severity;

  @override
  String toString() => '$path:$line:$column ${severity.name}: $message';
}

int _lineAt(String source, int offset) {
  final prefix = source.substring(0, offset.clamp(0, source.length));
  return prefix.split('\n').length;
}

int _columnAt(String source, int offset) {
  final prefix = source.substring(0, offset.clamp(0, source.length));
  return prefix.length - prefix.lastIndexOf('\n');
}

/// 写盘前语法自检失败。
final class FideSyntaxException implements Exception {
  FideSyntaxException(this.issues);

  final List<FideSyntaxIssue> issues;

  @override
  String toString() =>
      'Dart 语法检查失败: ${issues.map((i) => i.toString()).join('; ')}';
}

/// 源码中的一段区间。
final class FideRange {
  const FideRange({required this.offset, required this.length});

  final int offset;
  final int length;

  @override
  String toString() => 'FideRange($offset, $length)';
}

/// 收集所有 `Semantics(identifier: <目标>, child: <表达式>)` 的 child 区间。
///
/// 为什么只认 `MethodInvocation` 而不认构造函数调用：生成器统一走
/// `Semantics(...)` 这种 widget 构造写法（首字母大写但仍是方法调用形态，
/// analyzer 里 widget 构造是 `MethodInvocation`）。真正的 `InstanceCreation`
/// 出现在 `new Semantics(...)` 这种罕见写法里，生成器不产出，不做兼容——
/// 少一条分支就少一处判断错的可能。
///
/// 为什么不在这里直接抛异常：写回路径需要「不崩」优先。收集完由调用方
/// 根据条数决定，异常会让整次热重载中断。
final class _SemanticsAnchorCollector extends RecursiveAstVisitor<void> {
  _SemanticsAnchorCollector(this.identifier);

  final String identifier;

  final List<FideRange> matches = <FideRange>[];

  @override
  void visitMethodInvocation(MethodInvocation node) {
    // 后续还有嵌套的 Semantics（包裹同一个 child），所以先递归再判断当前节点，
    // 保证内层锚点也能被收集到。
    super.visitMethodInvocation(node);

    if (node.methodName.name != 'Semantics') return;

    ArgumentList args = node.argumentList;

    Expression? child;
    bool idMatched = false;

    for (final argument in args.arguments) {
      // analyzer 14 起具名实参是 `NamedArgument`（旧版叫 `NamedExpression`），
      // 名字在 `name` token 上、值在 `argumentExpression` 上。
      if (argument is! NamedArgument) continue;
      final name = argument.name.lexeme;
      final value = argument.argumentExpression;

      if (name == 'identifier' && _literalString(value) == identifier) {
        idMatched = true;
      } else if (name == 'child') {
        child = value;
      }
    }

    if (!idMatched || child == null) return;
    matches.add(FideRange(offset: child.offset, length: child.length));
  }

  /// 取字符串字面量的值；非字面量（变量、拼接）返回 `null`。
  ///
  /// 只认纯字面量是有意的：生成器写出的锚点永远是字面量，遇到非字面量说明
  /// 源码被人手改过，这时候不去猜它运行期会等于什么。
  static String? _literalString(Expression expression) {
    if (expression is SimpleStringLiteral) return expression.value;
    if (expression is AdjacentStrings) {
      final buffer = StringBuffer();
      for (final part in expression.strings) {
        final value = _literalString(part);
        if (value == null) return null;
        buffer.write(value);
      }
      return buffer.toString();
    }
    return null;
  }
}
