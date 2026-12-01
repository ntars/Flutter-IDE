// list 型属性（手册 §6.11 第 1 步）：spec 声明 + 面板输入转值。
//
// 这两段在物料协议层，不需要 Flutter，所以用 `dart test` 验证。

import 'package:fide_material_sdk/fide_material_sdk.dart';
import 'package:test/test.dart';

void main() {
  group('spec 解析 list（M4-02 第 1 步）', () {
    const yaml = '''
id: ntars.demo_table
widget: DataTable
version: 0.1.0
props:
  columns:
    type: list
    items: string
    group: content
  caption:
    type: string
''';

    test('type: list + items: string 解析成 list 型', () {
      final spec = FideBlockRegistry.parseSpec(yaml)!;
      final columns = spec.props['columns']!;
      expect(columns.type, FidePropType.list);
      expect(columns.items, FidePropType.string);
    });

    test('非 list 型没有 items', () {
      final spec = FideBlockRegistry.parseSpec(yaml)!;
      expect(spec.props['caption']!.items, isNull);
      expect(spec.props['caption']!.type, FidePropType.string);
    });

    test('items 写错不猜：留 null，交给校验器按 list<string> 缺省处理', () {
      final spec = FideBlockRegistry.parseSpec('''
id: ntars.x
widget: X
version: 0.1.0
props:
  tags:
    type: list
    items: widget
''')!;
      expect(spec.props['tags']!.type, FidePropType.list);
      expect(spec.props['tags']!.items, isNull);
    });
  });

  group('面板编辑 list（M4-02 第 1 步）', () {
    test('逗号切分并去空白、丢空项', () {
      expect(
        commitPropText(
          type: FidePropType.list,
          baseValue: const <String>[],
          raw: ' 姓名 , 年龄 ,, 城市 ',
        ),
        ['姓名', '年龄', '城市'],
      );
    });

    test('全空输入得到空列表', () {
      expect(
        commitPropText(
          type: FidePropType.list,
          baseValue: const <String>['x'],
          raw: '   ',
        ),
        isEmpty,
      );
    });

    test('其他类型不受影响：int 解析失败回落到基线', () {
      expect(commitPropText(type: FidePropType.int, baseValue: 3, raw: 'abc'), 3);
      expect(commitPropText(type: FidePropType.int, baseValue: 3, raw: '7'), 7);
    });
  });
}
