/// 应用外壳状态：界面选择 + 磁盘投影 + 显式保存/生成动作。
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fide_core/fide_core.dart';
import 'package:path/path.dart' as p;
import 'package:vm_service/vm_service_io.dart';
import 'package:fide_design/fide_design.dart';
import 'package:fide_material_sdk/fide_material_sdk.dart';
import 'package:flutter/foundation.dart';

/// 一个已打开的页面及其派生数据。
final class FidePageSnapshot {
  const FidePageSnapshot({
    required this.intent,
    required this.delta,
    required this.diagnostics,
    required this.conflicts,
    required this.metrics,
  });

  final FideIntent intent;
  final FideDelta delta;
  final List<FideDiagnostic> diagnostics;
  final List<FideResolvedValue> conflicts;
  final FideMetrics metrics;

  FidePageSnapshot copyWith({
    FideIntent? intent,
    FideDelta? delta,
    List<FideDiagnostic>? diagnostics,
    List<FideResolvedValue>? conflicts,
    FideMetrics? metrics,
  }) => FidePageSnapshot(
    intent: intent ?? this.intent,
    delta: delta ?? this.delta,
    diagnostics: diagnostics ?? this.diagnostics,
    conflicts: conflicts ?? this.conflicts,
    metrics: metrics ?? this.metrics,
  );

  FideNode? node(String id) {
    for (final section in intent.page.sections) {
      final found = section.findById(id);
      if (found != null) return found;
    }
    return null;
  }
}

/// 控制台一行。
///
/// **stderr 必须与 stdout 分开存**，不能拼成一个字符串再靠前缀猜：
/// 面板要给错误行上 `status/danger` 色、还要让错误行可点击跳转（§6.12）。
final class FideConsoleLine {
  const FideConsoleLine(this.text, {this.isError = false});

  final String text;

  /// 来自 stderr（或进程非零退出）。着色与跳转都只看这一个标志。
  final bool isError;

  @override
  String toString() => text;
}

/// 应用外壳状态。
final class FideShellState extends ChangeNotifier {
  FideShellState({String? projectRoot}) {
    final root = projectRoot ?? _defaultProjectRoot();
    if (root.isNotEmpty) openProject(root);
  }

  bool _outlineVisible = true;
  String? _selectedNodeId;
  FidePageSnapshot? _page;
  FideBlockRegistry? _blocks;
  String? _projectRoot;
  String _status = '';
  String? _selectionDetail;
  bool _dirty = false;
  bool _intentDirty = false;
  String _breakpoint = 'expanded';
  FideVmBridge? _vmBridge;
  void Function()? _unsubscribeVm;
  bool _vmConnected = false;
  String _vmUri = '';

  final List<FideTextTab> _textTabs = [];
  int _activeTextTab = -1;
  final List<String> _outputLines = [];
  final List<FideConsoleLine> _console = [];
  Process? _runProcess;
  int? _runProcessId;
  int? _pendingJumpLine;

  bool get outlineVisible => _outlineVisible;
  String? get selectedNodeId => _selectedNodeId;
  FidePageSnapshot? get page => _page;
  String? get projectRoot => _projectRoot;
  String get status => _status;
  String? get selectionDetail => _selectionDetail;

  String get activePageId => _page?.intent.page.id ?? '';

  List<FideTextTab> get textTabs => List.unmodifiable(_textTabs);
  int get activeTextTab => _activeTextTab;
  String get consoleOutput => _outputLines.join('\n');

  /// 控制台全部行（带 stderr 标记），上限 2000 行。
  List<FideConsoleLine> get consoleLines => List.unmodifiable(_console);

  /// 是否已启动运行实例。
  bool get appRunning => _runProcess != null;

  /// 运行实例的 PID；未运行时为 `null`。
  int? get runProcessId => _runProcessId;

  /// 待定位的行号。编辑器消费后调用 [consumeJumpLine] 清空，
  /// 避免每次重建都把光标拽回同一行。
  int? get pendingJumpLine => _pendingJumpLine;

  int? consumeJumpLine() {
    final line = _pendingJumpLine;
    _pendingJumpLine = null;
    return line;
  }
  List<String> get projectFiles => _listProjectFiles();

  /// 当前页面是否有尚未保存到 delta 文件的覆盖改动。
  bool get hasUnsavedChanges => _dirty || _intentDirty;

  /// 意图树是否被拖拽修改过（与 delta 分开保存，便于用户看清影响）。
  bool get hasIntentChanges => _intentDirty;

  /// 当前断点档位，属性覆盖会绑到它。
  String get breakpoint => _breakpoint;

  /// 可见的阻断诊断，供状态栏展示。
  List<FideDiagnostic> get blockingDiagnostics => _page?.diagnostics
          .where((d) => d.severity.blocks)
          .toList(growable: false) ??
      const [];

  /// 大纲拖拽：把 [nodeId] 从原位置移到目标容器的 [index] 处。
  ///
  /// 只改内存中的不可变意图树并标脏；点「保存」才写 intent YAML。
  /// 拒绝把节点拖进自己的子树——那会形成环，遍历器会无限递归。
  void moveNode(String nodeId, String targetParentId, int index) {
    final page = _page;
    if (page == null || nodeId == targetParentId) return;
    final moving = page.node(nodeId);
    final target = page.node(targetParentId);
    if (moving == null || target == null || !target.isContainer) return;
    if (moving.findById(targetParentId) != null) {
      _status = '不能把 $nodeId 拖进它自己的子树。';
      notifyListeners();
      return;
    }

    // 先从原父节点摘除，再插入目标，避免全局 prune 把刚插入的节点一起删掉。
    final pruned = _prunePage(page.intent.page, nodeId);
    final targetInPruned = _findPageNode(pruned, targetParentId);
    if (targetInPruned == null) return;
    final insertAt = index.clamp(0, targetInPruned.children.length);
    final nextTarget = targetInPruned.withChildren([
      ...targetInPruned.children,
    ]..insert(insertAt, moving));
    final moved = _mapPage(pruned, (node) =>
        node.id == targetParentId ? nextTarget : node);

    _page = page.copyWith(
      intent: FideIntent(version: page.intent.version, page: moved),
    );
    _intentDirty = true;
    _selectedNodeId = nodeId;
    _status = '已把 $nodeId 移到 $targetParentId（未保存意图）';
    _recompute(_page!);
    notifyListeners();
  }

  /// 在目标容器末尾追加一个已注册物料的新叶子节点。
  bool addNode({
    required String parentId,
    required String nodeId,
    required String blockId,
  }) {
    final page = _page;
    final registry = _blocks;
    if (page == null || registry == null || !registry.contains(blockId)) {
      return false;
    }
    if (page.node(nodeId) != null) {
      _status = '节点 id $nodeId 已存在。';
      notifyListeners();
      return false;
    }
    final parent = page.node(parentId);
    if (parent == null || !parent.isContainer) return false;
    final spec = registry.byId(blockId)!;
    final props = <String, Object?>{};
    for (final prop in spec.props.values) {
      // 必填属性若没有默认值，取协议声明的首个合法选项；不能拿 enum 名瞎填，
      // 否则节点一保存就变为生成期无法解析的非法意图。
      // 生成器要求 tokenRef 必须有合法值，所以即使非必填也要补一个默认值。
      if (prop.required || prop.defaultValue != null ||
          prop.type == FidePropType.tokenRef) {
        props[prop.name] = prop.defaultValue ??
            switch (prop.type) {
              FidePropType.string => '',
              FidePropType.int => prop.min?.toInt() ?? 1,
              FidePropType.double => prop.min ?? 1.0,
              FidePropType.bool => false,
              FidePropType.enumeration => prop.values.first,
              // token-ref 取设计令牌表里的首个字号令牌，保证新节点可直接生成；
              // blockRef 需要用户显式选择，不填。
              FidePropType.tokenRef => FideTokens.all.keys.toList(growable: false).firstWhere(
                    (key) => key.startsWith('display/'),
                    orElse: () => FideTokens.all.keys.first,
                  ),
              _ => null,
            };
        if (props[prop.name] == null) props.remove(prop.name);
      }
    }
    final created = FideNode(
      id: nodeId,
      kind: FideNodeKind.leaf,
      widget: blockId,
      foldTo: FideFoldTo.none,
      priority: 2,
      props: Map.unmodifiable(props),
    );
    final next = _mapPage(page.intent.page, (node) => node.id == parentId
        ? node.withChildren([...node.children, created])
        : node);
    _page = page.copyWith(
      intent: FideIntent(version: page.intent.version, page: next),
    );
    _intentDirty = true;
    _selectedNodeId = nodeId;
    _status = '已添加 $nodeId（未保存意图）';
    _recompute(_page!);
    notifyListeners();
    return true;
  }

  /// 自顶向下生成一棵新树；mapper 对每个节点返回替换后的节点。
  static FidePage _mapPage(FidePage page, FideNode Function(FideNode) mapper) {
    FideNode map(FideNode node) {
      final current = mapper(node);
      return current.withChildren(current.children.map(map).toList());
    }
    return FidePage(
      id: page.id,
      route: page.route,
      priority: page.priority,
      role: page.role,
      sections: page.sections.map(map).toList(growable: false),
    );
  }

  /// 摘除某个节点（含其子树）后的新页面。
  static FidePage _prunePage(FidePage page, String nodeId) {
    FideNode? prune(FideNode node) {
      if (node.id == nodeId) return null;
      final children = <FideNode>[];
      for (final child in node.children) {
        final next = prune(child);
        if (next != null) children.add(next);
      }
      return node.withChildren(children);
    }
    return FidePage(
      id: page.id,
      route: page.route,
      priority: page.priority,
      role: page.role,
      sections: () {
        final out = <FideNode>[];
        for (final section in page.sections) {
          final next = prune(section);
          if (next != null) out.add(next);
        }
        return out;
      }(),
    );
  }

  /// 在页面树中查找节点；page snapshot 的 [FidePageSnapshot.node] 只查旧树。
  static FideNode? _findPageNode(FidePage page, String nodeId) {
    for (final section in page.sections) {
      final found = section.findById(nodeId);
      if (found != null) return found;
    }
    return null;
  }

  /// 是否已连接运行中目标的 VM Service。
  bool get vmConnected => _vmConnected;
  String get vmUri => _vmUri;

  /// 启动运行实例（`flutter run -d <device>`），stdout/stderr 分流进控制台。
  ///
  /// 这是调试五项里的第 1 项。**不另造输出通道**：`flutter run` 的每一行
  /// 原样进来，出错时用户看到的是真实报错，不是「启动失败」四个字。
  Future<void> runApp({String device = 'macos'}) async {
    if (_runProcess != null) {
      _status = '已有运行中的实例（PID ${_runProcessId ?? '?'}）';
      notifyListeners();
      return;
    }
    final root = _projectRoot;
    if (root == null) {
      // 点了没反应是最糟的反馈：状态栏要给理由，控制台也要留一行。
      _status = '未打开项目，不能运行';
      _appendConsole('未打开项目，不能运行', isError: true);
      return;
    }
    final executable = Platform.environment['FIDE_FLUTTER_BIN'] ?? 'flutter';
    _appendConsole('\$ $executable run -d $device    # $root');
    try {
      final process = await Process.start(
        executable,
        ['run', '-d', device],
        workingDirectory: root,
      );
      _runProcess = process;
      _runProcessId = process.pid;
      _status = '已启动（PID ${process.pid}）';
      notifyListeners();

      process.stdout
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen((line) {
            _appendConsole(line);
            _attachVmFromConsole(line);
          });
      process.stderr
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen((line) => _appendConsole(line, isError: true));

      unawaited(
        process.exitCode.then((code) {
          if (!identical(_runProcess, process)) return;
          _runProcess = null;
          _runProcessId = null;
          _appendConsole('进程已退出（退出码 $code）', isError: code != 0);
          _status = '进程已退出（$code）';
          _dirty = _dirty;
          _vmConnected = false;
          notifyListeners();
        }),
      );
    } on ProcessException catch (e) {
      _appendConsole('启动失败：${e.message}', isError: true);
      _status = '启动失败：${e.message}';
      notifyListeners();
    }
  }

  /// 停止运行实例：先 SIGTERM，5 秒不退再 SIGKILL。
  ///
  /// 只 SIGKILL 会留下半死的 dart 编译进程；只 SIGTERM 又可能卡在
  /// 「等着热重载」的状态里不退。两个都给，才是能停下来的停止。
  Future<void> stopApp() async {
    final process = _runProcess;
    if (process == null) {
      _status = '没有运行中的实例';
      _appendConsole('没有运行中的实例', isError: true);
      return;
    }
    _runProcess = null;
    _runProcessId = null;
    _appendConsole('停止：向 PID ${process.pid} 发送 SIGTERM');
    process.kill(ProcessSignal.sigterm);
    // 3 秒是手册 §6.12.1 第 2 条写死的门限：SIGTERM 之后 3 秒不退出就
    // SIGKILL。放宽到 5 秒会让「停止」在用户眼里像卡住。
    final code = await process.exitCode.timeout(
      const Duration(seconds: 3),
      onTimeout: () {
        _appendConsole('3 秒未退出，发送 SIGKILL', isError: true);
        process.kill(ProcessSignal.sigkill);
        return -1;
      },
    );
    _appendConsole('已停止（退出码 $code）');
    _status = '已停止';
    notifyListeners();
  }

  /// 从 `flutter run` 的输出里认出 VM Service 地址并自动连上。
  ///
  /// 输出形如：`The Dart VM Service is listening on http://127.0.0.1:54321/abc=/`。
  /// 手工复制这段地址是本项目最没必要的活。
  void _attachVmFromConsole(String line) {
    if (_vmConnected) return;
    final match = _vmUriPattern.firstMatch(line);
    if (match == null) return;
    final wsUri = '${match.group(1)}/ws';
    unawaited(connectVm(wsUri));
  }

  static final RegExp _vmUriPattern = RegExp(
    r'(http://(?:127\.0\.0\.1|localhost):\d+/[^\s]*?=/)',
  );

  /// 打开控制台某一行指向的源码并定位到行（调试五项第 5 条）。
  ///
  /// 返回是否真的跳了：解析不出位置、或位置在项目外，都返回 false，
  /// 由面板决定要不要把这一行做成可点的（**不能点得动却什么也不发生**）。
  bool jumpToConsoleLine(FideConsoleLine line) {
    final root = _projectRoot;
    if (root == null) return false;
    final location = FideErrorLocation.parse(
      line.text,
      packages: _packageMap(),
    );
    if (location == null) return false;

    var path = location.path;
    if (p.isAbsolute(path)) {
      final relative = p.relative(path, from: root);
      if (relative.startsWith('..')) {
        _status = '位置不在当前项目内：$path';
        notifyListeners();
        return false;
      }
      path = relative;
    }
    openTextFile(path);
    _pendingJumpLine = location.line;
    _status = '跳到 $path:${location.line}:${location.column}';
    notifyListeners();
    return true;
  }

  /// 项目的包名映射（跳转 `package:` 形态的位置需要它）。
  FidePackageMap? _packageMap() {
    final root = _projectRoot;
    if (root == null) return null;
    final dir = p.join(root, '.dart_tool');
    final file = File(p.join(dir, 'package_config.json'));
    if (!file.existsSync()) return null;
    try {
      return FidePackageMap.parse(
        file.readAsStringSync(),
        configDirectory: dir,
      );
    } on FileSystemException {
      return null;
    }
  }

  /// 清空控制台。
  void clearConsole() {
    _console.clear();
    _outputLines.clear();
    notifyListeners();
  }

  void _appendConsole(String line, {bool isError = false}) {
    _console.add(FideConsoleLine(line, isError: isError));
    _outputLines.add(line);
    if (_console.length > 2000) {
      _console.removeRange(0, _console.length - 2000);
    }
    if (_outputLines.length > 2000) {
      _outputLines.removeRange(0, _outputLines.length - 2000);
    }
    notifyListeners();
  }

  /// 连接 VM Service 并订阅 Inspector 选中事件。
  ///
  /// 失败不抛异常：IDE 在没有运行中目标时仍可编辑 intent / delta。
  Future<void> connectVm(String uri) async {
    if (uri.trim().isEmpty) return;
    try {
      final service = await vmServiceConnectUri(uri.trim());
      await service.streamListen('Extension');
      final bridge = FideVmBridge(service);
      final unsubscribe = await bridge.onSelect(showSelection);
      _vmBridge?.dispose();
      _unsubscribeVm?.call();
      _vmBridge = bridge;
      _unsubscribeVm = unsubscribe;
      _vmUri = uri.trim();
      _vmConnected = true;
      _status = 'VM 已连接：$uri';
    } catch (e) {
      _status = 'VM 连接失败：$e';
    }
    notifyListeners();
  }

  /// 保存属性/意图改动后自动热重载；未连接 VM 时静默跳过。
  Future<void> saveAndReload() async {
    saveChanges();
    if (_vmConnected) await hotReload();
  }

  /// 断开 VM 连接；项目编辑不受影响。
  Future<void> disconnectVm() async {
    final bridge = _vmBridge;
    final unsubscribe = _unsubscribeVm;
    _vmBridge = null;
    _unsubscribeVm = null;
    _vmConnected = false;
    _status = 'VM 已断开';
    notifyListeners();
    unsubscribe?.call();
    await bridge?.dispose();
  }

  /// 对选中节点触发一次热重载；通常在 [saveChanges] 之后调用。
  Future<void> hotReload() async {
    final bridge = _vmBridge;
    if (bridge == null) {
      _status = '未连接 VM，无法热重载';
      notifyListeners();
      return;
    }
    final result = await bridge.hotReload();
    _status = result.success
        ? '热重载成功'
        : '热重载失败：${result.detail ?? '未知原因'}';
    notifyListeners();
  }

  /// 打开文件为文本标签页。重复打开同一路径会激活已有标签页。
  void openTextFile(String relativePath) {
    final root = _projectRoot;
    if (root == null) return;
    final file = File(p.join(root, relativePath));
    if (!file.existsSync()) {
      _status = '文件不存在：$relativePath';
      notifyListeners();
      return;
    }
    final content = file.readAsStringSync();
    final index = _textTabs.indexWhere((t) => t.path == relativePath);
    if (index >= 0) {
      // 重新打开文件时不覆盖用户未保存的编辑；只有干净标签才从磁盘刷新。
      if (!_textTabs[index].dirty) {
        _textTabs[index] = FideTextTab(path: relativePath, content: content);
      }
      _activeTextTab = index;
      notifyListeners();
      return;
    }
    _textTabs.add(FideTextTab(path: relativePath, content: content));
    _activeTextTab = _textTabs.length - 1;
    _status = '已打开 $relativePath';
    notifyListeners();
  }

  /// 关闭标签；脏标签返回 false，要求用户先保存或撤销，避免静默丢改动。
  bool closeTextTab(int index) {
    if (index < 0 || index >= _textTabs.length) return false;
    if (_textTabs[index].dirty) {
      _status = '${_textTabs[index].path} 有未保存修改，请先保存或撤销';
      notifyListeners();
      return false;
    }
    _textTabs.removeAt(index);
    if (_textTabs.isEmpty) {
      _activeTextTab = -1;
    } else {
      _activeTextTab = _activeTextTab.clamp(0, _textTabs.length - 1);
    }
    notifyListeners();
    return true;
  }

  void activateTextTab(int index) {
    if (index < 0 || index >= _textTabs.length) return;
    _activeTextTab = index;
    notifyListeners();
  }

  void updateActiveText(String content) {
    if (_activeTextTab < 0 || _activeTextTab >= _textTabs.length) return;
    final tab = _textTabs[_activeTextTab];
    _textTabs[_activeTextTab] = FideTextTab(
      path: tab.path,
      content: content,
      dirty: true,
      undo: [...tab.undo, tab.content],
    );
    notifyListeners();
  }

  bool saveActiveText() {
    if (_activeTextTab < 0 || _activeTextTab >= _textTabs.length) return false;
    final root = _projectRoot;
    if (root == null) return false;
    final tab = _textTabs[_activeTextTab];
    final file = File(p.join(root, tab.path));
    try {
      file.parent.createSync(recursive: true);
      file.writeAsStringSync(tab.content);
      _textTabs[_activeTextTab] = FideTextTab(path: tab.path, content: tab.content);
      _status = '已保存 ${tab.path}';
    } catch (e) {
      _status = '保存 ${tab.path} 失败：$e';
    }
    notifyListeners();
    return true;
  }

  /// 标签级撤销/重做：保存快照而不是依赖平台 UndoManager，三平台一致。
  bool undoActiveText() {
    if (_activeTextTab < 0 || _activeTextTab >= _textTabs.length) return false;
    final tab = _textTabs[_activeTextTab];
    if (tab.undo.isEmpty) return false;
    final previous = tab.undo.last;
    _textTabs[_activeTextTab] = FideTextTab(
      path: tab.path,
      content: previous,
      dirty: true,
      undo: tab.undo.sublist(0, tab.undo.length - 1),
      redo: [...tab.redo, tab.content],
    );
    _status = '已撤销 ${tab.path} 的编辑';
    notifyListeners();
    return true;
  }

  bool redoActiveText() {
    if (_activeTextTab < 0 || _activeTextTab >= _textTabs.length) return false;
    final tab = _textTabs[_activeTextTab];
    if (tab.redo.isEmpty) return false;
    final next = tab.redo.last;
    _textTabs[_activeTextTab] = FideTextTab(
      path: tab.path,
      content: next,
      dirty: true,
      undo: [...tab.undo, tab.content],
      redo: tab.redo.sublist(0, tab.redo.length - 1),
    );
    _status = '已重做 ${tab.path} 的编辑';
    notifyListeners();
    return true;
  }

  static bool _isProjectAccessible(String rootPath) {
    try {
      final pubspec = File(p.join(rootPath, 'pubspec.yaml'));
      if (!pubspec.existsSync()) return false;
      final intents = Directory(p.join(rootPath, FideProjectPaths.intents));
      if (!intents.existsSync()) return false;
      // 只探测固定文件名，避免在无权限目录上递归枚举。
      return File(p.join(intents.path, 'home.intent.yaml')).existsSync() ||
          File(p.join(intents.path, 'main.intent.yaml')).existsSync() ||
          File(p.join(intents.path, 'index.intent.yaml')).existsSync();
    } on FileSystemException {
      return false;
    }
  }

  List<String> _listProjectFiles() {
    final root = _projectRoot;
    if (root == null) return const [];
    final dir = Directory(root);
    if (!dir.existsSync()) return const [];
    final files = <String>[];
    final Iterable<FileSystemEntity> entities;
    try {
      entities = dir.listSync(recursive: true);
    } on FileSystemException {
      return const [];
    }
    for (final entity in entities) {
      if (entity is! File) continue;
      final rel = p.relative(entity.path, from: root);
      if (rel.startsWith('build') || rel.startsWith('.dart_tool')) continue;
      if (_isTextFile(rel)) files.add(rel);
    }
    files.sort();
    return List.unmodifiable(files);
  }

  static bool _isTextFile(String path) {
    const extensions = ['.dart', '.yaml', '.md', '.json', '.txt'];
    return extensions.any(path.endsWith) || p.basename(path) == 'pubspec.yaml';
  }

  void _log(String line) {
    _outputLines.add(line);
    if (_outputLines.length > 200) _outputLines.removeAt(0);
    notifyListeners();
  }

  void setBreakpoint(String id) {
    if (id == _breakpoint) return;
    if (FideBreakpoints.byId(id) == null) return;
    _breakpoint = id;
    notifyListeners();
  }

  /// 物料库。属性面板据此决定编辑器类型与合法值。
  FideBlockRegistry? get blocks => _blocks;

  /// 写一处覆盖层。只改内存投影并标脏；真正落盘由 [saveChanges] 完成。
  void setOverride({
    required String nodeId,
    required String path,
    required Object? value,
  }) {
    final page = _page;
    if (page == null || nodeId.isEmpty) return;
    try {
      final delta = page.delta.withOverride(
        nodeId: nodeId,
        breakpoint: _breakpoint,
        path: path,
        value: value,
      );
      _replacePage(page.copyWith(delta: delta));
      _dirty = true;
      _status = '已修改 $nodeId/$_breakpoint/$path，未保存';
    } catch (e) {
      _status = '无法设置覆盖：$e';
    }
    notifyListeners();
  }

  /// 回收选中节点的全部覆盖，回到 auto。仍需要显式保存。
  void clearNodeOverrides(String nodeId) {
    final page = _page;
    if (page == null) return;
    _replacePage(page.copyWith(delta: page.delta.clearNode(nodeId)));
    _dirty = true;
    _status = '已回收 $nodeId 的覆盖，未保存';
    notifyListeners();
  }

  /// 把内存中的覆盖层写入磁盘，并重新计算派生数据。
  void saveChanges() {
    final page = _page;
    final root = _projectRoot;
    if (page == null || root == null) return;
    FideProject? project;
    try {
      project = FideProject.open(root);
    } on FileSystemException catch (e) {
      _status = '打不开项目：$root（${e.message}）';
      notifyListeners();
      return;
    }
    if (project == null) {
      _status = '打不开项目：$root';
      notifyListeners();
      return;
    }
    try {
      final intentChanged = _intentDirty;
      if (intentChanged) project.writeIntent(page.intent.page.id, page.intent);
      project.writeDelta(page.intent.page.id, page.delta);
      _dirty = false;
      _intentDirty = false;
      _status = intentChanged
          ? '已保存 intent + delta'
          : '已保存 design/deltas/$page.intent.page.id.delta.yaml';
      _log('[${DateTime.now().toIso8601String().substring(11, 19)}] $_status');
      final savedStatus = _status;
      _recompute(page);
      // 重算只刷新派生数据，不能把「刚刚保存成功」状态覆盖回编辑态。
      _status = savedStatus;
      _dirty = false;
      _intentDirty = false;
    } catch (e) {
      _status = '保存失败：$e';
    }
    notifyListeners();
  }

  /// 冲突仲裁：保留选中处的微调。
  ///
  /// 值本身已经在 delta 里，所以这里只记一个决定；真正的固化发生在保存时。
  /// 提示里带上档位：同一个属性在不同断点可能各有各的取舍，只说属性名
  /// 会让人以为「一个决定管了四档」。
  void acceptMine(FideResolvedValue conflict) {
    _status =
        '保留 ${conflict.nodeId} 在 ${conflict.breakpoint} 的 ${conflict.path}'
        '（${conflict.delta}）';
    notifyListeners();
  }

  /// 冲突仲裁：回收到基线，删除对应覆盖。
  ///
  /// 删除键是「节点 / 档位 / 属性路径」三元组，不是「路径 + 值」：
  /// 后者会在两个节点同名属性、或同属性两个档位上删错地方（手册 §6.8）。
  void discardMine(FideResolvedValue conflict) {
    final page = _page;
    if (page == null) return;
    final next = page.delta.withoutOverride(
      nodeId: conflict.nodeId,
      breakpoint: conflict.breakpoint,
      path: conflict.path,
    );
    if (identical(next, page.delta)) {
      _status = '这处覆盖已不存在（${conflict.path}）';
      notifyListeners();
      return;
    }
    _replacePage(page.copyWith(delta: next));
    _dirty = true;
    _status =
        '已回收 ${conflict.nodeId} 在 ${conflict.breakpoint} 的 ${conflict.path}，'
        '回到基线（未保存）';
    _recompute(_page!);
    notifyListeners();
  }

  /// 运行与 CLI 相同的校验 + 生成自检；只更新状态，不写生成产物。
  void verifyBuild() {
    final page = _page;
    if (page == null) return;
    if (blockingDiagnostics.isNotEmpty) {
      _status = '有 ${blockingDiagnostics.length} 条阻断错误，未生成';
      notifyListeners();
      return;
    }
    final codegen = FideCodegen(emitters: fideOfficialEmitters());
    final fragments = codegen.generate(page.intent, page.delta);
    // 与 CLI 一样先渲染成完整 Dart 文件再自检；片段本身是表达式，
    // 单独 parse 会误报「具名参数缺少花括号」。
    final source = _renderGeneratedFile(page.intent.page.id, fragments);
    final issues = FideAstWriter.checkSyntax(
      source,
      path: 'lib/generated/${page.intent.page.id}.page.dart',
    );
    final stamp = DateTime.now().toIso8601String().substring(11, 19);
    if (issues.isEmpty) {
      _status = '校验通过 · ${fragments.length} 档片段语法正常';
      _log('[$stamp] 校验通过：${fragments.length} 档片段语法正常');
    } else {
      _status = '语法自检失败：${issues.first.message}';
      _log('[$stamp] 语法自检失败：${issues.first}');
    }
    notifyListeners();
  }

  /// 与 CLI 的 `_renderGeneratedFile` 保持同一模板，确保 UI 自检和落盘同源。
  static String _renderGeneratedFile(
    String pageId,
    List<FideGeneratedFragment> fragments,
  ) {
    final buffer = StringBuffer()
      ..writeln('// GENERATED BY FIDE — DO NOT EDIT; edit design/intents + delta instead.')
      ..writeln('library;')
      ..writeln()
      ..writeln("import 'package:flutter/material.dart';")
      ..writeln()
      ..writeln('/// $_generatedWarning')
      ..writeln('Widget build${pageId[0].toUpperCase()}${pageId.substring(1)}Page() {')
      ..writeln('  return LayoutBuilder(')
      ..writeln('    builder: (context, constraints) {')
      ..writeln('      return switch (constraints.maxWidth) {');
    final breakpointIds = fragments.map((f) => f.nodeId.split('/').last).toList();
    for (final id in breakpointIds) {
      buffer.writeln("        '$id' => _${pageId}_$id(context),");
    }
    buffer
      ..writeln('        _ => _${pageId}_${breakpointIds.last}(context),')
      ..writeln('      };')
      ..writeln('    },')
      ..writeln('  );')
      ..writeln('}');
    for (final fragment in fragments) {
      final id = fragment.nodeId.split('/').last;
      buffer
        ..writeln()
        ..writeln('Widget _${pageId}_$id(BuildContext context) {')
        ..writeln('  return ${fragment.source};')
        ..writeln('}');
    }
    return buffer.toString();
  }

  static const _generatedWarning = '生成产物；请修改 design/intents 与 design/deltas 后重新 build。';

  void _replacePage(FidePageSnapshot page) {
    _page = page;
  }

  void _recompute(FidePageSnapshot page) {
    FideProject? opened;
    try {
      opened = _projectRoot == null ? null : FideProject.open(_projectRoot!);
    } on FileSystemException {
      opened = null;
    }
    final blocks = FideBlockRegistry.load(
      opened == null ? _repoBlocksRoot() : _blocksRoot(opened),
    );
    _blocks = blocks;
    final diagnostics = FideValidator.standard(blocks: blocks).validate(page.intent.page);
    // 读数一律由内核派生（R-FID-03 / R-FID-12）：外壳不遍历意图树，
    // 否则面板与 CLI 会各算一套，同步率迟早对不上。
    final values = diagnostics.any((d) => d.severity.blocks)
        ? const <FideResolvedValue>[]
        : FideCodegen.resolveDocument(
            page: page.intent.page,
            delta: page.delta,
          );
    _page = page.copyWith(
      diagnostics: diagnostics,
      conflicts: values.where((v) => v.hasConflict).toList(),
      metrics: FideMetrics.fromValues(values),
    );
  }

  void selectNode(String? nodeId) {
    if (_selectedNodeId == nodeId) return;
    _selectedNodeId = nodeId;
    _selectionDetail = null;
    notifyListeners();
  }

  void openPage(String? pageId) {
    if (pageId != null) loadPage(pageId);
  }

  void showSelection(FideSelection selection) {
    _selectionDetail = selection.identifier != null
        ? '${selection.widgetName} · ${selection.identifier}'
        : '${selection.widgetName} · 无稳定锚点（只读）';
    if (selection.identifier != null) selectNode(selection.identifier);
    notifyListeners();
  }

  void toggleOutline() {
    _outlineVisible = !_outlineVisible;
    notifyListeners();
  }

  @override
  void dispose() {
    final bridge = _vmBridge;
    final unsubscribe = _unsubscribeVm;
    _vmBridge = null;
    _unsubscribeVm = null;
    unsubscribe?.call();
    bridge?.dispose();
    super.dispose();
  }

  void toggleProps() => toggleOutline();

  /// 打开一个项目并加载第一页。
  void openProject(String root) {
    // 不信任自动探测结果：沙盒下可能猜到无权访问的目录，先守住可访问性。
    if (!_isProjectAccessible(root)) {
      _projectRoot = null;
      _status = '打不开项目：$root（无访问权限或不是 Flutter 项目）';
      _page = null;
      notifyListeners();
      return;
    }
    // 权限预检不能覆盖所有文件（macOS TCC 可能在读取具体文件时才拒绝）。
    // 读取失败必须变成界面状态，而不是 Flutter 首帧崩溃后的灰屏。
    FideProject? project;
    try {
      project = FideProject.open(root);
    } on FileSystemException catch (e) {
      _projectRoot = null;
      _status = '打不开项目：$root（${e.message}）';
      _page = null;
      notifyListeners();
      return;
    }
    if (project == null) {
      _status = '打不开项目：$root';
      _page = null;
      notifyListeners();
      return;
    }
    _projectRoot = root;
    final pages = project.listPageIds();
    if (pages.isEmpty) {
      _status = '项目里没有 design/intents/*.intent.yaml';
      _page = null;
      notifyListeners();
      return;
    }
    _textTabs.clear();
    _activeTextTab = -1;
    _outputLines.clear();
    loadPage(pages.first, project: project);
  }

  void loadPage(String pageId, {FideProject? project}) {
    FideProject? opened;
    try {
      opened = project ?? (_projectRoot == null ? null : FideProject.open(_projectRoot!));
    } on FileSystemException catch (e) {
      _status = '读取项目失败：${e.message}';
      _page = null;
      notifyListeners();
      return;
    }
    if (opened == null) {
      _status = '请先打开一个有效项目';
      notifyListeners();
      return;
    }

    FideParseResult result;
    try {
      result = opened.readIntent(pageId);
    } on FileSystemException catch (e) {
      _status = '读取意图文件失败：${e.message}';
      _page = null;
      notifyListeners();
      return;
    }
    final intent = switch (result) {
      FideParseSuccess(:final intent) => intent,
      FideParseError() => null,
    };
    if (intent == null) {
      _status = result.diagnostics.map((d) => d.message).join('；');
      _page = null;
      notifyListeners();
      return;
    }

    final blocks = FideBlockRegistry.load(_blocksRoot(opened));
    _blocks = blocks;
    final validator = FideValidator.standard(blocks: blocks);
    final delta = opened.readDelta(pageId);
    final diagnostics = validator.validate(intent.page);
    final blocking = diagnostics.where((d) => d.severity.blocks).toList();

    final codegen = FideCodegen(emitters: fideOfficialEmitters());
    final List<FideResolvedValue> conflicts;
    final FideMetrics metrics;
    if (blocking.isEmpty) {
      final values = FideCodegen.resolveDocument(
        page: intent.page,
        delta: delta,
      );
      conflicts = values.where((v) => v.hasConflict).toList();
      metrics = FideMetrics.fromValues(values);
      // 生成一次用于自检：UI 不展示产物，但保证五个面板与 build 走同一条链。
      codegen.generate(intent, delta);
      _status = '已加载 ${intent.page.walk().length} 个节点 · ${blocks.specs.length} 个物料';
    } else {
      conflicts = const [];
      metrics = FideMetrics.fromValues(const <FideResolvedValue>[]);
      _status = '有 ${blocking.length} 条阻断错误，未生成';
    }

    _page = FidePageSnapshot(
      intent: intent,
      delta: delta,
      diagnostics: diagnostics,
      conflicts: conflicts,
      metrics: metrics,
    );
    _selectedNodeId = null;
    _selectionDetail = null;
    _dirty = false;
    _intentDirty = false;
    notifyListeners();
  }

  static String _blocksRoot(FideProject project) {
    final local = Directory('${project.root}/blocks');
    if (local.existsSync()) return local.path;
    return _repoBlocksRoot();
  }

  /// 仓库内物料库是模板项目的默认块来源；找不到时退回相对路径，
  /// 让「无块定义」变成校验诊断，而不是构造抛异常。
  static String _repoBlocksRoot() {
    var cursor = Directory.current.absolute.path;
    while (true) {
      final candidate = Directory('$cursor/blocks');
      if (candidate.existsSync()) return candidate.path;
      final parent = Directory(cursor).parent.path;
      if (parent == cursor) break;
      cursor = parent;
    }
    return 'blocks';
  }

  static String _defaultProjectRoot() {
    // flutter run / flutter test 的 cwd 通常是包目录；逐级向上找模板，
    // 这样从仓库根与包目录启动时行为一致。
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
}

/// 一个可编辑的文本标签页。
final class FideTextTab {
  const FideTextTab({
    required this.path,
    required this.content,
    this.dirty = false,
    this.undo = const [],
    this.redo = const [],
  });

  final String path;
  final String content;
  final bool dirty;

  /// 每键一份编辑前快照；这里不依赖平台 UndoManager，三平台行为一致。
  final List<String> undo;
  final List<String> redo;
}
