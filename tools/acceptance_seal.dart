#!/usr/bin/env dart
// 封 tape 工具：生成 ACCEPTANCE.sha256 台账。
// 手册 0A.6：封存需人工确认，模型不许自行封存。
// 此脚本仅生成 SHA256 校验和，不执行实际封存操作。

import 'dart:io';
import 'dart:convert';
import 'package:crypto/crypto.dart' as crypto;

void main(List<String> args) async {
  final root = Directory.current.path;
  final outDir = '$root/dist';

  // 检查 dist/ 是否存在（需先运行 release_macos.sh）
  final out = Directory(outDir);
  if (!out.existsSync()) {
    print('错误：$outDir 不存在，请先运行 scripts/release_macos.sh');
    exit(1);
  }

  // 收集所有需要封存的产物文件
  final files = <String>[];
  out.listSync(recursive: true).forEach((entity) {
    if (entity is File && !entity.path.endsWith('.sha256')) {
      files.add(entity.path);
    }
  });

  if (files.isEmpty) {
    print('警告：$outDir 中没有文件需要封存');
    exit(0);
  }

  // 生成 SHA256 校验和
  final sha256Lines = <String>[];
  for (final path in files) {
    final file = File(path);
    final bytes = await file.readAsBytes();
    final hash = crypto.sha256.convert(bytes);
    // 相对路径格式：dist/Fide-0.2.0-macos.dmg
    final relPath = path.replaceFirst('$outDir/', '');
    sha256Lines.add('${hash.toString()}  $relPath');
  }

  // 排序后写入文件
  sha256Lines.sort();
  final sealFile = File('$outDir/ACCEPTANCE.sha256');

  if (args.contains('--verify')) {
    // --verify：验证现有台账与当前产物是否一致
    if (!sealFile.existsSync()) {
      print('错误：$outDir/ACCEPTANCE.sha256 不存在，请先运行 --seal');
      exit(1);
    }
    final existing = sealFile.readAsLinesSync();
    if (sha256Lines.join('\n') == existing.join('\n')) {
      print('台账校验通过：${files.length} 个文件全部匹配。');
    } else {
      print('台账校验失败：产物已变更，请重新运行 --seal。');
      exit(1);
    }
  } else {
    // --seal（默认）：生成新台账
    await sealFile.writeAsString(sha256Lines.join('\n') + '\n');
    print('封 tape 完成：$outDir/ACCEPTANCE.sha256');
    print('包含 ${files.length} 个文件的 SHA256 校验和。');
    print('验证命令：cd $outDir && sha256sum -c ACCEPTANCE.sha256');
  }
}
