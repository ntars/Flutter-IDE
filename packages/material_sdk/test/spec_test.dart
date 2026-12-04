// 物料协议测试（SDK-01）。
//
// 覆盖三件事：
// 1. `FidePropType.parse` 的八种类型 + 三种别名写法（手册 §6.3 表格 + §6.11
//    第 1 步补的 `list`）；
// 2. `FideBlockRegistry.parseSpec` 的拒绝路径——写坏一份物料不许拖垮整批；
// 3. 用仓库真实 `blocks/` 验证「协议声明 = 面板所见」，防止某类属性被
//    解析器静默丢弃（`type: enum` 曾经就是这种：spec 里写了，面板上没有）。

import 'dart:io';

import 'package:fide_design/fide_design.dart';
import 'package:fide_material_sdk/fide_material_sdk.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

/// 仓库根：从 cwd 向上找含 `VERSION` 的目录。
///
/// 手册 §3.2 要求在包目录里跑 `dart test`，所以 cwd 是 `packages/material_sdk`。
String _repoRoot() {
  var dir = Directory.current.absolute;
  while (true) {
    if (File(p.join(dir.path, 'VERSION')).existsSync()) return dir.path;
    final parent = dir.parent;
    if (parent.path == dir.path) {
      throw StateError('找不到仓库根：${Directory.current.path}');
    }
    dir = parent;
  }
}

/// 一份最小可解析的 spec。
String _spec({
  required String id,
  required String widget,
  String props = '',
  String slots = '[]',
}) =>
    '''
id: $id
version: 1.0.0
widget: $widget
slots: $slots
props:
$props
responsive:
  ownsLayout: false
  minWidth: 80
a11y:
  role: text
  identifierStrategy: auto
''';

void main() {
  group('属性类型解析（SDK-01）', () {
    test('八种类型按手册 §6.3 / §6.11 的写法都能解析', () {
      expect(FidePropType.parse('string'), FidePropType.string);
      expect(FidePropType.parse('int'), FidePropType.int);
      expect(FidePropType.parse('double'), FidePropType.double);
      expect(FidePropType.parse('bool'), FidePropType.bool);
      expect(FidePropType.parse('enum'), FidePropType.enumeration);
      expect(FidePropType.parse('token-ref'), FidePropType.tokenRef);
      expect(FidePropType.parse('block-ref'), FidePropType.blockRef);
      // §6.11 第 1 步补的第八种：`DataTable.columns` 这类 List 参数的前置。
      expect(FidePropType.parse('list'), FidePropType.list);
    });

    test('连字符与驼峰写法等价：tokenRef / token-ref 同一条路径', () {
      expect(FidePropType.parse('tokenRef'), FidePropType.tokenRef);
      expect(FidePropType.parse('blockRef'), FidePropType.blockRef);
      expect(FidePropType.parse('enumeration'), FidePropType.enumeration);
    });

    test('未知类型返回 null，不抛异常', () {
      expect(FidePropType.parse('color'), isNull);
      expect(FidePropType.parse(''), isNull);
      expect(FidePropType.parse('string[]'), isNull);
    });

    test('类型总数必须是八：第七种之后只允许手册点名的 list', () {
      // 这个断言的作用是拦截「随手加类型」。手册 §6.11 第 1 步点名要 `list`，
      // 于是上限从七改到八；再往上加必须先改手册，否则生成器分支会失控。
      expect(FidePropType.values.length, 8);
    });
  });

  group('spec 解析与拒绝（SDK-02）', () {
    test('完整 spec 的字段逐一落到强类型对象上', () {
      final spec = FideBlockRegistry.parseSpec(
        _spec(
          id: 'ntars.text',
          widget: 'Text',
          slots: '[]',
          props: '''
  value:
    type: string
    required: true
    group: content
  style:
    type: token-ref
    group: appearance
  maxLines:
    type: int
    min: 1
    max: 20
    default: 2
    group: behavior
  overflow:
    type: enum
    values: [clip, ellipsis, fade]
    default: ellipsis
    group: behavior
''',
        ),
      )!;

      expect(spec.id, 'ntars.text');
      expect(spec.version, '1.0.0');
      expect(spec.widget, 'Text');
      expect(spec.isLeaf, isTrue);
      expect(spec.props.keys, ['value', 'style', 'maxLines', 'overflow']);
      expect(spec.props['value']!.required, isTrue);
      expect(spec.props['style']!.type, FidePropType.tokenRef);
      expect(spec.props['maxLines']!.min, 1);
      expect(spec.props['maxLines']!.max, 20);
      expect(spec.props['maxLines']!.defaultValue, 2);
      expect(spec.props['maxLines']!.group, FidePropGroup.behavior);
      expect(spec.props['overflow']!.type, FidePropType.enumeration);
      expect(spec.props['overflow']!.values, ['clip', 'ellipsis', 'fade']);
      expect(spec.responsive.minWidth, 80);
      expect(spec.a11y.role, 'text');
      expect(spec.tokenRefProps, ['style']);
    });

    test('拒绝：非法 YAML', () {
      expect(FideBlockRegistry.parseSpec('id: [unclosed'), isNull);
    });

    test('拒绝：顶层不是映射', () {
      expect(FideBlockRegistry.parseSpec('- a\n- b\n'), isNull);
    });

    test('拒绝：缺 id', () {
      expect(
        FideBlockRegistry.parseSpec('widget: Text\nprops: {}\n'),
        isNull,
      );
    });

    test('拒绝：缺 widget', () {
      expect(FideBlockRegistry.parseSpec('id: ntars.x\nprops: {}\n'), isNull);
    });

    test('拒绝：id 不是字符串', () {
      expect(FideBlockRegistry.parseSpec('id: 42\nwidget: Text\n'), isNull);
    });

    test('坏属性被跳过，好属性照常保留（第三方写坏一个属性不拖垮物料）', () {
      final spec = FideBlockRegistry.parseSpec(
        _spec(
          id: 'ntars.mixed',
          widget: 'Text',
          props: '''
  good:
    type: string
  bad:
    type: color
''',
        ),
      )!;
      expect(spec.props.keys, ['good']);
    });

    test('slots 非空即容器，空即叶子', () {
      final leaf = FideBlockRegistry.parseSpec(
        _spec(id: 'a.leaf', widget: 'Text'),
      )!;
      final box = FideBlockRegistry.parseSpec(
        _spec(id: 'a.box', widget: 'Column', slots: '[children]'),
      )!;
      expect(leaf.isLeaf, isTrue);
      expect(box.isLeaf, isFalse);
      expect(box.slots, ['children']);
    });

    test('缺 responsive / a11y 时给安全默认值，不崩', () {
      final spec = FideBlockRegistry.parseSpec(
        'id: a.min\nwidget: Text\nprops: {}\n',
      )!;
      expect(spec.responsive.ownsLayout, isFalse);
      expect(spec.responsive.minWidth, 0);
      expect(spec.a11y.role, 'unknown');
      expect(spec.a11y.identifierStrategy, 'auto');
    });
  });

  group('物料库加载（SDK-03）', () {
    test('目录不存在返回空注册表而不是抛异常', () {
      final registry = FideBlockRegistry.load(
        p.join(Directory.systemTemp.path, 'fide-not-exists-${DateTime.now().microsecond}'),
      );
      expect(registry.specs, isEmpty);
      expect(registry.byId('ntars.text'), isNull);
    });

    test('仓库 blocks/ 加载出 58 个物料，且 text 的四个属性全在', () {
      final root = p.join(_repoRoot(), 'blocks');
      final registry = FideBlockRegistry.load(root);

      expect(
        registry.specs.length,
        58,
        reason: 'alert_dialog / align / app_bar / autocomplete / badge / '
            'banner / bottom_app_bar / bottom_sheet / button / card / center / '
            'checkbox / checkboxlisttile / chip / circular_progress_indicator / '
            'container / datatable / dialog / divider / dropdown_button / '
            'dropdown_button_form_field / dropdown_menu / elevated_button / '
            'fab / icon / icon_button / image / linear_progress_indicator / '
            'listtile / navigation_bar / navigation_drawer / navigation_rail / '
            'outlined_button / padding / placeholder / radio / radiolisttile / '
            'range_slider / refresh_indicator / richtext / search_bar / '
            'segmented_button / simple_dialog / sizedbox / slider / stack / '
            'stepper / switch / switchlisttile / tab_bar / tab_bar_view / '
            'text / text_button / textfield / textformfield / tooltip / wrap',
      );
      expect(registry.leaves.map((s) => s.id).toSet(), {
        'ntars.dropdown_menu',
        'ntars.radiolisttile',
        'ntars.segmented_button',
        'ntars.radio',
        'ntars.search_bar',
        'ntars.autocomplete',
        'ntars.tab_bar',
        'ntars.snackbar',
        'ntars.listtile',
        'ntars.chip',
        'ntars.navigation_rail',
        'ntars.sizedbox',
        'ntars.fab',
        'ntars.checkbox',
        'ntars.textfield',
        'ntars.icon_button',
        'ntars.slider',
        'ntars.stepper',
        'ntars.dropdown_button',
        'ntars.app_bar',
        'ntars.image',
        'ntars.dialog',
        'ntars.alert_dialog',
        'ntars.range_slider',
        'ntars.simple_dialog',
        'ntars.button',
        'ntars.navigation_bar',
        'ntars.divider',
        'ntars.text_button',
        'ntars.checkboxlisttile',
        'ntars.textformfield',
        'ntars.switch',
        'ntars.dropdown_button_form_field',
        'ntars.placeholder',
        'ntars.richtext',
        'ntars.circular_progress_indicator',
        'ntars.text',
        'ntars.icon',
        'ntars.navigation_drawer',
        'ntars.elevated_button',
        'ntars.switchlisttile',
        'ntars.datatable',
        'ntars.outlined_button',
        'ntars.banner',
        'ntars.linear_progress_indicator',
      });
      expect(registry.containers.map((s) => s.id).toSet(), {
        'ntars.refresh_indicator',
        'ntars.bottom_app_bar',
        'ntars.tooltip',
        'ntars.card',
        'ntars.center',
        'ntars.container',
        'ntars.align',
        'ntars.wrap',
        'ntars.padding',
        'ntars.stack',
        'ntars.tab_bar_view',
        'ntars.bottom_sheet',
        'ntars.badge',
      });

      // `overflow` 是 `type: enum`：曾因 parse 不认枚举别名被静默丢弃。
      final text = registry.byId('ntars.text')!;
      expect(text.props.keys, containsAll(['value', 'style', 'maxLines', 'overflow']));
      expect(text.props['overflow']!.type, FidePropType.enumeration);
      expect(text.tokensFor('style'), FideTokens.all.keys.toList());
      expect(text.tokensFor('value'), isEmpty);
      expect(text.isTokenRef('style'), isTrue);
      expect(text.isTokenRef('value'), isFalse);
    });

    test('单份坏 spec 不阻断其余物料加载', () {
      final temp = Directory.systemTemp.createTempSync('fide-blocks-');
      addTearDown(() => temp.deleteSync(recursive: true));

      Directory(p.join(temp.path, 'good')).createSync();
      File(p.join(temp.path, 'good', 'spec.yaml')).writeAsStringSync(
        _spec(id: 'a.good', widget: 'Text'),
      );
      Directory(p.join(temp.path, 'broken')).createSync();
      File(p.join(temp.path, 'broken', 'spec.yaml'))
          .writeAsStringSync('id: [unclosed');

      final registry = FideBlockRegistry.load(temp.path);
      expect(registry.specs.keys, ['a.good']);
    });
  });
}
