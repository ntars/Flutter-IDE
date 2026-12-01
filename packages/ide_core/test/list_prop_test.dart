// list 型属性（手册 §6.11 第 1 步）：意图往返 + 生成器字面量。
//
// 为什么单独一个文件：`ide_core` 是纯 Dart 包，测试里一旦 import
// `package:fide_app/...` 就会把 Flutter 拉进 `dart test`，编译直接炸在
// `text_painter.dart` 里。面板层的用例在 `material_sdk` 与 `ide_app` 各测一段。

import 'package:fide_core/fide_core.dart';
import 'package:test/test.dart';

void main() {
  group('意图与覆盖层对 list 的往返（M4-02 第 1 步）', () {
    test('写回再把列表读回来，元素不丢、类型不变', () {
      const source = '''
version: 1
page:
  id: home
  route: /
  priority: 1
  role: dashboard
  sections:
    - id: hero
      kind: container
      foldTo: none
      priority: 1
      layout:
        dir: column
        gap: 12
      props:
        tags: ['a', 'b c']
''';
      final parsed = FideIntent.parse(source);
      expect(parsed, isA<FideParseSuccess>());
      final intent = (parsed as FideParseSuccess).intent;
      expect(intent.page.sections.single.props['tags'], ['a', 'b c']);

      final again = FideIntent.parse(intent.toYaml());
      expect(again, isA<FideParseSuccess>());
      final round = (again as FideParseSuccess).intent;
      expect(round.page.sections.single.props['tags'], ['a', 'b c']);
      expect(round.toYaml(), intent.toYaml());
    });
  });

  group('生成器写出列表字面量（M4-02 第 1 步）', () {
    test('普通列表逐项转义', () {
      expect(
        fideStringListLiteral(['a', "b'c", r'd\e']),
        r"['a', 'b\'c', 'd\\e']",
      );
    });

    test('空列表带类型参数且 const，能直接给 List<String> 参数', () {
      expect(fideStringListLiteral(const []), 'const <String>[]');
    });
  });
}
