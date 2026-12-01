/// 控制台面板：运行实例的 stdout / stderr 分流显示（手册 §6.12）。
///
/// 两条硬要求都落在这里：
///
/// 1. **分流着色**：stderr 行走 `status/danger` 色，stdout 走常规色。
///    把两者拼成一个字符串再靠「看起来像不像错误」去猜，是最常见的偷懒。
/// 2. **错误跳转**：能解析出 `file:line:col` 的行可点，点了打开对应源码并
///    定位到那一行。解析不出位置的行**不做成可点的**——点得动却什么也不
///    发生，比不可点更糟。
///
/// 这个文件曾经是一个假终端：底部输入框敲回车只打印 `执行: <命令>`，
/// 输出区永远空着。那种 UI 会让人以为终端接上了（禁区第 14 条）。
library;

import 'package:fide_core/fide_core.dart';
import 'package:flutter/material.dart';

import '../app/shell_state.dart' show FideConsoleLine;
import '../app/tokens.dart';

/// 控制台视图：一行一条，stderr 着色，错误行可跳转。
class ConsoleView extends StatelessWidget {
  const ConsoleView({
    super.key,
    required this.lines,
    required this.onJump,
  });

  /// 要显示的行。由调用方给（而不是自己去 state 里捞）：这样它能被单独
  /// 渲染测试，也不会因为 state 多一个字段就整块重建。
  final List<FideConsoleLine> lines;

  /// 点击可跳转行时调用；返回是否真的跳了。
  final bool Function(FideConsoleLine) onJump;

  @override
  Widget build(BuildContext context) {
    if (lines.isEmpty) {
      return Container(
        alignment: Alignment.topLeft,
        padding: const EdgeInsets.all(FideGap.x3),
        child: Text(
          '（暂无输出）点「运行」启动实例，stdout / stderr 都会出现在这里。',
          style: fideText(11, color: FideColors.inkTertiary),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(
        horizontal: FideGap.x2,
        vertical: FideGap.x1,
      ),
      itemCount: lines.length,
      itemBuilder: (context, index) {
        final line = lines[index];
        return _ConsoleLineTile(line: line, onTap: () => onJump(line));
      },
    );
  }
}

class _ConsoleLineTile extends StatelessWidget {
  const _ConsoleLineTile({required this.line, required this.onTap});

  final FideConsoleLine line;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // 只有「错误行 + 真能解析出位置」才做成可点。两者缺一都不给点击态，
    // 否则用户会反复点一行永远没反应的日志。
    final jumpable =
        line.isError && FideErrorLocation.parse(line.text) != null;

    final text = Text(
      line.text,
      style: fideText(
        11,
        height: 16 / 11,
        color: line.isError ? FideColors.danger : FideColors.inkSecondary,
      ),
    );

    if (!jumpable) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 1),
        child: text,
      );
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 1),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 2, right: 4),
                child: Icon(
                  Icons.open_in_new,
                  size: 10,
                  color: FideColors.danger,
                ),
              ),
              Expanded(child: text),
            ],
          ),
        ),
      ),
    );
  }
}
