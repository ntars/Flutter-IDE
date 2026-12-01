// CLI 端到端 golden 测试（CLI-01）。
//
// 验证 fide.dart CLI 入口的三条命令在真实项目上行为正确：
// - `validate` — 校验意图大纲，按诊断严重度决定退出码（0=通过, 1=有 error, 2=项目打不开）
// - `blocks` — 列出物料库里已注册的物料，附带设计令牌和断点信息
// - `build` — 端到端跑 validate → codegen → 语法自检 → 写盘（--check 只检查不写文件）

import 'dart:io';

import 'package:fide_design/fide_design.dart';
import 'package:fide_material_sdk/fide_material_sdk.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

/// 仓库根：从当前目录向上找含 `VERSION` 与 `packages/cli/bin/fide.dart` 的目录。
///
/// 不能直接用 `Directory.current`：手册 §3.2 的门禁要求在包目录里跑
/// `dart test`，此时 cwd 是 `packages/cli`，用它拼出来的
/// `packages/cli/templates/starter_app` 根本不存在（历史失败即此）。
String _repoRoot() {
  var dir = Directory.current.absolute;
  while (true) {
    final hasVersion = File(p.join(dir.path, 'VERSION')).existsSync();
    final hasCli = File(
      p.join(dir.path, 'packages', 'cli', 'bin', 'fide.dart'),
    ).existsSync();
    if (hasVersion && hasCli) return dir.path;
    final parent = dir.parent;
    if (parent.path == dir.path) {
      throw StateError('找不到仓库根（向上直到 ${dir.path} 仍无 VERSION）。');
    }
    dir = parent;
  }
}

/// 从仓库根模板目录复制 starter_app 到临时目录，返回临时路径。
String _copyStarterApp() {
  final source = Directory(
    p.join(_repoRoot(), 'templates', 'starter_app'),
  );
  final temp = Directory.systemTemp.createTempSync('fide-cli-golden-');

  for (final entity in source.listSync(recursive: true)) {
    final target = p.join(
      temp.path,
      entity.path.substring(source.path.length + 1),
    );
    if (entity is Directory) {
      Directory(target).createSync(recursive: true);
    } else if (entity is File) {
      File(target).parent.createSync(recursive: true);
      File(target).writeAsBytesSync(entity.readAsBytesSync());
    }
  }

  return temp.path;
}

void main() {
  group('CLI 端到端 golden 用例（CLI-01）', () {
    test(
      'validate 对合法项目返回退出码 0，对有 error 的项目返回 1',
      () {
        final root = _copyStarterApp();
        addTearDown(() => Directory(root).deleteSync(recursive: true));

        // 合法项目：退出码应为 0
        final validateResult = Process.runSync(
          'dart',
          [
            'run',
            p.join(_repoRoot(), 'packages', 'cli', 'bin', 'fide.dart'),
            'validate',
            '--project',
            root,
          ],
        );

        expect(
          validateResult.exitCode,
          0,
          reason: '合法项目应通过校验（exit code 0）',
        );

        // 故意制造一个错误：在意图文件中添加非法 foldTo 值
        final intentFile = p.join(root, 'design', 'intents', 'home.intent.yaml');
        final originalContent = File(intentFile).readAsStringSync();

        try {
          // 写入非法 foldTo: 'invalid_fold'（校验器应拒绝）
          File(intentFile).writeAsStringSync('''version: 1

page:
  id: home
  route: /
  priority: 1
  role: landing

  sections:
    - id: hero
      kind: container
      foldTo: invalid_fold
      layout: { dir: column, gap: 16 }
      children:
        - id: hero.title
          kind: leaf
          widget: ntars.text
          foldTo: none
          props: { value: 标题, style: display/medium }
''');

          final badResult = Process.runSync(
            'dart',
            [
              'run',
              p.join(_repoRoot(), 'packages', 'cli', 'bin', 'fide.dart'),
              'validate',
              '--project',
              root,
            ],
          );

          expect(
            badResult.exitCode,
            1,
            reason: '有 error 的项目应返回 exit code 1',
          );

          expect(
            badResult.stdout.toString(),
            contains('foldTo'),
            reason: '诊断信息应包含 foldTo 字段名',
          );
        } finally {
          // 恢复原始文件
          File(intentFile).writeAsStringSync(originalContent);
        }
      },
    );

    test('blocks 对没有物料库的项目返回退出码 2', () {
      final root = _copyStarterApp();
      addTearDown(() => Directory(root).deleteSync(recursive: true));

      final blocksResult = Process.runSync(
        'dart',
        [
          'run',
          p.join(_repoRoot(), 'packages', 'cli', 'bin', 'fide.dart'),
          'blocks',
          '--project',
          root,
        ],
      );

      expect(
        blocksResult.exitCode,
        2,
        reason: '没有物料库应返回 exit code 2',
      );

      expect(
        blocksResult.stdout.toString(),
        contains('没有找到任何物料'),
        reason: '应输出"没有找到任何物料"',
      );

      // 验证 FideBlockRegistry.load() 对空目录返回空注册表
      final blocksRoot = p.join(root, 'blocks');
      final registry = FideBlockRegistry.load(blocksRoot);

      expect(
        registry.specs.isEmpty,
        isTrue,
        reason: '没有 blocks/ 目录时注册表应为空',
      );

      // 验证 FideTokens.all 和 FideBreakpoints.all 非空（来自 fide_design）
      expect(FideTokens.all.isNotEmpty, isTrue);
      expect(FideBreakpoints.all.isNotEmpty, isTrue);

      for (final bp in FideBreakpoints.all) {
        expect(bp.minWidth >= 0, isTrue);
        expect(bp.cols > 0, isTrue);
      }
    });

    test(
      'build --check 对合法项目通过，--check 模式验证确定性',
      () {
        final root = _copyStarterApp();
        addTearDown(() => Directory(root).deleteSync(recursive: true));

        // 先运行一次 build（写盘）
        final buildResult = Process.runSync(
          'dart',
          [
            'run',
            p.join(_repoRoot(), 'packages', 'cli', 'bin', 'fide.dart'),
            'build',
            '--project',
            root,
          ],
        );

        expect(
          buildResult.exitCode,
          0,
          reason: '合法项目应生成成功（exit code 0）',
        );

        // 验证生成的文件存在且包含预期内容
        final generatedFile = p.join(
          root,
          'lib',
          'generated',
          'home.page.dart',
        );
        expect(
          File(generatedFile).existsSync(),
          isTrue,
          reason: '应生成 home.page.dart',
        );

        final generatedContent = File(generatedFile).readAsStringSync();
        expect(
          generatedContent,
          contains('class Home extends StatelessWidget'),
          reason: '应生成 Home 类',
        );
        expect(
          generatedContent,
          contains('LayoutBuilder'),
          reason: '应使用 LayoutBuilder 进行断点处理',
        );

        // --check 模式：只检查生成是否稳定，不写文件
        final checkResult = Process.runSync(
          'dart',
          [
            'run',
            p.join(_repoRoot(), 'packages', 'cli', 'bin', 'fide.dart'),
            'build',
            '--project',
            root,
            '--check',
          ],
        );

        expect(
          checkResult.exitCode,
          0,
          reason: '--check 模式应通过（exit code 0）',
        );

        expect(
          checkResult.stdout.toString(),
          contains('检查完成'),
          reason: '应输出"检查完成"',
        );

        // 验证两次生成结果一致（确定性）：--check 内部会重新生成并逐字节比对
        expect(
          checkResult.exitCode,
          0,
          reason: '同输入同输出是 codegen 的核心契约',
        );
      },
    );

    test(
      'build 对非法项目返回退出码 1，不写文件',
      () {
        final root = _copyStarterApp();
        addTearDown(() => Directory(root).deleteSync(recursive: true));

        // 故意制造一个错误：在意图文件中添加非法 foldTo 值
        final intentFile = p.join(root, 'design', 'intents', 'home.intent.yaml');
        final originalContent = File(intentFile).readAsStringSync();

        try {
          // 写入非法 foldTo: 'invalid_fold'（校验器应拒绝）
          File(intentFile).writeAsStringSync('''version: 1

page:
  id: home
  route: /
  priority: 1
  role: landing

  sections:
    - id: hero
      kind: container
      foldTo: invalid_fold
      layout: { dir: column, gap: 16 }
      children:
        - id: hero.title
          kind: leaf
          widget: ntars.text
          foldTo: none
          props: { value: 标题, style: display/medium }
''');

          final buildResult = Process.runSync(
            'dart',
            [
              'run',
              p.join(_repoRoot(), 'packages', 'cli', 'bin', 'fide.dart'),
              'build',
              '--project',
              root,
            ],
          );

          expect(
            buildResult.exitCode,
            1,
            reason: '有 error 的项目应返回 exit code 1',
          );

          expect(
            buildResult.stderr.toString(),
            contains('foldTo'),
            reason: '诊断信息应包含 foldTo 字段名',
          );

          // 验证生成的文件未被覆盖（保持原始内容）
          final generatedFile = p.join(
            root,
            'lib',
            'generated',
            'home.page.dart',
          );

          if (File(generatedFile).existsSync()) {
            final originalGenerated = File(
              p.join(_repoRoot(), 'templates', 'starter_app', 'lib', 'generated', 'home.page.dart'),
            ).readAsStringSync();

            expect(
              File(generatedFile).readAsStringSync(),
              originalGenerated,
              reason: '非法项目不应覆盖已存在的生成文件',
            );
          }
        } finally {
          // 恢复原始文件
          File(intentFile).writeAsStringSync(originalContent);
        }
      },
    );

    test(
      'validate 对不存在的项目返回退出码 2',
      () {
        final temp = Directory.systemTemp.createTempSync('fide-no-project-');
        addTearDown(() => temp.deleteSync(recursive: true));

        final validateResult = Process.runSync(
          'dart',
          [
            'run',
            p.join(_repoRoot(), 'packages', 'cli', 'bin', 'fide.dart'),
            'validate',
            '--project',
            temp.path,
          ],
        );

        expect(
          validateResult.exitCode,
          2,
          reason: '不是有效的 Fide 项目应返回 exit code 2',
        );

        expect(
          validateResult.stderr.toString(),
          contains('不是有效的 Fide 项目'),
          reason: '错误信息应说明缺少 pubspec.yaml',
        );
      },
    );

    test(
      'blocks 对没有物料库的项目返回退出码 2（重复验证）',
      () {
        final root = _copyStarterApp();
        addTearDown(() => Directory(root).deleteSync(recursive: true));

        // 删除 blocks/ 目录（如果存在）
        final blocksDir = p.join(root, 'blocks');
        if (Directory(blocksDir).existsSync()) {
          Directory(blocksDir).deleteSync(recursive: true);
        }

        final blocksResult = Process.runSync(
          'dart',
          [
            'run',
            p.join(_repoRoot(), 'packages', 'cli', 'bin', 'fide.dart'),
            'blocks',
            '--project',
            root,
          ],
        );

        expect(
          blocksResult.exitCode,
          2,
          reason: '没有物料库应返回 exit code 2',
        );

        expect(
          blocksResult.stdout.toString(),
          contains('没有找到任何物料'),
          reason: '应输出"没有找到任何物料"',
        );
      },
    );
  });

  group('图片资源检查（§6.11.1 代价 3）', () {
    /// 把 starter_app 的首页换成只含一个 Image 节点，路径由调用方给。
    String projectWithImage(String path) {
      final root = _copyStarterApp();
      final intentFile = p.join(root, 'design', 'intents', 'home.intent.yaml');
      File(intentFile).writeAsStringSync('''version: 1

page:
  id: home
  route: /
  priority: 1
  role: landing

  sections:
    - id: hero
      kind: container
      foldTo: none
      layout: { dir: column, gap: 16 }
      children:
        - id: hero.hero
          kind: leaf
          widget: ntars.image
          foldTo: none
          props: { path: $path, fit: cover }
''');
      return root;
    }

    test('缺图报 warning 但退出码仍是 0', () {
      final root = projectWithImage('assets/missing.png');
      addTearDown(() => Directory(root).deleteSync(recursive: true));

      final result = Process.runSync(
        'dart',
        [
          'run',
          p.join(_repoRoot(), 'packages', 'cli', 'bin', 'fide.dart'),
          'validate',
          '--blocks',
          p.join(_repoRoot(), 'blocks'),
          '--project',
          root,
        ],
      );

      expect(result.exitCode, 0, reason: 'warning 不阻断：${result.stdout}');
      expect(result.stdout.toString(), contains('图片资源不存在：assets/missing.png'));
      expect(result.stdout.toString(), contains('image-asset-exists'));
    });

    test('文件真的存在时不再报', () {
      final root = projectWithImage('assets/present.png');
      addTearDown(() => Directory(root).deleteSync(recursive: true));
      File(p.join(root, 'assets', 'present.png'))
        ..parent.createSync(recursive: true)
        ..writeAsBytesSync(const [0x89, 0x50, 0x4E, 0x47]);

      final result = Process.runSync(
        'dart',
        [
          'run',
          p.join(_repoRoot(), 'packages', 'cli', 'bin', 'fide.dart'),
          'validate',
          '--blocks',
          p.join(_repoRoot(), 'blocks'),
          '--project',
          root,
        ],
      );

      expect(
        result.stdout.toString().contains('图片资源不存在'),
        isFalse,
        reason: '文件存在时不该报警：${result.stdout}',
      );
    });
  });
}
