// 外壳冒烟测试：验证真实意图数据能加载并驱动五个面板。
import 'package:fide_app/app/fide_app.dart';
import 'package:fide_app/app/ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

void main() {
  testWidgets('加载模板项目后显示真实节点与同步率', (tester) async {
    // 桌面窗口下限是 1100；测试默认 800x600，会进窄窗降级，面板本就不该出现。
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final root = '${fideWorkspaceRoot()}/templates/starter_app';
    await tester.pumpWidget(FideApp(projectRoot: root));
    await tester.pumpAndSettle();

    expect(
      find.text('hero · container', skipOffstage: false),
      findsNWidgets(2),
      reason: '大纲与源码投影画布各展示一次同一节点。',
    );
    expect(find.text('同步率'), findsOneWidget);
    expect(find.text('冲突'), findsOneWidget);

    await tester.tap(find.text('同步率'));
    await tester.pumpAndSettle();
    expect(find.textContaining('覆盖层共'), findsOneWidget);
  });

  testWidgets('窄窗给出可操作提示而不是挤坏布局', (tester) async {
    tester.view.physicalSize = const Size(800, 600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final root = '${fideWorkspaceRoot()}/templates/starter_app';
    await tester.pumpWidget(FideApp(projectRoot: root));
    await tester.pumpAndSettle();

    expect(find.textContaining('窗口至少'), findsOneWidget);
    expect(find.text('大纲'), findsNothing);
  });
}
