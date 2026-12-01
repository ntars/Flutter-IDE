// 按钮类物料（M4-02 第 4 步，按钮 7 个）的生成契约。
//
// 7 个：`FilledButton` / `ElevatedButton` / `OutlinedButton` / `TextButton` /
// `IconButton` / `SegmentedButton` / `FloatingActionButton`。
//
// 前四个的产物形状完全一样，所以用一张表逐个跑——手写四份一模一样的断言
// 只会让「漏了某一个」这件事更难发现。

import 'package:fide_core/fide_core.dart';
import 'package:test/test.dart';

FidePage _pageWith(List<FideNode> children) => FidePage(
  id: 'buttons',
  route: '/buttons',
  priority: 1,
  role: FidePageRole.landing,
  sections: [
    FideNode(
      id: 'root',
      kind: FideNodeKind.container,
      priority: 1,
      layout: const FideLayout(dir: FideLayoutDir.column, gap: 0),
      children: children,
    ),
  ],
);

String _emit(FideNode node) => FideCodegen(emitters: fideOfficialEmitters())
    .generate(
      FideIntent(version: 1, page: _pageWith([node])),
      FideDelta.empty('buttons'),
    )
    .first
    .source;

FideNode _leaf(String id, String widget, [Map<String, Object?> props = const {}]) =>
    FideNode(
      id: id,
      kind: FideNodeKind.leaf,
      widget: widget,
      foldTo: FideFoldTo.none,
      props: props,
    );

void main() {
  group('四种文字按钮：一个物料一个类名', () {
    const table = <String, String>{
      'ntars.button': 'FilledButton',
      'ntars.elevated_button': 'ElevatedButton',
      'ntars.outlined_button': 'OutlinedButton',
      'ntars.text_button': 'TextButton',
    };

    for (final entry in table.entries) {
      test('${entry.key} 生成 ${entry.value}', () {
        final source = _emit(
          _leaf('root.b', entry.key, {'label': '继续'}),
        );
        expect(source, contains('${entry.value}('));
        expect(source, contains('onPressed: () {}'));
        expect(source, contains("Text('继续')"));
      });
    }

    test('四个物料禁用时都写 onPressed: null', () {
      for (final id in table.keys) {
        final source = _emit(_leaf('root.b', id, {'label': 'x', 'enabled': false}));
        expect(source, contains('onPressed: null'), reason: id);
      }
    });
  });

  group('ntars.icon_button', () {
    test('图标与提示都落值', () {
      final source = _emit(
        _leaf('root.ib', 'ntars.icon_button', {
          'icon': 'edit',
          'tooltip': '编辑',
          'size': 'body/medium',
        }),
      );
      expect(source, contains('IconButton('));
      expect(source, contains('Icon(Icons.edit, size: 14.0)'));
      expect(source, contains("tooltip: '编辑'"));
    });

    test('没给提示时不编一个默认 tooltip', () {
      final source = _emit(_leaf('root.ib', 'ntars.icon_button', {'icon': 'close'}));
      expect(source.contains('tooltip:'), isFalse);
      expect(source, contains('Icon(Icons.close)'));
    });

    test('禁用时 onPressed 为 null', () {
      final source = _emit(
        _leaf('root.ib', 'ntars.icon_button', {'icon': 'close', 'enabled': false}),
      );
      expect(source, contains('onPressed: null'));
    });
  });

  group('ntars.segmented_button', () {
    test('段按下标生成 value，选中项写成常量集合', () {
      final source = _emit(
        _leaf('root.sb', 'ntars.segmented_button', {
          'segments': ['日', '周', '月'],
          'selected': 1,
        }),
      );
      expect(source, contains('SegmentedButton<int>('));
      expect(source, contains("ButtonSegment<int>(value: 0, label: Text('日'))"));
      expect(source, contains("ButtonSegment<int>(value: 2, label: Text('月'))"));
      expect(source, contains('selected: const {1}'));
    });

    test('选中下标越界时抛错，不生成一个永远没有选中态的按钮', () {
      expect(
        () => _emit(
          _leaf('root.sb', 'ntars.segmented_button', {
            'segments': ['日'],
            'selected': 3,
          }),
        ),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('没有段时抛错', () {
      expect(
        () => _emit(
          _leaf('root.sb', 'ntars.segmented_button', {'segments': <String>[]}),
        ),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('禁用时 onSelectionChanged 为 null', () {
      final source = _emit(
        _leaf('root.sb', 'ntars.segmented_button', {
          'segments': ['a'],
          'enabled': false,
        }),
      );
      expect(source, contains('onSelectionChanged: null'));
    });
  });

  group('ntars.fab', () {
    test('没给文字时是紧凑形态', () {
      final source = _emit(_leaf('root.fab', 'ntars.fab', {'icon': 'add'}));
      expect(source, contains('FloatingActionButton('));
      expect(source, contains('child: Icon(Icons.add)'));
      expect(source.contains('.extended'), isFalse);
    });

    test('给了文字时是 extended 形态', () {
      final source = _emit(
        _leaf('root.fab', 'ntars.fab', {'icon': 'add', 'label': '新建'}),
      );
      expect(source, contains('FloatingActionButton.extended('));
      expect(source, contains('icon: Icon(Icons.add)'));
      expect(source, contains("label: Text('新建')"));
    });

    test('禁用时 onPressed 为 null', () {
      final source = _emit(
        _leaf('root.fab', 'ntars.fab', {'icon': 'add', 'enabled': false}),
      );
      expect(source, contains('onPressed: null'));
    });
  });
}
