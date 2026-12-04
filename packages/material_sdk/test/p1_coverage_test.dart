// R-FID-23 的机器判定（手册 §6.11.1 + §6.11.5）。
//
// 规则原文：`blocks/` 下每个物料的 `widget:` 字段值，必须能在 P1 表格里找到。
// 这条规则的用途是拦住「临时想到一个控件就加物料」——P1 是承诺交付的 60 个，
// 表外的控件要么进 P2/P3，要么先改手册，不能悄悄出现在 blocks/ 里。
//
// 名单逐字抄自手册 §6.11.1 的八行表格，分八组装，组名与表格第一列一致。
// 抄的时候不合并、不改写大小写：改一个字母这条断言就变成「自说自话」。

import 'dart:io';

import 'package:fide_material_sdk/fide_material_sdk.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

/// 手册 §6.11.1 的 P1 控件清单（Dart 类名，逐字）。
const Map<String, List<String>> p1Groups = {
  '按钮': [
    'ElevatedButton',
    'FilledButton',
    'OutlinedButton',
    'TextButton',
    'IconButton',
    'SegmentedButton',
    'FloatingActionButton',
  ],
  '输入': [
    'TextField',
    'TextFormField',
    'Checkbox',
    'CheckboxListTile',
    'Radio',
    'RadioListTile',
    'Switch',
    'SwitchListTile',
    'Slider',
  ],
  '选择': [
    'DropdownButton',
    'DropdownButtonFormField',
    'DropdownMenu',
    'RangeSlider',
    'SearchBar',
    'Autocomplete',
  ],
  '对话框与浮层': [
    'AlertDialog',
    'SimpleDialog',
    'Dialog',
    'BottomSheet',
    'SnackBar',
    'Tooltip',
  ],
  '导航': [
    'AppBar',
    'NavigationBar',
    'NavigationRail',
    'NavigationDrawer',
    'TabBar',
    'TabBarView',
    'BottomAppBar',
    'Stepper',
  ],
  '布局': [
    'Row',
    'Column',
    'Stack',
    'Wrap',
    'Container',
    'Padding',
    'Center',
    'Align',
    'SizedBox',
    'Divider',
  ],
  '数据展示': [
    'Text',
    'RichText',
    'Icon',
    'Image',
    'Card',
    'ListTile',
    'DataTable',
    'Chip',
  ],
  '反馈与状态': [
    'CircularProgressIndicator',
    'LinearProgressIndicator',
    'Badge',
    'MaterialBanner',
    'Placeholder',
    'RefreshIndicator',
  ],
};

/// P1 的 60 个控件名。
Set<String> get p1All => {
  for (final group in p1Groups.values) ...group,
};

/// 表内但 `blocks/` 里还没有物料 -> 待做；物料 widget 不在表内 -> 违规。
///
/// 返回的是违规清单（空表才合规）。抽成函数是为了能用假 registry 验证
/// 「它真的会报」——一条永远返回空表的检查等于没写。
List<String> p1Violations(Iterable<FideBlockSpec> specs) => [
  for (final spec in specs)
    if (!p1All.contains(spec.widget))
      '${spec.id} -> widget: ${spec.widget} 不在 §6.11.1 的 P1 表内',
];

String repoRoot() {
  var dir = Directory.current.absolute;
  while (true) {
    final pubspec = File(p.join(dir.path, 'pubspec.yaml'));
    if (pubspec.existsSync() &&
        pubspec.readAsStringSync().contains('workspace:')) {
      return dir.path;
    }
    final parent = dir.parent;
    if (parent.path == dir.path) {
      throw StateError('从 ${Directory.current.path} 向上找不到仓库根');
    }
    dir = parent;
  }
}

FideBlockSpec _fakeSpec({required String id, required String widget}) =>
    FideBlockRegistry.parseSpec('''
id: $id
version: 1.0.0
widget: $widget
slots: []
props: {}
responsive:
  ownsLayout: false
  minWidth: 1
a11y:
  role: group
  identifierStrategy: auto
''')!;

void main() {
  group('P1 名单自身的完整性（R-FID-23）', () {
    test('八个分组、合计 60 个、无重复', () {
      expect(p1Groups.length, 8);
      final flattened = [for (final g in p1Groups.values) ...g];
      expect(flattened.length, 60, reason: '七+九+六+六+八+十+八+六 = 60');
      expect(flattened.toSet().length, 60, reason: '列表里出现重名即是抄错');
    });

    test('每组数量与手册表格的「数量」列一致', () {
      expect(p1Groups['按钮']!.length, 7);
      expect(p1Groups['输入']!.length, 9);
      expect(p1Groups['选择']!.length, 6);
      expect(p1Groups['对话框与浮层']!.length, 6);
      expect(p1Groups['导航']!.length, 8);
      expect(p1Groups['布局']!.length, 10);
      expect(p1Groups['数据展示']!.length, 8);
      expect(p1Groups['反馈与状态']!.length, 6);
    });
  });

  group('仓库 blocks/ 与 P1 表的一致性', () {
    late FideBlockRegistry registry;

    setUpAll(() {
      registry = FideBlockRegistry.load(p.join(repoRoot(), 'blocks'));
    });

    test('没有表外物料（R-FID-23 的机器判定）', () {
      expect(p1Violations(registry.specs.values), isEmpty);
    });

    test('覆盖率与差集：58/60，差集 2 个（Row/Column 由 layout.dir 表达）', () {
      final landed = {
        for (final spec in registry.specs.values)
          if (p1All.contains(spec.widget)) spec.widget,
      };
      final missing = p1All.difference(landed);
      // 58/60：Row + Column 由 layout.dir (Flex) 表达，不在 blocks/ 中；其余 58 全部覆盖。
      expect(landed.length, 58, reason: '已落地 ${landed.toList()..sort()}');
      expect(missing.length, 2);
      // Row/Column 由 layout.dir (Flex) 表达，不在 blocks/ 中。
      expect(missing, containsAll(['Row', 'Column']));
      expect(missing.length + landed.length, 60);
    });
  });

  group('检查函数本身会报错（防止空转）', () {
    test('表外 widget 被列出', () {
      final violations = p1Violations([
        _fakeSpec(id: 'ntars.fake', widget: 'Spacer'),
      ]);
      expect(violations, hasLength(1));
      expect(violations.single, contains('Spacer'));
      expect(violations.single, contains('不在 §6.11.1 的 P1 表内'));
    });

    test('表内 widget 不报', () {
      expect(p1Violations([_fakeSpec(id: 'ntars.ok', widget: 'Row')]), isEmpty);
    });
  });
}
