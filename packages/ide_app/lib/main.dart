// Fide 桌面端入口。启动先读项目，再开窗；VM 连接失败不影响界面。
import 'dart:io';

import 'app/fide_app.dart';
import 'app/ui.dart';

/// 从 cwd 向上找包含 design/intents 的工作区根，兼容从仓库根或包目录启动。
String _defaultProjectRoot() {
  var cursor = Directory.current.absolute.path;
  while (true) {
    final candidate = Directory('$cursor/templates/starter_app');
    if (candidate.existsSync()) return candidate.path;
    final parent = Directory(cursor).parent.path;
    if (parent == cursor) break;
    cursor = parent;
  }
  return Directory.current.path;
}

void main(List<String> args) {
  WidgetsFlutterBinding.ensureInitialized();
  final root = args.isEmpty ? _defaultProjectRoot() : args.first;
  runApp(FideApp(projectRoot: root));
}
