/// 应用外壳状态：界面选择 + 磁盘投影 + 显式保存/生成动作。
library;

import 'dart:io';

import 'package:fide_core/fide_core.dart';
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

/// 应用外壳状态。
final class FideShellState extends ChangeNotifier {
  FideShellState({String? projectRoot}) {
    openProject(projectRoot ?? _defaultProjectRoot());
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

  bool get outlineVisible => _outlineVisible;
  String? get selectedNodeId => _selectedNodeId;
  FidePageSnapshot? get page => _page;
  String? get projectRoot => _projectRoot;
  String get status => _status;
  String? get selectionDetail => _selectionDetail;

  String get activePageId => _page?.intent.page.id ?? '';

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
    final project = FideProject.open(root);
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
      _recompute(page);
    } catch (e) {
      _status = '保存失败：$e';
    }
    notifyListeners();
  }

  /// 冲突仲裁：保留选中节点的微调。当前实现是显式记下决定，
  /// 值本身已经在 delta 里；重新保存即固化这次选择。
  void acceptMine(FideResolvedValue conflict) {
    final parts = conflict.path.split('.');
    if (parts.length < 2 || parts.first != 'props') return;
    _status = '保留 ${parts[1]} 的微调（${conflict.delta}）';
    notifyListeners();
  }

  /// 冲突仲裁：回收到基线，删除对应覆盖。
  void discardMine(FideResolvedValue conflict) {
    final page = _page;
    if (page == null || conflict.delta == null) return;
    final parts = conflict.path.split('.');
    if (parts.length < 2 || parts.first != 'props') return;
    // 找覆盖该路径的档位：resolvedValue 不携带档位，从 delta 里反查。
    var removed = false;
    final overrides = <String, FideOverride>{};
    for (final entry in page.delta.overrides.entries) {
      final o = entry.value;
      if (o.path == conflict.path && o.value == conflict.delta) {
        removed = true;
      } else {
        overrides[entry.key] = o;
      }
    }
    if (!removed) return;
    _replacePage(page.copyWith(
      delta: FideDelta(
        version: page.delta.version,
        page: page.delta.page,
        overrides: Map.unmodifiable(overrides),
      ),
    ));
    _dirty = true;
    _status = '已回收 ${parts[1]} 的覆盖，回到基线（未保存）';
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
    _status = issues.isEmpty
        ? '校验通过 · ${fragments.length} 档片段语法正常'
        : '语法自检失败：${issues.first.message}';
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
    final opened = _projectRoot == null ? null : FideProject.open(_projectRoot!);
    final blocks = FideBlockRegistry.load(
      opened == null ? _blocksRoot(FideProject.open(Directory.current.path)!) : _blocksRoot(opened),
    );
    _blocks = blocks;
    final diagnostics = FideValidator.standard(blocks: blocks).validate(page.intent.page);
    final values = <FideResolvedValue>[];
    if (!diagnostics.any((d) => d.severity.blocks)) {
      for (final breakpoint in FideBreakpoints.all) {
        for (final node in page.intent.page.walk()) {
          for (final entry in node.props.entries) {
            values.add(FideCodegen.resolve(
              nodeId: node.id,
              breakpoint: breakpoint.id,
              path: 'props.${entry.key}',
              base: entry.value,
              delta: page.delta,
            ));
          }
        }
      }
    }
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
    _projectRoot = root;
    final project = FideProject.open(root);
    if (project == null) {
      _status = '打不开项目：$root';
      _page = null;
      notifyListeners();
      return;
    }
    final pages = project.listPageIds();
    if (pages.isEmpty) {
      _status = '项目里没有 design/intents/*.intent.yaml';
      _page = null;
      notifyListeners();
      return;
    }
    loadPage(pages.first, project: project);
  }

  void loadPage(String pageId, {FideProject? project}) {
    final opened = project ?? (_projectRoot == null ? null : FideProject.open(_projectRoot!));
    if (opened == null) {
      _status = '请先打开一个有效项目';
      notifyListeners();
      return;
    }

    final result = opened.readIntent(pageId);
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
      final values = <FideResolvedValue>[];
      for (final breakpoint in FideBreakpoints.all) {
        for (final node in intent.page.walk()) {
          for (final entry in node.props.entries) {
            values.add(FideCodegen.resolve(
              nodeId: node.id,
              breakpoint: breakpoint.id,
              path: 'props.${entry.key}',
              base: entry.value,
              delta: delta,
            ));
          }
        }
      }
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
    // 开发环境里模板项目复用仓库根物料库；发布版可显式传 projectRoot。
    // flutter run 的 cwd 是 packages/ide_app，因此同时检查仓库根与当前目录的祖先。
    var cursor = Directory.current.absolute.path;
    while (true) {
      final candidate = Directory('$cursor/blocks');
      if (candidate.existsSync()) return candidate.path;
      final parent = Directory(cursor).parent.path;
      if (parent == cursor) break;
      cursor = parent;
    }
    return local.path;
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
