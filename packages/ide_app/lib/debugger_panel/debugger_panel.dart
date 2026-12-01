/// 调试面板：调试五项的全部控件（手册 §6.12）。
///
/// 五项是：运行 / 停止 / 热重载 / 控制台分流着色 / 错误跳转。
/// 这里只放前三个按钮与状态读数，后两项由 [ConsoleView] 承担。
///
/// **原先的断点 / 变量 / 调用栈三个面板已整块删除**：它们的数据全是硬编码
/// 常量（`main.dart:15`、`count = 42`、`_runMainZoned`），不接任何数据源。
/// 用户看到 `count: 42` 会以为调试器接上了 —— 假 UI 比没有 UI 伤害更大
/// （§6.12.3、禁区第 14 条）。真断点与调用栈需要 VM Service 的 Debug 流，
/// 本期不做，就不显示，等 T-M5-03 接上再放回来。
library;

import 'package:flutter/material.dart';

import '../app/shell_state.dart';
import '../app/tokens.dart';
import '../terminal_panel/terminal_panel.dart';

/// 调试面板。
class DebuggerPanel extends StatelessWidget {
  const DebuggerPanel({super.key, required this.state});

  final FideShellState state;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _DebugToolbar(state: state),
      const Divider(height: 1, color: FideColors.lineSoft),
      Expanded(child: ConsoleView(lines: state.consoleLines, onJump: state.jumpToConsoleLine)),
    ],
  );
}

class _DebugToolbar extends StatelessWidget {
  const _DebugToolbar({required this.state});

  final FideShellState state;

  @override
  Widget build(BuildContext context) {
    final s = state;
    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: FideGap.x2),
      child: Row(
        children: [
          _Action(
            icon: Icons.play_arrow,
            label: '运行',
            tooltip: s.appRunning ? '已有实例在跑' : 'flutter run -d macos',
            onPressed: s.appRunning ? null : () => s.runApp(),
          ),
          _Action(
            icon: Icons.stop,
            label: '停止',
            tooltip: s.appRunning ? 'SIGTERM，5 秒后 SIGKILL' : '没有运行中的实例',
            onPressed: s.appRunning ? s.stopApp : null,
          ),
          _Action(
            icon: Icons.refresh,
            label: '热重载',
            tooltip: s.vmConnected ? '向已连接的 VM 发 reloadSources' : '先运行或连上 VM',
            onPressed: s.vmConnected ? s.hotReload : null,
          ),
          const SizedBox(width: FideGap.x2),
          const Spacer(),
          _Status(
            text: s.appRunning
                ? '运行中'
                : (s.vmConnected ? 'VM 已连接' : '未运行'),
            active: s.appRunning || s.vmConnected,
          ),
          const SizedBox(width: FideGap.x2),
          IconButton(
            onPressed: s.clearConsole,
            icon: const Icon(Icons.delete_sweep_outlined, size: 16),
            tooltip: '清空控制台',
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }
}

class _Action extends StatelessWidget {
  const _Action({
    required this.icon,
    required this.label,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: TextButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 14),
      label: Text(label, style: fideText(11)),
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: FideGap.x2),
        visualDensity: VisualDensity.compact,
      ),
    ),
  );
}

class _Status extends StatelessWidget {
  const _Status({required this.text, required this.active});

  final String text;
  final bool active;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: FideGap.x2, vertical: 3),
    decoration: BoxDecoration(
      color: active
          ? FideColors.danger.withValues(alpha: 0.08)
          : FideColors.inset,
      borderRadius: BorderRadius.circular(FideRadii.pill),
    ),
    child: Row(
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: active ? FideColors.danger : FideColors.inkTertiary,
          ),
        ),
        const SizedBox(width: 4),
        Text(
          text,
          style: fideText(10, color: FideColors.inkSecondary),
        ),
      ],
    ),
  );
}
