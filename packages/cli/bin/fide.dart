// Fide CLI 入口。
//
// **存在理由**：证明内核真的与界面解耦（方案 §6.1 的「关键决策」）。如果
// 这个文件能跑，就说明「内核是纯 Dart 库、可完全脱离 IDE 用 CLI 调用」这句话
// 不是文档上的主张，而是可验证的事实。
//
// CLI 提供 validate / blocks / build 三条命令，build 支持写盘与 --check 自检。
//
// 用法：
//   dart run packages/cli/bin/fide.dart validate --project .
//   dart run packages/cli/bin/fide.dart blocks --project .
import 'dart:io';

import 'package:args/args.dart';
import 'package:args/command_runner.dart';
import 'package:fide_core/fide_core.dart';
import 'package:fide_design/fide_design.dart';
import 'package:fide_material_sdk/fide_material_sdk.dart';
import 'package:path/path.dart' as p;

Future<void> main(List<String> arguments) async {
  final runner =
      CommandRunner<int>('fide', 'Fide 命令行：校验意图大纲、检查物料库、生成代码。不启动图形界面。')
        ..addCommand(_ValidateCommand())
        ..addCommand(_BlocksCommand())
        ..addCommand(_BuildCommand());

  try {
    final code = await runner.run(arguments);
    exit(code ?? 0);
  } on UsageException catch (e) {
    stderr.writeln(e.message);
    stderr.writeln();
    stderr.writeln(e.usage);
    exit(64); // EX_USAGE
  }
}

/// 全局参数：项目根目录。所有子命令都要它。
///
/// 写成 mixin 而不是基类：`Command` 是 `args` 包的类，mixin 不占继承位。
/// 注意 mixin 拿不到 `argResults`（那是 `Command` 的成员），所以每个命令
/// 自己取值——两条重复的 `addOption` 比一层 metaclass 抽象更容易读。
void _addProjectOption(ArgParser parser) {
  parser.addOption('project', abbr: 'p', help: '项目根目录。', defaultsTo: '.');
}

/// 项目根：位置参数优先，否则用 `--project`。
///
/// 手册 §3.2 / §3.3 的命令一律写成 `fide build templates/starter_app`
/// （位置参数），而 `--project` 是历史写法。两种都接受，免得文档与实现
/// 各说一套——这正是 R-FID-03「GUI 与 CLI 行为一致」在参数层的落点。
String _projectRoot(ArgResults results) {
  final rest = results.rest;
  if (rest.isNotEmpty) return rest.first;
  return '${results['project']}';
}

/// `validate`：跑校验器，按诊断严重度决定退出码。
///
/// 退出码约定（CI 依赖它，不能随意改）：
/// - 0 = 全部通过（可能有 warning）
/// - 1 = 存在阻断性 error
/// - 2 = 项目或文档打不开
class _ValidateCommand extends Command<int> {
  _ValidateCommand() {
    _addProjectOption(argParser);
    argParser.addOption('page', help: '只校验某一页。省略则校验全部页面。');
    argParser.addOption(
      'blocks',
      help: '物料库目录。省略则用 <project>/blocks。官方物料库可指向仓库根的 blocks。',
    );
  }

  @override
  String get name => 'validate';

  @override
  String get description => '校验意图大纲（叶子布局权、foldTo 必填、id 唯一、令牌）。';

  @override
  Future<int> run() async {
    final root = _projectRoot(argResults!);
    final project = FideProject.open(root);
    if (project == null) {
      stderr.writeln('不是有效的 Fide 项目：$root');
      stderr.writeln('需要存在 pubspec.yaml。');
      return 2;
    }

    final requested = argResults!['page'] as String?;
    final pages = requested != null ? [requested] : project.listPageIds();
    if (pages.isEmpty) {
      stdout.writeln('没有找到意图文件。');
      stdout.writeln('预期位置：${FideProjectPaths.intents}/<page>.intent.yaml');
      return 0;
    }

    // 物料库是 token-ref 校验的唯一依据：属性是不是令牌引用由物料协议声明，
    // 校验器不认识任何属性名。库不在就明说跳过，不拿硬编码属性名冒充协议。
    //
    // 允许 `--blocks` 指向别处：模板项目（templates/*）本身不带物料库，
    // 它复用仓库根的官方 blocks/。没有这个开关，模板就永远走不到令牌校验，
    // 「校验通过」会变成一句空话。
    final blocksRoot = p.join(
      '${argResults!['blocks'] ?? root}',
      argResults!['blocks'] != null ? '' : FideProjectPaths.blocks,
    );
    final registry = FideBlockRegistry.load(blocksRoot);
    if (registry.specs.isEmpty) {
      stdout.writeln('提示：未找到物料库 $blocksRoot，本次跳过 token-ref 校验。');
      stdout.writeln('物料库缺失不等于合法：协议不在这里，无从判断哪个属性该填令牌。');
    }

    final validator = FideValidator.standard(blocks: registry);
    var hasError = false;

    for (final pageId in pages) {
      final result = project.readIntent(pageId);

      // 解析阶段的诊断。
      for (final d in result.diagnostics) {
        stdout.writeln('$pageId: $d');
        if (d.severity.blocks) hasError = true;
      }

      final intent = switch (result) {
        FideParseSuccess(:final intent) => intent,
        FideParseError() => null,
      };
      if (intent == null) continue;

      // 语义阶段的诊断。
      final diagnostics = validator.validate(intent.page);
      for (final d in diagnostics) {
        stdout.writeln('$pageId: $d');
        if (d.severity.blocks) hasError = true;
      }

      // 图片资源：内核不碰文件系统，这里把「文件在不在」注入进去。
      // 只报 warning（不折算成 hasError）：缺图不会让产物编不过。
      for (final d in checkImageAssets(
        page: intent.page,
        exists: (relative) => File(p.join(root, relative)).existsSync(),
      )) {
        stdout.writeln('$pageId: $d');
      }

      if (diagnostics.isEmpty) {
        stdout.writeln('$pageId: 通过（${intent.page.walk().length} 个节点）');
      }
    }

    return hasError ? 1 : 0;
  }
}

/// `blocks`：列出物料库里已注册的物料。
///
/// 这条命令是物料协议的体检：第三方把目录丢进 blocks/ 之后，用它确认
/// 自己的 spec 有没有被读进来。
class _BlocksCommand extends Command<int> {
  _BlocksCommand() {
    _addProjectOption(argParser);
  }

  @override
  String get name => 'blocks';

  @override
  String get description => '列出物料库中已加载的物料。';

  @override
  Future<int> run() async {
    final root = p.join(_projectRoot(argResults!), FideProjectPaths.blocks);
    final registry = FideBlockRegistry.load(root);

    if (registry.specs.isEmpty) {
      stdout.writeln('没有找到任何物料：$root');
      return 2;
    }

    stdout.writeln('已加载 ${registry.specs.length} 个物料：');
    for (final spec in registry.specs.values) {
      final kind = spec.isLeaf ? '叶子' : '容器';
      stdout.writeln('  ${spec.id}  ($kind, ${spec.widget} v${spec.version})');
      for (final prop in spec.props.values) {
        final required = prop.required ? ' 必填' : '';
        stdout.writeln(
          '    - ${prop.name}: ${prop.type.name}$required'
          ' [${prop.group.name}]',
        );
      }
    }

    // 顺带报一下令牌数量：物料能引用的 token-ref 全来自这张表。
    stdout.writeln();
    stdout.writeln(
      '设计令牌 ${FideTokens.all.length} 条，断点 '
      '${FideBreakpoints.all.length} 档：',
    );
    for (final bp in FideBreakpoints.all) {
      stdout.writeln('  ${bp.id}: ≥${bp.minWidth} → ${bp.cols} 列');
    }
    return 0;
  }
}

/// `build`：生成代码。端到端跑 validate → codegen → 写盘。
class _BuildCommand extends Command<int> {
  _BuildCommand() {
    _addProjectOption(argParser);
    argParser.addOption('page', help: '只生成某一页。');
    argParser.addFlag(
      'check',
      negatable: false,
      help: '只检查生成是否稳定，不写文件。',
    );
    argParser.addOption(
      'blocks',
      help: '物料库目录。省略则用 <project>/blocks。',
    );
  }

  @override
  String get name => 'build';

  @override
  String get description => '校验意图 → 生成代码 → 语法自检 → 落盘。';

  @override
  Future<int> run() async {
    final root = _projectRoot(argResults!);
    final project = FideProject.open(root);
    if (project == null) {
      stderr.writeln('不是有效的 Fide 项目：$root');
      return 2;
    }

    final requested = argResults!['page'] as String?;
    final pages = requested != null ? [requested] : project.listPageIds();
    if (pages.isEmpty) {
      stderr.writeln('没有找到意图文件。');
      return 2;
    }

    final blocksRoot = p.join(
      '${argResults!['blocks'] ?? root}',
      argResults!['blocks'] != null ? '' : FideProjectPaths.blocks,
    );
    final blocks = FideBlockRegistry.load(blocksRoot);
    final validator = FideValidator.standard(blocks: blocks);
    final codegen = FideCodegen(emitters: fideOfficialEmitters());
    final checkOnly = argResults!['check'] as bool;

    final generatedRoot = p.join(root, FideProjectPaths.generated);

    for (final pageId in pages) {
      final result = project.readIntent(pageId);
      final intent = switch (result) {
        FideParseSuccess(:final intent) => intent,
        FideParseError() => null,
      };
      if (intent == null) {
        for (final d in result.diagnostics) {
          stderr.writeln('$pageId: $d');
        }
        return 1;
      }

      final diagnostics = validator.validate(intent.page);
      final blocking = diagnostics.where((d) => d.severity.blocks).toList();
      for (final d in diagnostics) {
        stdout.writeln('$pageId: $d');
      }
      // 图片资源同样在这里查：与 validate 命令同一套判定，不各写一份。
      for (final d in checkImageAssets(
        page: intent.page,
        exists: (relative) => File(p.join(root, relative)).existsSync(),
      )) {
        stdout.writeln('$pageId: $d');
      }
      if (blocking.isNotEmpty) return 1;

      final delta = project.readDelta(pageId);
      final fragments = codegen.generate(intent, delta);
      final source = _renderGeneratedFile(pageId, fragments);
      final file = File(p.join(generatedRoot, '$pageId.page.dart'));

      // 写盘前语法体检：坏代码绝不进项目。--check 同样覆盖，CI 才能拦住回归。
      final syntaxIssues = FideAstWriter.checkSyntax(
        source,
        path: p.relative(file.path, from: root),
      );
      if (syntaxIssues.isNotEmpty) {
        for (final issue in syntaxIssues) {
          stderr.writeln('$pageId: $issue');
        }
        return 70;
      }

      if (checkOnly) {
        // 再生成一次并逐字节比对：同输入同输出是 codegen 的核心契约。
        final again = _renderGeneratedFile(
          pageId,
          codegen.generate(intent, delta),
        );
        if (source != again) {
          stderr.writeln('$pageId: 两次生成结果不一致。');
          return 70;
        }
      } else {
        await FideAstWriter.writeGeneratedFile(
          path: file.path,
          source: source,
        );
      }
      stdout.writeln(
        '${checkOnly ? '检查' : '生成'}完成：$pageId '
        '（${fragments.length} 档，${source.length} 字节）',
      );
    }

    if (!checkOnly) {
      stdout.writeln('产物目录：${p.relative(generatedRoot, from: root)}');
      stdout.writeln('产物是可删除重算的，IDE 只读 intent 与 delta。');
    }
    return 0;
  }
}

/// 把每档片段拼成一份完整 Dart 文件。
String _renderGeneratedFile(
  String pageId,
  List<FideGeneratedFragment> fragments,
) {
  final name = _className(pageId);
  final buffer = StringBuffer()
    ..writeln('// GENERATED BY FIDE. DO NOT EDIT.')
    ..writeln('// 修改 design/intents/$pageId.intent.yaml 或对应 delta 后重新生成。')
    ..writeln('// ignore_for_file: deprecated_member_use, prefer_const_constructors, prefer_const_literals_to_create_immutables')
    ..writeln("import 'package:flutter/material.dart';")
    ..writeln()
    ..writeln('class $name extends StatelessWidget {')
    ..writeln('  const $name({super.key});')
    ..writeln()
    ..writeln('  @override')
    ..writeln('  Widget build(BuildContext context) {')
    ..writeln('    return LayoutBuilder(builder: (context, constraints) {')
    ..writeln('      final width = constraints.maxWidth;');

  final ids = fragments.map((f) => f.nodeId.split('/').last).toList();
  final byId = {for (final f in fragments) f.nodeId.split('/').last: f.source};
  // 宽 → 窄判断，保证边界值落入更宽的档位。
  final ordered = ['large', 'expanded', 'medium', 'compact'];
  final thresholds = {
    'large': 1200.0,
    'expanded': 840.0,
    'medium': 600.0,
  };
  for (final id in ordered) {
    final source = byId[id];
    if (source == null) continue;
    final threshold = thresholds[id];
    if (threshold != null) {
      buffer.writeln(
        '      if (width >= ${threshold.toStringAsFixed(1)}) '
        'return _$id(context);',
      );
    } else {
      buffer.writeln('      return _$id(context);');
    }
  }
  buffer
    ..writeln('    });')
    ..writeln('  }')
    ..writeln('}');

  for (final id in ids) {
    final source = byId[id]!;
    final lines = source.split('\n');
    final indented = lines.isEmpty
        ? ''
        : '    ${lines.first}\n${lines.skip(1).map((line) => line.isEmpty ? '' : '    $line').join('\n')}';
    buffer
      ..writeln()
      ..writeln('Widget _$id(BuildContext context) {')
      ..writeln('    return $indented;')
      ..writeln('}');
  }
  return buffer.toString();
}

String _className(String pageId) => pageId
    .split(RegExp(r'[^A-Za-z0-9]+'))
    .where((s) => s.isNotEmpty)
    .map((s) => s[0].toUpperCase() + s.substring(1))
    .join();
