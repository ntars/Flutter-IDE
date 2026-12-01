// 错误位置解析测试（M5-02 第 5 条的前置）。
//
// 只测纯函数：认不认得出位置、认成哪个文件。跳转是否真跳到那一行属于
// 运行期行为，由 ide_app 的 widget 测试与人工验收覆盖。

import 'package:fide_core/fide_core.dart';
import 'package:test/test.dart';

void main() {
  group('错误位置解析（M5-02）', () {
    test('栈帧形态 file:///…:行:列', () {
      final loc = FideErrorLocation.parse(
        '#0      main (file:///Users/x/app/lib/main.dart:12:3)',
      )!;
      expect(loc.path, '/Users/x/app/lib/main.dart');
      expect(loc.line, 12);
      expect(loc.column, 3);
      expect(loc.uri, 'file:///Users/x/app/lib/main.dart');
    });

    test('package: 形态能被解析（不查包表时保留原样）', () {
      final loc = FideErrorLocation.parse(
        'Exception: package:fide_app/pages/home.dart:88:9',
      )!;
      expect(loc.uri, 'package:fide_app/pages/home.dart');
      expect(loc.path, 'package:fide_app/pages/home.dart', reason: '解析不了就保留原样，不猜路径');
      expect(loc.line, 88);
      expect(loc.column, 9);
    });

    test('给包表时 package: 解析成绝对路径', () {
      final map = FidePackageMap.parse(
        '{"configVersion":2,"packages":[{"name":"fide_app",'
        '"rootUri":"../packages/ide_app","packageUri":"lib/"}]}',
        configDirectory: '/repo/.dart_tool',
      );
      final loc = FideErrorLocation.parse(
        'package:fide_app/pages/home.dart:88:9',
        packages: map,
      )!;
      expect(loc.path, '/repo/packages/ide_app/lib/pages/home.dart');
    });

    test('包表里没有的包返回 null 而不是乱拼', () {
      final map = FidePackageMap.parse(
        '{"packages":[{"name":"a","rootUri":"file:///repo/a"}]}',
        configDirectory: '/repo/.dart_tool',
      );
      expect(map.resolve('package:b/x.dart'), isNull);
      expect(map.resolve('dart:core'), isNull);
      expect(map.resolve('package:a/x.dart'), '/repo/a/lib/x.dart');
    });

    test('裸路径形态（analyzer / flutter run 的经典输出）也认', () {
      final loc = FideErrorLocation.parse(
        'lib/main.dart:12:5: Error: Undefined name',
      )!;
      expect(loc.path, 'lib/main.dart');
      expect(loc.line, 12);
      expect(loc.column, 5);
    });

    test('缺行号时退化到 1:1，不返回 null', () {
      final loc = FideErrorLocation.parse('at /repo/lib/main.dart')!;
      expect(loc.path, '/repo/lib/main.dart');
      expect(loc.line, 1);
      expect(loc.column, 1);
    });

    test('没有 .dart 的位置不当成错误位置', () {
      expect(
        FideErrorLocation.parse('GET http://127.0.0.1:8080/api/home 200'),
        isNull,
      );
      expect(FideErrorLocation.parse('Building macOS application...'), isNull);
    });

    test('一行里多个位置取第一个（栈帧顺序即由内向外）', () {
      final loc = FideErrorLocation.parse(
        '#0 _run (file:///a/lib/x.dart:5:1) #1 main (file:///a/lib/y.dart:9:2)',
      )!;
      expect(loc.path, '/a/lib/x.dart');
      expect(loc.line, 5);
    });

    test('写坏的 package_config 退化成空表，不抛异常', () {
      final map = FidePackageMap.parse('{oops', configDirectory: '/repo/.dart_tool');
      expect(map.contains('a'), isFalse);
      expect(map.resolve('package:a/x.dart'), isNull);
    });
  });
}
