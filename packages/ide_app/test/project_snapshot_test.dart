// 纯逻辑测试：快照层从 intent + delta 派生真实数据，且写回链路闭环。
import 'dart:io';

import 'package:fide_app/app/shell_state.dart';
import 'package:fide_core/fide_core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

void main() {
  test('切换断点、校验自检与冲突保留侧均可执行', () {
    final root = '${fideWorkspaceRoot()}/templates/starter_app';
    final state = FideShellState(projectRoot: root);
    addTearDown(state.dispose);

    final baseStyle = state.page!.delta
        .pick('hero.title', 'compact', 'props.style')?.value;
    state.setBreakpoint('medium');
    expect(state.breakpoint, 'medium');
    // medium 档现有覆盖使用合法令牌 display/medium。
    expect(
      state.page!.delta.pick('hero.title', 'medium', 'props.style')?.value,
      isNull,
    );
    expect(
      state.page!.delta.pick('hero.title', 'compact', 'props.style')!.value,
      baseStyle,
    );
    state.verifyBuild();
    expect(state.status, contains('校验通过'));

    final conflict = state.page!.conflicts.first;
    state.acceptMine(conflict);
    expect(state.status, contains('保留'));
    expect(state.page!.delta.overrides, isNotEmpty);
  });

  test('页面快照包含真实节点、覆盖与指标', () {
    final root = '${fideWorkspaceRoot()}/templates/starter_app';
    final state = FideShellState(projectRoot: root);
    addTearDown(state.dispose);

    final page = state.page;
    expect(page, isNotNull);
    expect(page!.intent.page.id, 'home');
    expect(page.intent.page.walk().length, 6);
    expect(page.delta.overrides, isNotEmpty);
    expect(page.metrics.total, greaterThan(0));
    expect(page.node('hero.title'), isNotNull);
    expect(state.status, contains('已加载'));
  });

  test('编辑属性 -> 保存 delta -> 重新打开后仍是同一个有效值', () {
    final workspace = fideWorkspaceRoot();
    final source = Directory('$workspace/templates/starter_app');
    final temp = Directory.systemTemp.createTempSync('fide-shell-');
    addTearDown(() => temp.deleteSync(recursive: true));
    for (final entity in source.listSync(recursive: true)) {
      final target = '${temp.path}/${entity.path.substring(source.path.length + 1)}';
      if (entity is Directory) {
        Directory(target).createSync(recursive: true);
      } else if (entity is File) {
        File(target).writeAsBytesSync(entity.readAsBytesSync());
        File(target).createSync(recursive: true);
      }
    }

    final state = FideShellState(projectRoot: temp.path);
    addTearDown(state.dispose);
    state.selectNode('hero.meta');
    state.setOverride(
      nodeId: 'hero.meta',
      path: 'props.value',
      value: '已编辑的文字',
    );
    expect(state.hasUnsavedChanges, isTrue);
    expect(state.status, contains('未保存'));
    state.saveChanges();
    expect(state.hasUnsavedChanges, isFalse);

    final written = FideProject.open(temp.path)!.readDelta('home');
    expect(written.pick('hero.meta', 'expanded', 'props.value')!.value, '已编辑的文字');

    state.loadPage('home');
    final effective = FideCodegen.resolve(
      nodeId: 'hero.meta',
      breakpoint: 'expanded',
      path: 'props.value',
      base: '上次登录 3 天前',
      delta: state.page!.delta,
    ).effective;
    expect(effective, '已编辑的文字');
  });

  test('画布拖拽移动节点后保存 intent 并重新加载', () {
    final workspace = fideWorkspaceRoot();
    final source = Directory('$workspace/templates/starter_app');
    final temp = Directory.systemTemp.createTempSync('fide-move-');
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
    final originalParent = _parentOf(state.page!, 'hero.title');
    state.moveNode('hero.title', 'features', 0);
    expect(state.hasIntentChanges, isTrue);
    expect(state.page!.intent.page.walk().length, 6);
    expect(_parentOf(state.page!, 'hero.title'), 'features');
    expect(state.page!.node('hero.title'), isNotNull);
    state.saveChanges();
    expect(state.hasUnsavedChanges, isFalse);

    final reopened = FideShellState(projectRoot: temp.path);
    addTearDown(reopened.dispose);
    expect(_parentOf(reopened.page!, 'hero.title'), 'features');
    expect(reopened.page!.intent.page.walk().length, 6);
    expect(originalParent, isNot('features'));
  });

  test('通过物料新增节点后保存 intent 并重新加载', () {
    final workspace = fideWorkspaceRoot();
    final source = Directory('$workspace/templates/starter_app');
    final temp = Directory.systemTemp.createTempSync('fide-add-');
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
    final added = state.addNode(
      parentId: 'hero',
      nodeId: 'hero.extra',
      blockId: 'ntars.text',
    );
    expect(added, isTrue);
    expect(state.selectedNodeId, 'hero.extra');
    expect(state.page!.intent.page.walk().length, 7);
    state.saveChanges();
    final reopened = FideShellState(projectRoot: temp.path);
    addTearDown(reopened.dispose);
    expect(reopened.page!.node('hero.extra'), isNotNull);
    expect(reopened.page!.intent.page.walk().length, 7);
  });

  test('回收覆盖后保存使节点回到基线', () {
    final workspace = fideWorkspaceRoot();
    final source = Directory('$workspace/templates/starter_app');
    final temp = Directory.systemTemp.createTempSync('fide-clear-');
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
    state.clearNodeOverrides('hero.title');
    state.saveChanges();
    final delta = FideProject.open(temp.path)!.readDelta('home');
    expect(delta.pick('hero.title', 'compact', 'props.style'), isNull);
    expect(delta.pick('hero', 'expanded', 'layout.dir')!.value, 'row');
  });
}

String _parentOf(FidePageSnapshot page, String childId) {
  String? parent;
  void visit(FideNode node, String? ancestor) {
    if (node.children.any((c) => c.id == childId)) parent = node.id;
    for (final child in node.children) {
      visit(child, node.id);
    }
  }
  for (final section in page.intent.page.sections) {
    visit(section, null);
  }
  return parent ?? '';
}
