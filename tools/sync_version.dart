/// 版本单一源同步工具。
///
/// 读取根 `VERSION` 文件，将版本号注入所有子包 pubspec.yaml。
/// 用法：
///   dart run tools/sync_version.dart              # 同步所有 pubspec
///   dart run tools/sync_version.dart --check       # 只检查一致性，不修改
///
/// 规则：R-FID-08 — 版本号四处一致，改根 VERSION 同步四个 pubspec。
/// 实测有 6 处（4 个包 + design + templates/starter_app），全部由脚本管理。

library;

import 'dart:io';

const _versionFile = 'VERSION';
const _pubspecPaths = [
  'packages/cli/pubspec.yaml',
  'packages/ide_app/pubspec.yaml',
  'packages/ide_core/pubspec.yaml',
  'packages/material_sdk/pubspec.yaml',
  'design/pubspec.yaml',
  'templates/starter_app/pubspec.yaml',
  'templates/admin_dashboard/pubspec.yaml',
];

/// 匹配 pubspec.yaml 中的 version 行（支持带引号或不带）
bool _isVersionLine(String line) =>
    RegExp(r'^version:\s*[0-9]+\.[0-9]+\.[0-9]+').hasMatch(line);

String? _extractVersion(String line) {
  final m = RegExp(r'version:\s*"?([0-9]+\.[0-9]+\.[0-9]+)"?').firstMatch(line);
  return m?.group(1);
}

String _replaceVersion(String line, String newVersion) {
  return line.replaceAllMapped(
    RegExp(r'(version:\s*)([0-9]+\.[0-9]+\.[0-9]+)'),
    (match) => '${match.group(1)}$newVersion',
  );
}

void main(List<String> args) {
  final checkOnly = args.contains('--check');

  // 读取根 VERSION
  final versionFile = File(_versionFile);
  if (!versionFile.existsSync()) {
    stderr.writeln('错误：未找到 $_versionFile');
    exit(1);
  }

  final version = versionFile.readAsStringSync().trim();
  if (version.isEmpty) {
    stderr.writeln('错误：$_versionFile 为空');
    exit(1);
  }

  stderr.writeln('版本：$version');

  if (checkOnly) {
    // --check 模式：只检查一致性
    var allMatch = true;
    final mismatches = <String>[];

    for (final path in _pubspecPaths) {
      final file = File(path);
      if (!file.existsSync()) {
        stderr.writeln('警告：$path 不存在');
        allMatch = false;
        continue;
      }

      final content = file.readAsStringSync();
      final lines = content.split('\n');

      String? foundVersion;
      for (final line in lines) {
        if (_isVersionLine(line)) {
          foundVersion = _extractVersion(line);
          break;
        }
      }

      if (foundVersion == null) {
        stderr.writeln('警告：$path 未找到 version 字段');
        allMatch = false;
        continue;
      }

      if (foundVersion != version) {
        stderr.writeln('不一致：$path 版本 $foundVersion ≠ $_versionFile($version)');
        mismatches.add('$path: $foundVersion');
        allMatch = false;
      } else {
        stderr.writeln('一致：$path → $version');
      }
    }

    if (allMatch) {
      stderr.writeln('版本一致性检查通过：所有 ${_pubspecPaths.length} 处版本均为 $version');
      exit(0);
    } else {
      stderr.writeln('版本不一致，共 ${mismatches.length} 处不匹配：');
      for (final m in mismatches) {
        stderr.writeln('  $m');
      }
      exit(1);
    }
  } else {
    // 同步模式：写入所有 pubspec
    for (final path in _pubspecPaths) {
      final file = File(path);
      if (!file.existsSync()) {
        stderr.writeln('跳过：$path 不存在');
        continue;
      }

      final content = file.readAsStringSync();
      final lines = content.split('\n');
      var modified = false;

      final updatedLines = lines.map((line) {
        if (_isVersionLine(line)) {
          modified = true;
          return _replaceVersion(line, version);
        }
        return line;
      }).toList();

      if (!modified) {
        stderr.writeln('跳过：$path 无 version 字段');
        continue;
      }

      file.writeAsStringSync(updatedLines.join('\n'));
      stderr.writeln('已更新：$path → $version');
    }

    // 验证同步结果：重新读取所有 pubspec 检查版本
    var allMatch = true;
    for (final path in _pubspecPaths) {
      final file = File(path);
      if (!file.existsSync()) continue;

      final content = file.readAsStringSync();
      final lines = content.split('\n');

      String? foundVersion;
      for (final line in lines) {
        if (_isVersionLine(line)) {
          foundVersion = _extractVersion(line);
          break;
        }
      }

      if (foundVersion == null || foundVersion != version) {
        allMatch = false;
        break;
      }
    }

    if (allMatch) {
      stderr.writeln('\n版本同步完成：所有 ${_pubspecPaths.length} 处 pubspec 已统一为 $version');
      exit(0);
    } else {
      stderr.writeln('\n错误：同步后部分 pubspec 版本不一致');
      exit(1);
    }
  }
}
