// IDE 通用能力：项目文件树、文本标签编辑与输出日志。
import 'dart:io';

import 'package:fide_app/app/shell_state.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

void main() {
  testWidgets('可切换项目文件树并编辑保存文本文件', (tester) async {
    final source = Directory('${fideWorkspaceRoot()}/templates/starter_app');
    final temp = Directory.systemTemp.createTempSync('fide-workspace-');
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

    final state = FideShellState(projectRoot: temp.path);
    addTearDown(state.dispose);
    expect(state.projectFiles, contains('design/intents/home.intent.yaml'));
    state.openTextFile('design/intents/home.intent.yaml');
    expect(state.activeTextTab, 0);
    expect(state.textTabs.single.content, contains('version: 1'));
    state.updateActiveText('${state.textTabs.single.content}\n# IDE 编辑测试\n');
    expect(state.textTabs.single.dirty, isTrue);
    expect(state.saveActiveText(), isTrue);
    expect(
      File('${temp.path}/design/intents/home.intent.yaml').readAsStringSync(),
      contains('# IDE 编辑测试'),
    );
    expect(state.textTabs.single.dirty, isFalse);

    // 快捷键背后的状态动作：撤销回到上次编辑前，重做恢复，保存后不丢改动。
    state.updateActiveText('${state.textTabs.single.content}\n# 第二次编辑\n');
    expect(state.undoActiveText(), isTrue);
    expect(state.textTabs.single.content, isNot(contains('# 第二次编辑')));
    expect(state.redoActiveText(), isTrue);
    expect(state.textTabs.single.content, contains('# 第二次编辑'));
    expect(state.saveActiveText(), isTrue);
    expect(
      File('${temp.path}/design/intents/home.intent.yaml').readAsStringSync(),
      contains('# 第二次编辑'),
    );

    // 脏标签不允许静默关闭；保存后才能关掉。
    state.updateActiveText('${state.textTabs.single.content}\n# 未保存\n');
    expect(state.closeTextTab(0), isFalse);
    expect(state.saveActiveText(), isTrue);
    expect(state.closeTextTab(0), isTrue);
    expect(state.textTabs, isEmpty);
  });
}
