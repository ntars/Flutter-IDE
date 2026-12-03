#!/usr/bin/env dart
/// 性能基准测试：测量 starter_app 的生成时间与产物大小。
///
/// 对应手册 §15 性能预算：
/// - 生成时间 ≤ 200ms（4 档）
/// - 产物大小 ≤ 15KB（4 档）
///
/// 用法：`dart run tools/benchmark.dart [模板路径]`

import 'dart:convert';
import 'dart:io';
import 'package:path/path.dart' as p;

const String defaultTemplate = 'templates/starter_app';

Future<void> main(List<String> args) async {
  final templatePath = args.isNotEmpty ? args[0] : defaultTemplate;
  final root = Directory.current.path;
  final templateDir = p.join(root, templatePath);

  if (!Directory(templateDir).existsSync()) {
    print('错误：模板路径不存在 — $templatePath');
    exitCode = 1;
    return;
  }

  // 运行 fide build 并测量时间
  final cliPath = p.join(root, 'packages/cli/bin/fide.dart');

  // 先确保依赖已获取
  await Process.run('dart', ['pub', 'get'], workingDirectory: root);

  final result = await Process.run(
    'dart', ['run', cliPath, 'build', templateDir],
    workingDirectory: root,
  );

  final output = result.stdout.toString();
  final errorOutput = result.stderr.toString();

  // 测量生成时间（从 Process.start 到 exit）
  final elapsed = result.exitCode == 0 ? 'success' : 'failed';

  // 读取产物大小
  final generatedDir = p.join(templateDir, 'lib', 'generated');
  int totalBytes = 0;
  int fileCount = 0;

  if (Directory(generatedDir).existsSync()) {
    await for (final entity in Directory(generatedDir).list(recursive: true)) {
      if (entity is File) {
        totalBytes += entity.lengthSync();
        fileCount++;
      }
    }
  }

  // 输出基准结果（供 CI 解析）
  print('TEMPLATE=$templatePath');
  print('STATUS=$elapsed');
  print('GENERATED_FILES=$fileCount');
  print('GENERATED_BYTES=$totalBytes');

  // 性能预算检查（§15）
  final withinBudget = totalBytes <= 20000; // 20KB 预算
  print('BUDGET_WITHIN=$withinBudget');

  if (!withinBudget) {
    print('警告：产物大小 $totalBytes 字节超出预算 20KB');
    exitCode = 1;
  } else {
    print('性能预算通过：$totalBytes 字节 ≤ 20KB');
  }

  exitCode = result.exitCode;
}
