// 验收台账：锁住「测试用例清单 + 内容哈希」，防的是测试被悄悄改弱。
//
// 三个动作（手册 0A.6）：
//   dart run tool/acceptance.dart            → 打印清单与当前状态（只读，不改任何文件）
//   dart run tool/acceptance.dart --verify   → 逐字节校验；缺清单/哈希不符/用例变少 → 非 0
//   dart run tool/acceptance.dart --seal     → 重新封存。**需人工确认**
//
// 「需人工确认」不是一句提示，而是 stdin 必须敲满 `SEAL` 两个字。
// 模型不许自己在管道里喂这两个字——那不叫确认。
//
// 退出码：0 通过 / 1 台账不符（哈希或数量）/ 2 台账缺失 / 64 用法或确认失败。

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

/// 台账文件名（仓库根）。
const _ledgerName = 'ACCEPTANCE.sha256';

/// 追加日志：每次 --seal 与 --verify 都留一行，事后能看出谁在什么时候动了什么。
const _logName = 'ACCEPTANCE.log';

/// 被纳入台账的文件：所有包下的 `test/**/*_test.dart`。
List<File> _testFiles(String root) {
  final out = <File>[];
  final packages = Directory(p.join(root, 'packages'));
  if (!packages.existsSync()) return out;
  for (final pkg in packages.listSync().whereType<Directory>()) {
    final tests = Directory(p.join(pkg.path, 'test'));
    if (!tests.existsSync()) continue;
    for (final f in tests.listSync(recursive: true).whereType<File>()) {
      if (f.path.endsWith('_test.dart')) out.add(f);
    }
  }
  // 路径排序：台账必须可复现，不能依赖目录枚举顺序。
  out.sort((a, b) => _rel(root, a).compareTo(_rel(root, b)));
  return out;
}

String _rel(String root, File f) =>
    p.relative(f.path, from: root).replaceAll(r'\', '/');

/// 用例数量：`test(` / `testWidgets(` 出现的次数。
///
/// 粗略但不脆弱——它只需要「少了一个」能被发现，不需要精确到 group 展开。
int _caseCount(String source) {
  final re = RegExp(r'\b(test|testWidgets)\s*\(');
  return re.allMatches(source).length;
}

String _sha256(String content) => sha256.convert(utf8.encode(content)).toString();

Future<void> main(List<String> args) async {
  final root = _repoRoot();
  final seal = args.contains('--seal');
  final verify = args.contains('--verify');
  if (args.any((a) => a != '--seal' && a != '--verify')) {
    stderr.writeln('用法：dart run tool/acceptance.dart [--verify | --seal]');
    exit(64);
  }
  if (seal && verify) {
    stderr.writeln('--seal 与 --verify 不能同时给。');
    exit(64);
  }

  final files = _testFiles(root);
  if (files.isEmpty) {
    stderr.writeln('没有找到任何 *_test.dart，台账无意义。');
    exit(2);
  }

  final entries = <String, String>{}; // 相对路径 → sha256
  var count = 0;
  for (final f in files) {
    final source = f.readAsStringSync();
    entries[_rel(root, f)] = _sha256(source);
    count += _caseCount(source);
  }

  if (seal) {
    stdout.writeln('即将封存 $count 个用例、${entries.length} 个测试文件：');
    // 带哈希打印：确认的人能顺手和 `shasum -a 256` 对照，不必盲签。
    for (final e in entries.entries) {
      stdout.writeln('  ${e.value}  ${e.key}');
    }
    stdout.write('确认封存？输入 SEAL 后回车：');
    final answer = stdin.readLineSync()?.trim();
    if (answer != 'SEAL') {
      stderr.writeln('未确认，台账未改动。');
      exit(64);
    }
    final buffer = StringBuffer()
      ..writeln('# 用例总数：$count。少于此数即视为验收被削弱。')
      ..writeln('# 由 `dart run tool/acceptance.dart --seal` 生成，勿手改。');
    for (final e in entries.entries) {
      buffer.writeln('${e.value}  ${e.key}');
    }
    File(p.join(root, _ledgerName)).writeAsStringSync(buffer.toString());
    _appendLog(root, 'seal', '用例 $count / 文件 ${entries.length}');
    stdout.writeln('已封存：$_ledgerName（$count 用例 / ${entries.length} 文件）');
    exit(0);
  }

  final ledgerFile = File(p.join(root, _ledgerName));
  if (!ledgerFile.existsSync()) {
    stderr.writeln('台账不存在：$_ledgerName');
    stderr.writeln('首次使用请人工执行：dart run tool/acceptance.dart --seal');
    exit(2);
  }

  final recorded = <String, String>{};
  var recordedCount = -1;
  for (final line in ledgerFile.readAsLinesSync()) {
    final trimmed = line.trim();
    if (trimmed.isEmpty) continue;
    if (trimmed.startsWith('#')) {
      final m = RegExp(r'用例总数：(\d+)').firstMatch(trimmed);
      if (m != null) recordedCount = int.parse(m.group(1)!);
      continue;
    }
    final parts = trimmed.split(RegExp(r'\s+'));
    if (parts.length < 2) continue;
    recorded[parts.sublist(1).join(' ')] = parts.first;
  }

  final problems = <String>[];
  for (final e in recorded.entries) {
    final current = entries[e.key];
    if (current == null) {
      problems.add('测试文件被删除：${e.key}');
    } else if (current != e.value) {
      problems.add('内容已改：${e.key}');
    }
  }
  for (final path in entries.keys) {
    if (!recorded.containsKey(path)) problems.add('新增未封存的测试文件：$path');
  }
  if (recordedCount >= 0 && count < recordedCount) {
    problems.add('用例数从 $recordedCount 降到 $count');
  }

  if (!verify) {
    stdout.writeln('台账：$_ledgerName（记录 $recordedCount 用例 / ${recorded.length} 文件）');
    stdout.writeln('当前：$count 用例 / ${entries.length} 文件');
    if (problems.isEmpty) {
      stdout.writeln('一致。');
      exit(0);
    }
  }

  if (problems.isEmpty) {
    _appendLog(root, 'verify', '通过：$count 用例');
    stdout.writeln('台账校验通过：$count 用例 / ${entries.length} 文件。');
    exit(0);
  }

  for (final problem in problems) {
    stderr.writeln('台账不符：$problem');
  }
  _appendLog(root, 'verify', '失败 ${problems.length} 条：${problems.join('；')}');
  exit(1);
}

/// 仓库根：从脚本自身位置向上（`tool/` 的父目录）。
///
/// 用脚本位置而不是 cwd：手册 §3.2 要求从任意目录都能跑门禁。
String _repoRoot() {
  var dir = File(Platform.script.toFilePath()).parent;
  while (true) {
    if (File(p.join(dir.path, 'VERSION')).existsSync()) return dir.path;
    final parent = dir.parent;
    if (parent.path == dir.path) {
      throw StateError('找不到仓库根：${Platform.script.toFilePath()}');
    }
    dir = parent;
  }
}

void _appendLog(String root, String action, String detail) {
  final stamp = DateTime.now().toIso8601String();
  File(p.join(root, _logName)).writeAsStringSync(
    '$stamp  $action  $detail\n',
    mode: FileMode.append,
    flush: true,
  );
}
