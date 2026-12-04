/// 桌面外壳：左栏导航 + 大纲 + 画布 + 右栏（属性 / 冲突 / 同步率）。
///
/// 布局按「先量宽、再决定几栏」的顺序做，用 `LayoutBuilder` 而不是
/// `MediaQuery`——理由与组件层同一条原则：只看自己被分到多宽
/// （方案 §7.4）。窗口拉窄时右栏先让位，不是画布先塌。
library;

import 'ui.dart';

import '../canvas/canvas_panel.dart';
import '../conflict_panel/conflict_panel.dart';
import '../debugger_panel/debugger_panel.dart';
import '../git_panel/git_panel.dart';
import '../lightbulb_panel/lightbulb_panel.dart';
import '../metrics_panel/metrics_panel.dart';
import '../outline_panel/outline_panel.dart';
import '../props_panel/props_panel.dart';
import '../search_panel/search_panel.dart';
import '../terminal_panel/terminal_panel.dart';
import '../workspace/workspace_panel.dart';
import 'shell_state.dart';
import 'tokens.dart';
import 'version.dart';

/// 右侧竖排的三个面板用切换而不是并列：1400 宽下再塞三栏，
/// 每栏都窄到放不下一行「属性名 + 值」。
enum _RightTab { props, conflict, metrics, debug, search, git, lightbulb }

/// 应用外壳。
class FideShell extends StatefulWidget {
  const FideShell({super.key, required this.state});

  final FideShellState state;

  @override
  State<FideShell> createState() => _FideShellState();
}

class _FideShellState extends State<FideShell> {
  _RightTab _rightTab = _RightTab.props;
  bool _problemsVisible = false;
  bool _workspaceVisible = false;

  @override
  void initState() {
    super.initState();
    // 外壳只监听「选中」与「页」这两件事：它们是重绘面板的唯一原因。
    widget.state.addListener(_onStateChanged);
  }

  @override
  void dispose() {
    widget.state.removeListener(_onStateChanged);
    super.dispose();
  }

  void _onStateChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    final canvas = Expanded(
      child: CanvasPanel(
        breakpoint: s.breakpoint,
        onBreakpoint: s.setBreakpoint,
        nodeCount: s.page?.intent.page.walk().length ?? 0,
        connected: s.page != null,
        snapshot: s.page,
        selectedNodeId: s.selectedNodeId,
        onSelect: s.selectNode,
        onMove: s.moveNode,
        onAdd: (parent, id, block) => s.addNode(parentId: parent, nodeId: id, blockId: block),
        availableBlockIds: s.blocks?.specs.keys.toList() ?? const [],
      ),
    );
    final rightPanel = SizedBox(
      width: fidePropsPanelWidth,
      child: Column(
        children: [
          _RightTabBar(
            active: _rightTab,
            onChanged: (t) => setState(() => _rightTab = t),
          ),
          const Divider(height: 1, color: FideColors.lineSoft),
          Expanded(
            child: switch (_rightTab) {
              _RightTab.props => PropsPanel(
                page: s.page,
                selectedNodeId: s.selectedNodeId,
                selectionDetail: s.selectionDetail,
                blocks: s.blocks,
                breakpoint: s.breakpoint,
                onOverride: (o) => s.setOverride(
                  nodeId: o.nodeId,
                  path: o.path,
                  value: o.value,
                ),
                onClearOverrides: s.clearNodeOverrides,
              ),
              _RightTab.conflict => ConflictPanel(
                page: s.page,
                onAcceptMine: s.acceptMine,
                onDiscardMine: s.discardMine,
              ),
              _RightTab.metrics => MetricsPanel(page: s.page),
              // 调试：五项里的运行 / 停止 / 热重载 + 控制台（§6.12）。
              _RightTab.debug => DebuggerPanel(state: s),
              _RightTab.search => SearchPanel(state: s),
              _RightTab.git => GitPanel(state: s),
              _RightTab.lightbulb => LightbulbPanel(state: s),
            },
          ),
          if (_problemsVisible)
            SizedBox(
              height: 180,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    height: 32,
                    padding: const EdgeInsets.symmetric(horizontal: FideGap.x3),
                    color: FideColors.inset,
                    child: Row(
                      children: [
                        const Text('问题', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500)),
                        const Spacer(),
                        IconButton(
                          onPressed: () => setState(() => _problemsVisible = false),
                          icon: const Icon(Icons.close, size: 14),
                          tooltip: '关闭问题面板',
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: ListView(
                      children: [
                        if (s.blockingDiagnostics.isEmpty)
                          const Padding(
                            padding: EdgeInsets.all(FideGap.x3),
                            child: Text('无阻断问题', style: TextStyle(fontSize: 11, color: FideColors.inkTertiary)),
                          )
                        else
                          for (final d in s.blockingDiagnostics)
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: FideGap.x3, vertical: FideGap.x1),
                              child: Text('• ${d.message}${d.hint == null ? '' : ' — ${d.hint}'}',
                                  style: const TextStyle(fontSize: 11, color: FideColors.danger)),
                            ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );

    return Scaffold(
      backgroundColor: FideColors.canvas,
      body: LayoutBuilder(
        builder: (context, box) {
          final wide = box.maxWidth >= fideWindowMinWidth;
          final outline = SizedBox(
            width: 260,
            child: OutlinePanel(
              page: s.page,
              selectedNodeId: s.selectedNodeId,
              onSelect: s.selectNode,
              onMove: s.moveNode,
              onAdd: (parent, node, block) => s.addNode(
                parentId: parent,
                nodeId: node,
                blockId: block,
              ),
              availableBlockIds: s.blocks?.specs.keys.toList() ?? const <String>[],
            ),
          );

          return Column(
            children: [
              SizedBox(
                height: 40,
                child: _Toolbar(
                  state: s,
                  onVerify: () {
                    s.verifyBuild();
                    setState(() {
                      _problemsVisible = true;
                      _rightTab = _RightTab.props;
                    });
                  },
                  workspaceVisible: _workspaceVisible,
                  onToggleWorkspace: () =>
                      setState(() => _workspaceVisible = !_workspaceVisible),
                ),
              ),
              const Divider(height: 1, color: FideColors.lineSoft),
              Expanded(
                child: Row(
                  children: [
                    SizedBox(
                      width: _workspaceVisible ? 460 : fideSidebarWidth,
                      child: _workspaceVisible
                          ? Row(
                              children: [
                                SizedBox(
                                  width: 210,
                                  child: WorkspacePanel(
                                    state: s,
                                    onOpenFile: s.openTextFile,
                                  ),
                                ),
                                const VerticalDivider(width: 1, color: FideColors.lineSoft),
                                Expanded(child: TextEditorTabs(state: s)),
                              ],
                            )
                          : _Sidebar(
                              status: s.status,
                              pages: s.page == null ? const [] : [s.page!.intent.page.id],
                              activePage: s.activePageId,
                            ),
                    ),
                    const VerticalDivider(width: 1, color: FideColors.lineSoft),
                    if (!wide)
                      Expanded(
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.all(FideGap.x4),
                            child: Text(
                              '窗口至少 ${fideWindowMinWidth.toInt()}px 才显示大纲与属性面板。',
                              textAlign: TextAlign.center,
                              style: fideText(12, color: FideColors.inkTertiary),
                            ),
                          ),
                        ),
                      )
                    else ...[
                      if (s.outlineVisible) ...[
                        outline,
                        const VerticalDivider(width: 1, color: FideColors.lineSoft),
                      ],
                      canvas,
                      const VerticalDivider(width: 1, color: FideColors.lineSoft),
                      rightPanel,
                    ],
                  ],
                ),
              ),
              // 底部常驻控制台（§6.12 第 4、5 项）。与调试面板共用
              // ConsoleView，不各写一份渲染——两份必然漂移。
              SizedBox(
                height: 140,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      height: 28,
                      padding: const EdgeInsets.symmetric(horizontal: FideGap.x3),
                      decoration: const BoxDecoration(
                        border: Border(
                          top: BorderSide(color: FideColors.lineSoft),
                          bottom: BorderSide(color: FideColors.lineSoft),
                        ),
                      ),
                      child: Row(
                        children: [
                          Text('控制台', style: fideText(11, weight: 500)),
                          const SizedBox(width: FideGap.x2),
                          if (s.appRunning)
                            Text(
                              'PID ${s.runProcessId ?? '?'}',
                              style: fideText(10, color: FideColors.inkTertiary),
                            ),
                          const Spacer(),
                          if (s.appRunning)
                            TextButton(
                              onPressed: s.stopApp,
                              child: const Text('停止', style: TextStyle(fontSize: 11)),
                            ),
                        ],
                      ),
                    ),
                    Expanded(child: ConsoleView(lines: s.consoleLines, onJump: s.jumpToConsoleLine)),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// 顶部工具条：打开项目 / 保存 / 校验，取代纯只读外壳。
class _Toolbar extends StatefulWidget {
  const _Toolbar({
    required this.state,
    required this.onVerify,
    required this.workspaceVisible,
    required this.onToggleWorkspace,
  });
  final FideShellState state;
  final VoidCallback onVerify;
  final bool workspaceVisible;
  final VoidCallback onToggleWorkspace;

  @override
  State<_Toolbar> createState() => _ToolbarState();
}

class _ToolbarState extends State<_Toolbar> {
  late final TextEditingController _controller;
  late final TextEditingController _vmController;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.state.projectRoot ?? '');
    _vmController = TextEditingController(text: widget.state.vmUri);
  }

  @override
  void dispose() {
    _controller.dispose();
    _vmController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: FideGap.x3),
      child: Row(
        children: [
          IconButton(
            onPressed: widget.onToggleWorkspace,
            icon: Icon(widget.workspaceVisible ? Icons.folder_open : Icons.folder_outlined, size: 16),
            tooltip: widget.workspaceVisible ? '切换到页面导航' : '切换到项目文件/源码',
          ),
          const SizedBox(width: FideGap.x1),
          const Text('项目', style: TextStyle(fontSize: 11)),
          const SizedBox(width: FideGap.x2),
          Expanded(
            child: TextField(
              controller: _controller,
              style: fideText(11),
              decoration: const InputDecoration(
                isDense: true,
                hintText: '项目根目录（含 design/intents 与 blocks）',
                border: OutlineInputBorder(),
                contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              ),
              onSubmitted: (_) => s.openProject(_controller.text.trim()),
            ),
          ),
          const SizedBox(width: FideGap.x2),
          TextButton(onPressed: () => s.openProject(_controller.text.trim()), child: const Text('打开')),
          const Spacer(),
          if (s.hasUnsavedChanges)
            const Padding(
              padding: EdgeInsets.only(right: FideGap.x2),
              child: Text('● 未保存', style: TextStyle(fontSize: 11, color: Colors.orange)),
            ),
          TextButton(onPressed: s.saveAndReload, child: const Text('保存')),
          TextButton(onPressed: widget.onVerify, child: const Text('校验/生成自检')),
          const SizedBox(width: FideGap.x2),
          SizedBox(
            width: 170,
            child: TextField(
              controller: _vmController,
              style: fideText(11),
              decoration: const InputDecoration(
                isDense: true,
                hintText: 'VM Service ws://…',
                border: OutlineInputBorder(),
                contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              ),
            ),
          ),
          TextButton(
            onPressed: () => s.connectVm(_vmController.text),
            child: Text(s.vmConnected ? '重连 VM' : '连接 VM'),
          ),
          if (s.vmConnected)
            IconButton(
              onPressed: s.disconnectVm,
              icon: const Icon(Icons.link_off, size: 16),
              tooltip: '断开 VM',
            ),
          TextButton(onPressed: s.hotReload, child: const Text('热重载')),
        ],
      ),
    );
  }
}

/// 右栏的切换条。三个面板共用一条，避免每个面板各带一个表头。
class _RightTabBar extends StatelessWidget {
  const _RightTabBar({required this.active, required this.onChanged});

  final _RightTab active;
  final ValueChanged<_RightTab> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: FideGap.x2),
      child: Row(
        children: [
          for (final tab in _RightTab.values)
            Expanded(
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () => onChanged(tab),
                  child: Container(
                    height: 28,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: tab == active
                          ? FideColors.inset
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(FideRadii.sm),
                    ),
                    child: Text(
                      switch (tab) {
                        _RightTab.props => '属性',
                        _RightTab.conflict => '冲突',
                        _RightTab.metrics => '同步率',
                        _RightTab.debug => '调试',
                        _RightTab.search => '搜索',
                        _RightTab.git => 'Git',
                        _RightTab.lightbulb => '建议',
                      },
                      style: fideText(
                        12,
                        weight: tab == active ? 500 : 330,
                        color: tab == active
                            ? FideColors.ink
                            : FideColors.inkTertiary,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// 左栏导航。
///
/// 只有三组：项目（页面列表）、物料、设置。骨架阶段不做图标栏——
/// 240 宽足够直接放文字，加图标只会让菜单变成一列符号。
class _Sidebar extends StatelessWidget {
  const _Sidebar({
    required this.status,
    required this.pages,
    required this.activePage,
  });

  final String status;
  final List<String> pages;
  final String activePage;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: fideSidebarWidth,
      color: FideColors.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 表头：品牌 + 版本。高度 48 与大纲表头一致，两条分割线才会连成一根。
          Container(
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: FideGap.x3),
            alignment: Alignment.centerLeft,
            child: Row(
              children: [
                Text(
                  fideProductName,
                  style: fideText(14, weight: 500, color: FideColors.ink),
                ),
                const SizedBox(width: FideGap.x2),
                Text(
                  'v$fideVersion',
                  style: fideText(10, color: FideColors.inkTertiary),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: FideColors.lineSoft),
          const _NavGroupLabel('页面'),
          for (final pageId in pages)
            _NavItem(label: pageId, active: pageId == activePage),
          const _NavGroupLabel('物料'),
          const _NavItem(label: 'ntars.text'),
          const _NavItem(label: 'ntars.button'),
          const _NavItem(label: 'ntars.card'),
          const Spacer(),
          const Divider(height: 1, color: FideColors.lineSoft),
          Padding(
            padding: const EdgeInsets.all(FideGap.x3),
            child: Text(
              status.isEmpty ? fideStage : status,
              style: fideText(
                10,
                color: FideColors.inkTertiary,
                height: 15 / 10,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 分组标题。
class _NavGroupLabel extends StatelessWidget {
  const _NavGroupLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(
        left: FideGap.x3,
        top: FideGap.x3,
        bottom: FideGap.x1,
      ),
      child: Text(
        text,
        style: fideText(10, weight: 500, color: FideColors.inkTertiary),
      ),
    );
  }
}

/// 导航项。30 高、圆角 6、左内距 8——与大纲行高对齐。
class _NavItem extends StatelessWidget {
  const _NavItem({required this.label, this.active = false});

  final String label;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: FideGap.x2, vertical: 1),
      child: Container(
        height: 30,
        padding: const EdgeInsets.symmetric(horizontal: FideGap.x2),
        alignment: Alignment.centerLeft,
        decoration: BoxDecoration(
          color: active ? FideColors.inset : Colors.transparent,
          borderRadius: BorderRadius.circular(FideRadii.sm),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: fideText(
            13,
            weight: active ? 500 : 330,
            color: active ? FideColors.ink : FideColors.inkSecondary,
          ),
        ),
      ),
    );
  }
}
