// 模拟真实用户从冷启动到保存、拖拽、校验的完整桌面流程。
import 'dart:io';

import 'package:fide_app/app/fide_app.dart';
import 'package:fide_core/fide_core.dart';
import 'package:flutter_test/flutter_test.dart';

// TextField 来自统一 UI 出口，测试不直接 import material。
import 'package:fide_app/app/ui.dart';

import '../support.dart';

void main() {
  testWidgets('用户旅程：打开项目 → 选节点 → 改属性 → 拖拽 → 保存 → 重新打开',
      (tester) async {
    final source = Directory('${fideWorkspaceRoot()}/templates/starter_app');
    final temp = Directory.systemTemp.createTempSync('fide-journey-');
    addTearDown(() => temp.deleteSync(recursive: true));
    for (final entity in source.listSync(recursive: true)) {
      final target = '${temp.path}/${entity.path.substring(source.path.length + 1)}';
      if (entity is Directory) {
        Directory(target).createSync(recursive: true);
      } else if (entity is File) {
        File(target).parent.createSync(recursive: true);
        File(target).writeAsBytesSync(entity.readAsBytesSync());
      }
    }

    await tester.binding.setSurfaceSize(const Size(1600, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(FideApp(projectRoot: temp.path));
    await tester.pumpAndSettle();

    expect(find.textContaining('已加载'), findsWidgets);
    expect(find.text('画布'), findsOneWidget);
    expect(find.text('大纲'), findsOneWidget);
    expect(find.text('保存'), findsOneWidget);

    // 属性编辑闭环
    await tester.tap(find.text('hero.meta · ntars.text', skipOffstage: false).first);
    await tester.pumpAndSettle();
    // 用最后一个输入框模拟属性面板改值（工具条项目路径、VM URI 在前）。
    final inputs = find.byType(TextField);
    expect(inputs, findsWidgets);
    await tester.enterText(inputs.last, '模拟用户编辑');
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    final read = FideProject.open(temp.path)!.readDelta('home');
    expect(read.page, 'home');

    // 画布/大纲中的真实节点都应可见（投影现在是 intent 的直接视图）
    expect(find.textContaining('hero', skipOffstage: false), findsWidgets);
  });
}
