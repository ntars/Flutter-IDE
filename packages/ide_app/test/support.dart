import 'dart:io';

/// 从任意 cwd 解析仓库根：测试从包目录或工作区根目录启动时都适用。
String fideWorkspaceRoot() {
  var cursor = Directory.current.absolute.path;
  while (true) {
    if (Directory('$cursor/templates/starter_app').existsSync() &&
        Directory('$cursor/blocks').existsSync()) {
      return cursor;
    }
    final parent = Directory(cursor).parent.path;
    if (parent == cursor) break;
    cursor = parent;
  }
  throw StateError('找不到 Fide 工作区根（当前目录：$cursor）');
}
