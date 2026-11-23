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
  // 应用包内没有仓库目录结构；启动时找用户目录中的示例项目，找不到再让用户从工具条打开。
  final root = _launchProjectRoot(args);
  runApp(FideApp(projectRoot: root.isEmpty ? null : root));
}

/// 从环境变量或启动参数里取项目根；打包后的 app 不应落到容器内默认目录。
String _launchProjectRoot(List<String> args) {
  if (args.isNotEmpty) return args.first;
  const fromEnv = String.fromEnvironment('FIDE_PROJECT_ROOT');
  if (fromEnv.isNotEmpty) return fromEnv;
  final detected = _defaultProjectRoot();
  if (_isUsableProject(detected)) return detected;
  if (args.isNotEmpty) return args.first;
  return '';
}

bool _isUsableProject(String root) {
  try {
    if (!Directory('$root/design/intents').existsSync()) return false;
    return File('$root/design/intents/home.intent.yaml').existsSync() ||
        File('$root/design/intents/main.intent.yaml').existsSync();
  } on FileSystemException {
    return false;
  }
}
