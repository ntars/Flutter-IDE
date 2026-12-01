// 输入类物料（M4-02 第 4 步，输入 9 个）的生成契约。
//
// 9 个：`TextField` / `TextFormField` / `Checkbox` / `CheckboxListTile` /
// `Radio` / `RadioListTile` / `Switch` / `SwitchListTile` / `Slider`。
//
// 共同边界：只表达**外观与初始值**，不表达回调。所以断言里既验
// 「参数落到位」，也验「禁用时 onChanged 是 null」——生成一个空闭包会让
// 人以为状态已经被记录，这是比缺功能更贵的错误。

import 'package:fide_core/fide_core.dart';
import 'package:test/test.dart';

FidePage _pageWith(List<FideNode> children) => FidePage(
  id: 'inputs',
  route: '/inputs',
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
      FideDelta.empty('inputs'),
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
  group('ntars.textfield', () {
    test('提示与标签合成 InputDecoration', () {
      final source = _emit(
        _leaf('root.tf', 'ntars.textfield', {'hint': '请输入邮箱', 'label': '邮箱'}),
      );
      expect(source, contains('TextField('));
      expect(source, contains("hintText: '请输入邮箱'"));
      expect(source, contains("labelText: '邮箱'"));
    });

    test('一个提示都没给时退回 const 简写，不留空参数', () {
      final source = _emit(_leaf('root.tf', 'ntars.textfield'));
      expect(source, contains('const TextField()'));
    });

    test('密码框与多行参数落值', () {
      final source = _emit(
        _leaf('root.tf', 'ntars.textfield', {
          'obscure': true,
          'maxLines': 3,
        }),
      );
      expect(source, contains('obscureText: true'));
      expect(source, contains('maxLines: 3'));
    });

    test('禁用时写 enabled: false', () {
      final source = _emit(
        _leaf('root.tf', 'ntars.textfield', {'enabled': false}),
      );
      expect(source, contains('enabled: false'));
    });
  });

  group('ntars.textformfield', () {
    test('初始值写进 initialValue', () {
      final source = _emit(
        _leaf('root.tff', 'ntars.textformfield', {
          'hint': '手机号',
          'initialValue': '138',
        }),
      );
      expect(source, contains('TextFormField('));
      expect(source, contains("initialValue: '138'"));
    });

    test('不生成 validator：物料协议表达不了回调', () {
      final source = _emit(
        _leaf('root.tff', 'ntars.textformfield', {'hint': 'x'}),
      );
      expect(source.contains('validator:'), isFalse);
    });
  });

  group('ntars.checkbox / ntars.checkboxlisttile', () {
    test('复选框值落值，勾选为 true', () {
      final source = _emit(
        _leaf('root.cb', 'ntars.checkbox', {'value': true}),
      );
      expect(source, contains('Checkbox('));
      expect(source, contains('value: true'));
      expect(source, contains('onChanged: (value) {}'));
    });

    test('三态与禁用', () {
      final source = _emit(
        _leaf('root.cb', 'ntars.checkbox', {'tristate': true, 'enabled': false}),
      );
      expect(source, contains('tristate: true'));
      expect(source, contains('onChanged: null'));
    });

    test('带文字的复选框生成标题与副标题', () {
      final source = _emit(
        _leaf('root.clt', 'ntars.checkboxlisttile', {
          'title': '记住我',
          'subtitle': '下次自动登录',
          'value': true,
        }),
      );
      expect(source, contains('CheckboxListTile('));
      expect(source, contains("title: Text('记住我')"));
      expect(source, contains("subtitle: Text('下次自动登录')"));
    });
  });

  group('ntars.radio / ntars.radiolisttile', () {
    test('单选的值与组值都落值', () {
      final source = _emit(
        _leaf('root.rd', 'ntars.radio', {'value': true, 'groupValue': true}),
      );
      expect(source, contains('Radio<bool>('));
      expect(source, contains('value: true'));
      expect(source, contains('groupValue: true'));
    });

    test('带文字的单选生成标题', () {
      final source = _emit(
        _leaf('root.rlt', 'ntars.radiolisttile', {'title': '男', 'value': true}),
      );
      expect(source, contains('RadioListTile<bool>('));
      expect(source, contains("title: Text('男')"));
    });
  });

  group('ntars.switch / ntars.switchlisttile', () {
    test('开关值落值', () {
      final source = _emit(_leaf('root.sw', 'ntars.switch', {'value': true}));
      expect(source, contains('Switch('));
      expect(source, contains('value: true'));
    });

    test('带文字的开关生成标题与副标题', () {
      final source = _emit(
        _leaf('root.slt', 'ntars.switchlisttile', {
          'title': '通知',
          'subtitle': '每天一次',
        }),
      );
      expect(source, contains('SwitchListTile('));
      expect(source, contains("title: Text('通知')"));
      expect(source, contains("subtitle: Text('每天一次')"));
    });
  });

  group('ntars.slider', () {
    test('缺省值 0.5 落值', () {
      final source = _emit(_leaf('root.sl', 'ntars.slider'));
      expect(source, contains('Slider('));
      expect(source, contains('value: 0.5'));
    });

    test('标签与禁用', () {
      final source = _emit(
        _leaf('root.sl', 'ntars.slider', {'label': '音量', 'enabled': false}),
      );
      expect(source, contains("label: '音量'"));
      expect(source, contains('onChanged: null'));
    });

    test('值越界时抛错，不生成会让 Flutter 断言崩溃的滑块', () {
      expect(
        () => _emit(_leaf('root.sl', 'ntars.slider', {'value': 1.4})),
        throwsA(isA<ArgumentError>()),
      );
    });
  });
}