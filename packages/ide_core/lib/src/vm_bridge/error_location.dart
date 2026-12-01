/// 控制台里的错误位置：从一行输出里认出「哪个文件、第几行」，好让点击跳转。
///
/// 这一层保持纯字符串处理，不碰 UI 也不碰文件系统：它只有两个输入
/// （一行文本 + 可选的包映射）和两个输出（找到了 / 没找到）。
///
/// ### 两种必须都认的形态（手册 §6.12）
///
/// ```text
/// #0      main (file:///Users/x/app/lib/main.dart:12:3)
/// Exception: package:fide_app/pages/home.dart:88:9
/// ```
///
/// 只认 `file://` 是常见的漏法：Dart 栈帧里 `package:` 形态更常见，
/// 而它必须查 `.dart_tool/package_config.json` 才知道 `fide_app` 落在哪个目录。
library;

import 'dart:convert';

/// 一个可跳转的错误位置。
final class FideErrorLocation {
  const FideErrorLocation({
    required this.uri,
    required this.path,
    required this.line,
    required this.column,
  });

  /// 原始串（`file:///...` 或 `package:...`），用于在控制台里原样显示。
  final String uri;

  /// 可供编辑器打开的路径。
  ///
  /// `file://` 形态是绝对路径；`package:` 形态在能解析时是绝对路径，
  /// 解析不了就保留 `package:` 原样——**保留原样比猜一个路径诚实**，
  /// 打开会失败并报「文件不存在」，而不是跳到某个同名文件上。
  final String path;

  /// 行号，从 1 开始。
  final int line;

  /// 列号，从 1 开始。栈帧不给列号时为 1。
  final int column;

  @override
  String toString() => '$path:$line:$column';

  /// 一行文本里的第一个错误位置；没有则 `null`。
  ///
  /// [packages] 用于把 `package:` 解析成绝对路径。不给就保留原样。
  static FideErrorLocation? parse(
    String text, {
    FidePackageMap? packages,
  }) {
    final match = _pattern.firstMatch(text);
    if (match == null) return null;

    final uri = match.group(1)!;
    final line = int.tryParse(match.group(2) ?? '') ?? 1;
    final column = int.tryParse(match.group(3) ?? '') ?? 1;

    if (uri.startsWith('file://')) {
      String path;
      try {
        path = Uri.parse(uri).toFilePath();
      } on Object {
        // 非法百分号转义之类：退回截取法，保证不抛异常。
        path = uri.substring('file://'.length);
      }
      return FideErrorLocation(
        uri: uri,
        path: path,
        line: line,
        column: column,
      );
    }

    return FideErrorLocation(
      uri: uri,
      path: packages?.resolve(uri) ?? uri,
      line: line,
      column: column,
    );
  }

  /// 三种形态按顺序匹配：
  ///
  /// 1. `file://…​.dart` —— 栈帧；
  /// 2. `package:…​.dart` —— 栈帧里的包内路径；
  /// 3. `lib/x.dart` / `/abs/x.dart` —— analyzer 与 `flutter run` 的裸路径输出。
  ///
  /// 只认 `.dart` 结尾：不把日志里的 `http://x:8080/api` 当成源码位置。
  static final RegExp _pattern = RegExp(
    r'((?:file://|package:)[^\s()\[\]"]+?\.dart|[A-Za-z0-9_./\-]+\.dart)'
    r'(?::(\d+))?(?::(\d+))?',
  );
}

/// `.dart_tool/package_config.json` 的包名 → 目录映射。
///
/// 只做一件事：把 `package:<name>/<rest>` 变成 `<root>/<packageUri>/<rest>`。
/// 不缓存、不监听磁盘——调用方在需要时构造一次即可。
final class FidePackageMap {
  const FidePackageMap(this._roots);

  final Map<String, String> _roots;

  /// 从 package_config.json 的原文解析。[configDirectory] 是它所在目录，
  /// 用来把相对 `rootUri` 折成绝对路径。
  static FidePackageMap parse(
    String jsonSource, {
    required String configDirectory,
  }) {
    final roots = <String, String>{};
    final Object? decoded;
    try {
      decoded = jsonDecode(jsonSource);
    } on FormatException {
      // 写坏的 package_config 不阻断跳转：退回「保留 package: 原样」。
      return const FidePackageMap({});
    }
    if (decoded is! Map) return const FidePackageMap({});

    final packages = decoded['packages'];
    if (packages is! List) return const FidePackageMap({});

    for (final entry in packages) {
      if (entry is! Map) continue;
      final name = entry['name'];
      final rootUri = entry['rootUri'];
      if (name is! String || rootUri is! String) continue;

      final packageUri = entry['packageUri'] is String
          ? entry['packageUri'] as String
          : 'lib/';
      final root = _resolveRoot(rootUri, configDirectory);
      if (root == null) continue;
      roots[name] = _join(root, packageUri);
    }
    return FidePackageMap(roots);
  }

  /// `package:foo/bar.dart` → 绝对路径；未注册的包返回 `null`。
  String? resolve(String packageUri) {
    if (!packageUri.startsWith('package:')) return null;
    final rest = packageUri.substring('package:'.length);
    final slash = rest.indexOf('/');
    if (slash <= 0) return null;
    final name = rest.substring(0, slash);
    final subPath = rest.substring(slash + 1);
    final root = _roots[name];
    if (root == null) return null;
    return _join(root, subPath);
  }

  bool contains(String packageName) => _roots.containsKey(packageName);

  static String _join(String root, String sub) {
    final normalizedRoot = root.endsWith('/')
        ? root.substring(0, root.length - 1)
        : root;
    final normalizedSub = sub.startsWith('/') ? sub.substring(1) : sub;
    return '$normalizedRoot/$normalizedSub';
  }

  static String? _resolveRoot(String rootUri, String configDirectory) {
    if (rootUri.startsWith('file://')) {
      try {
        return Uri.parse(rootUri).toFilePath();
      } on Object {
        return null;
      }
    }
    // 相对形态（`../`）在真实 package_config 里很常见：相对 .dart_tool 目录。
    final parts = <String>[
      ...configDirectory.split('/'),
    ];
    for (final segment in rootUri.split('/')) {
      if (segment.isEmpty || segment == '.') continue;
      if (segment == '..') {
        if (parts.isNotEmpty) parts.removeLast();
        continue;
      }
      parts.add(segment);
    }
    return parts.join('/');
  }
}
