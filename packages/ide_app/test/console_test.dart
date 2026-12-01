// 调试面版的渲染契约（M5-02 第 4、5 条的前置）。
//
// 这里不启动真实进程（那属于运行期验收，见 PROGRESS「待目标环境验证」），
// 只锁两件能确定性断言的事：
//   1. stderr 行必须是 danger 色，stdout 行不是；
//   2. 能解析出 `file:line:col` 的行才可点，解析不出的行点不动。

import 'package:fide_app/app/shell_state.dart';
import 'package:fide_app/app/tokens.dart';
import 'package:fide_app/terminal_panel/terminal_panel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _host(List<FideConsoleLine> lines, {bool Function(FideConsoleLine)? onJump}) =>
    MaterialApp(
      home: Scaffold(
        body: ConsoleView(
          lines: lines,
          onJump: onJump ?? (_) => true,
        ),
      ),
    );

/// 取所有 Text 的颜色（按渲染顺序）。
List<Color?> _colors(WidgetTester tester) => tester
    .widgetList<Text>(find.byType(Text))
    .map((t) => t.style?.color)
    .toList();

void main() {
  group('控制台渲染（M5-02）', () {
    testWidgets('stderr 行是 danger 色，stdout 行不是', (tester) async {
      await tester.pumpWidget(
        _host(const [
          FideConsoleLine('Building macOS application...'),
          FideConsoleLine('Error: Undefined name x', isError: true),
        ]),
      );

      final colors = _colors(tester);
      expect(colors[0], FideColors.inkSecondary);
      expect(colors[1], FideColors.danger);
      expect(colors[0] == colors[1], isFalse, reason: '两路必须能一眼分开');
    });

    testWidgets('错误行可解析出位置时出现跳转入口', (tester) async {
      await tester.pumpWidget(
        _host(const [
          FideConsoleLine('error lib/main.dart:12:5: Undefined name', isError: true),
        ]),
      );
      expect(find.byIcon(Icons.open_in_new), findsOneWidget);
      expect(find.byType(InkWell), findsOneWidget);
    });

    testWidgets('解析不出位置的行不做成可点：点得动却无反应更糟', (tester) async {
      await tester.pumpWidget(
        _host(const [
          FideConsoleLine('Error: 构建失败（没有文件位置）', isError: true),
          FideConsoleLine('stdout 里出现 lib/x.dart:3:1 也不算错误行'),
        ]),
      );
      expect(find.byIcon(Icons.open_in_new), findsNothing);
      expect(find.byType(InkWell), findsNothing);
    });

    testWidgets('点击错误行把该行回传给调用方', (tester) async {
      final tapped = <String>[];
      await tester.pumpWidget(
        _host(
          const [FideConsoleLine('lib/main.dart:42:2: oops', isError: true)],
          onJump: (line) {
            tapped.add(line.text);
            return true;
          },
        ),
      );
      await tester.tap(find.byType(InkWell));
      await tester.pump();
      expect(tapped, ['lib/main.dart:42:2: oops']);
    });

    testWidgets('空控制台给出可执行提示，而不是一片空白', (tester) async {
      await tester.pumpWidget(_host(const []));
      expect(find.textContaining('点「运行」'), findsOneWidget);
    });
  });

  group('外壳控制台的运行与停止状态（M5-02 ①②）', () {
    test('没有项目时点运行只写状态，不抛异常', () async {
      final state = FideShellState(projectRoot: '');
      await state.runApp();
      expect(state.status, '未打开项目，不能运行');
      expect(state.appRunning, isFalse);
      expect(state.consoleLines.single.text, contains('未打开项目'));
    });

    test('没有实例时点停止只写状态', () async {
      final state = FideShellState(projectRoot: '');
      await state.stopApp();
      expect(state.status, '没有运行中的实例');
      expect(state.appRunning, isFalse);
    });

    test('clearConsole 清空两路缓冲', () {
      final state = FideShellState(projectRoot: '');
      expect(state.consoleLines, isEmpty);
      state.clearConsole();
      expect(state.consoleLines, isEmpty);
      expect(state.consoleOutput, '');
    });
  });
}
