import 'package:fide_design/fide_design.dart';
import 'package:test/test.dart';

void main() {
  group('令牌数量', () {
    test('FideTokens.all.length == 47', () {
      final all = FideTokens.all;
      expect(all.length, 47);

      // 按种类分组计数（§6.1 表格核对）
      final byKind = <String, int>{};
      for (final e in all.entries) {
        byKind[e.value.kind.name] = (byKind[e.value.kind.name] ?? 0) + 1;
      }

      expect(byKind['color'], 13);
      expect(byKind['space'], 8);
      expect(byKind['radius'], 6);
      expect(byKind['fontSize'], 11);
      expect(byKind['fontWeight'], 5);
      expect(byKind['duration'], 4);

      // 打印计数（完成凭证）
      print('TOTAL=${all.length}');
      byKind.forEach((k, v) => print('$k=$v'));
    });

    test('FideTokens.contains 精确匹配，不做前缀模糊', () {
      expect(FideTokens.contains('accent/primary'), isTrue);
      expect(FideTokens.contains('accent/pri'), isFalse); // 前缀模糊应拒绝
      expect(FideTokens.contains('nonexistent'), isFalse);
    });

    test('FideTokens.lookup 返回正确令牌', () {
      final t = FideTokens.lookup('space/4');
      expect(t, isNotNull);
      expect(t!.name, 'space/4');
      expect(t.kind, FideTokenKind.space);
    });
  });

  group('断点', () {
    test('FideBreakpoints.all.length == 4', () {
      expect(FideBreakpoints.all.length, 4);
    });

    test('断点档位顺序：compact → medium → expanded → large', () {
      final ids = FideBreakpoints.ids;
      expect(ids, ['compact', 'medium', 'expanded', 'large']);
    });

    test('classify 正确映射窗口宽度到档位', () {
      expect(FideBreakpoints.classify(320).id, 'compact');
      expect(FideBreakpoints.classify(599).id, 'compact');
      expect(FideBreakpoints.classify(600).id, 'medium');
      expect(FideBreakpoints.classify(839).id, 'medium');
      expect(FideBreakpoints.classify(840).id, 'expanded');
      expect(FideBreakpoints.classify(1199).id, 'expanded');
      expect(FideBreakpoints.classify(1200).id, 'large');
      expect(FideBreakpoints.classify(1920).id, 'large');
    });

    test('栅格列数：compact=4, medium=8, expanded/large=12', () {
      expect(FideBreakpoints.colsOf('compact'), 4);
      expect(FideBreakpoints.colsOf('medium'), 8);
      expect(FideBreakpoints.colsOf('expanded'), 12);
      expect(FideBreakpoints.colsOf('large'), 12);
    });
  });
}
