// 选择类与对话框/浮层类物料（M4-02 第 5 步）的生成契约。
//
// 选择 6 个：`DropdownButton` / `DropdownButtonFormField` / `DropdownMenu` /
// `RangeSlider` / `SearchBar` / `Autocomplete`。
// 浮层 6 个：`AlertDialog` / `SimpleDialog` / `Dialog` / `BottomSheet` /
// `SnackBar` / `Tooltip`。
//
// 这里最值得守的两条边界：
// 1. 下拉的选中值必须是候选之一（Flutter 断言崩溃，画布看不出来）；
// 2. `Autocomplete` 的 `optionsBuilder` 是**真闭包**，会按输入过滤，而不是
//    永远返回空列表的摆设。

import 'package:fide_core/fide_core.dart';
import 'package:test/test.dart';

FidePage _pageWith(List<FideNode> children) => FidePage(
  id: 'select',
  route: '/select',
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
      FideDelta.empty('select'),
    )
    .first
    .source;

/// 拼接全部片段：容器型物料的产物是「外层 section + 内层节点」两段，
/// 只取 `.first` 会拿到外层 `Column`，断言永远看不到节点本身。
String _emitAll(FideNode node) => FideCodegen(emitters: fideOfficialEmitters())
    .generate(
      FideIntent(version: 1, page: _pageWith([node])),
      FideDelta.empty('select'),
    )
    .map((fragment) => fragment.source)
    .join('\n');

FideNode _leaf(String id, String widget, [Map<String, Object?> props = const {}]) =>
    FideNode(
      id: id,
      kind: FideNodeKind.leaf,
      widget: widget,
      foldTo: FideFoldTo.none,
      props: props,
    );

FideNode _container(
  String id,
  String widget,
  Map<String, Object?> props, [
  List<FideNode> children = const [],
]) => FideNode(
  id: id,
  kind: FideNodeKind.container,
  widget: widget,
  foldTo: FideFoldTo.none,
  props: props,
  layout: const FideLayout(dir: FideLayoutDir.column, gap: 0),
  children: children,
);

FideNode _text(String id) => FideNode(
  id: id,
  kind: FideNodeKind.leaf,
  widget: 'ntars.text',
  foldTo: FideFoldTo.none,
  props: const {'value': '内容', 'style': 'body/medium'},
);

void main() {
  group('ntars.dropdown_button', () {
    test('候选与选中值都落值', () {
      final source = _emit(
        _leaf('root.dd', 'ntars.dropdown_button', {
          'items': ['早', '中', '晚'],
          'value': '中',
        }),
      );
      expect(source, contains('DropdownButton<String>('));
      expect(source, contains("DropdownMenuItem<String>(value: '中', child: Text('中'))"));
      expect(source, contains("value: '中'"));
    });

    test('没给选中值时是 null，不是空字符串', () {
      final source = _emit(
        _leaf('root.dd', 'ntars.dropdown_button', {'items': ['a']}),
      );
      expect(source, contains('value: null'));
    });

    test('选中值不在候选里时抛错', () {
      expect(
        () => _emit(
          _leaf('root.dd', 'ntars.dropdown_button', {
            'items': ['a', 'b'],
            'value': 'c',
          }),
        ),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('候选为空时抛错', () {
      expect(
        () => _emit(
          _leaf('root.dd', 'ntars.dropdown_button', {'items': <String>[]}),
        ),
        throwsA(isA<ArgumentError>()),
      );
    });
  });

  group('ntars.dropdown_button_form_field', () {
    test('标签进 decoration，选中值进 initialValue', () {
      final source = _emit(
        _leaf('root.dff', 'ntars.dropdown_button_form_field', {
          'items': ['是', '否'],
          'value': '否',
          'label': '是否启用',
        }),
      );
      expect(source, contains('DropdownButtonFormField<String>('));
      expect(source, contains("initialValue: '否'"));
      expect(source, contains("labelText: '是否启用'"));
    });
  });

  group('ntars.dropdown_menu', () {
    test('entries 与初始选中都落值', () {
      final source = _emit(
        _leaf('root.dm', 'ntars.dropdown_menu', {
          'items': ['A', 'B'],
          'initialSelection': 'B',
          'width': 'space/5',
        }),
      );
      expect(source, contains('DropdownMenu<String>('));
      expect(source, contains("DropdownMenuEntry<String>(value: 'B', label: 'B')"));
      expect(source, contains("initialSelection: 'B'"));
      expect(source, contains('width: 24.0'));
    });
  });

  group('ntars.range_slider', () {
    test('缺省区间是 0.2..0.8', () {
      final source = _emit(_leaf('root.rs', 'ntars.range_slider'));
      expect(source, contains('RangeValues(0.2, 0.8)'));
    });

    test('起点大于终点时抛错', () {
      expect(
        () => _emit(
          _leaf('root.rs', 'ntars.range_slider', {'start': 0.9, 'end': 0.3}),
        ),
        throwsA(isA<ArgumentError>()),
      );
    });
  });

  group('ntars.search_bar', () {
    test('提示与图标都落值', () {
      final source = _emit(
        _leaf('root.sb', 'ntars.search_bar', {
          'hint': '搜索文档',
          'leadingIcon': 'search',
        }),
      );
      expect(source, contains('SearchBar('));
      expect(source, contains("hintText: '搜索文档'"));
      expect(source, contains('leading: Icon(Icons.search)'));
    });

    test('禁用时写 enabled: false，缺省不写', () {
      final disabled = _emit(
        _leaf('root.sb', 'ntars.search_bar', {'enabled': false}),
      );
      expect(disabled, contains('enabled: false'));
      final normal = _emit(_leaf('root.sb', 'ntars.search_bar'));
      expect(normal.contains('enabled:'), isFalse);
    });
  });

  group('ntars.autocomplete', () {
    test('给了候选就生成按输入过滤的真闭包', () {
      final source = _emit(
        _leaf('root.ac', 'ntars.autocomplete', {
          'hint': '城市',
          'options': ['北京', '上海'],
        }),
      );
      expect(source, contains('Autocomplete<String>('));
      expect(source, contains('final query = textEditingValue.text.trim().toLowerCase();'));
      expect(source, contains("'北京'"));
      expect(source, contains('.where('));
    });

    test('没有候选时退回空列表，但仍保留 fieldViewBuilder', () {
      final source = _emit(_leaf('root.ac', 'ntars.autocomplete'));
      expect(source, contains('optionsBuilder: (textEditingValue) => const <String>[],'));
      expect(source, contains('fieldViewBuilder:'));
    });
  });

  group('ntars.alert_dialog', () {
    test('标题、正文、确认按钮都生成', () {
      final source = _emit(
        _leaf('root.ad', 'ntars.alert_dialog', {
          'title': '删除？',
          'content': '删除后不可恢复',
          'confirmLabel': '删除',
        }),
      );
      expect(source, contains('AlertDialog('));
      expect(source, contains("title: Text('删除？')"));
      expect(source, contains("content: Text('删除后不可恢复')"));
      expect(source, contains("child: Text('删除')"));
    });

    test('不给确认文字时给「确定」', () {
      final source = _emit(
        _leaf('root.ad', 'ntars.alert_dialog', {'title': 't'}),
      );
      expect(source, contains("child: Text('确定')"));
    });
  });

  group('ntars.simple_dialog', () {
    test('每个选项一个 SimpleDialogOption', () {
      final source = _emit(
        _leaf('root.sd', 'ntars.simple_dialog', {
          'title': '选择',
          'options': ['A', 'B'],
        }),
      );
      expect(source, contains('SimpleDialog('));
      expect(source, contains("child: Text('A')"));
      expect(source, contains("child: Text('B')"));
    });

    test('没有选项时抛错', () {
      expect(
        () => _emit(
          _leaf('root.sd', 'ntars.simple_dialog', {'options': <String>[]}),
        ),
        throwsA(isA<ArgumentError>()),
      );
    });
  });

  group('ntars.dialog', () {
    test('内容与默认内边距', () {
      final source = _emit(
        _leaf('root.dl', 'ntars.dialog', {'content': '说明'}),
      );
      expect(source, contains('Dialog('));
      expect(source, contains('EdgeInsets.all(16.0)'));
      expect(source, contains("Text('说明')"));
    });
  });

  group('ntars.bottom_sheet', () {
    test('静态可构造：onClosing + builder + 子节点', () {
      final source = _emitAll(
        _container('root.bs', 'ntars.bottom_sheet', const {}, [_text('root.bs.t')]),
      );
      expect(source, contains('BottomSheet('));
      expect(source, contains('onClosing: () {}'));
      expect(source, contains('builder: (context) => Padding('));
      // `ntars.text` 的产物是多行 `Text(\n  '内容',\n  …)`，所以只查字面量。
      expect(source, contains("'内容'"));
    });
  });

  group('ntars.snackbar', () {
    test('文字与动作按钮', () {
      final source = _emit(
        _leaf('root.sn', 'ntars.snackbar', {
          'message': '已保存',
          'actionLabel': '撤销',
        }),
      );
      expect(source, contains('SnackBar('));
      expect(source, contains("content: Text('已保存')"));
      expect(source, contains("label: '撤销'"));
    });

    test('没有动作文字时不生成 action', () {
      final source = _emit(
        _leaf('root.sn', 'ntars.snackbar', {'message': 'x'}),
      );
      expect(source.contains('action:'), isFalse);
    });
  });

  group('ntars.tooltip', () {
    test('文字、方向与子节点', () {
      final source = _emitAll(
        _container('root.tp', 'ntars.tooltip', const {
          'message': '删除此项',
          'placement': 'bottom',
        }, [_text('root.tp.t')]),
      );
      expect(source, contains('Tooltip('));
      expect(source, contains("message: '删除此项'"));
      expect(source, contains('TooltipPlacement.bottom'));
      expect(source, contains("'内容'"));
    });
  });
}