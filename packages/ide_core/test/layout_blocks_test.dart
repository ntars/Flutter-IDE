// 布局类物料（M4-02 第 2 步）的生成契约。
//
// 八个物料（`divider` / `sizedbox` / `center` / `padding` / `align` /
// `stack` / `wrap` / `container`）是第一个按
// 「一个物料 = 一份 spec + 一个 emitter + 一组测试」完整走通的布局批次：
// 声明、生成、边界情况一起验。
//
// 断言的是「产物里有没有那句话」，不是整段字符串比对：整段 golden 会让
// 每次改缩进都红一片，真正要守的是「该出现的参数出现了、该消失的节点没被吞」。

import 'package:fide_core/fide_core.dart';
import 'package:test/test.dart';

FidePage _pageWith(List<FideNode> children) => FidePage(
  id: 'lay',
  route: '/lay',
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
      FideDelta.empty('lay'),
    )
    .first
    .source;

void main() {
  group('ntars.divider（M4-02 第 2 步）', () {
    test('缺省值落到产物：粗细 1、自身高度 1', () {
      final source = _emit(
        const FideNode(
          id: 'root.line',
          kind: FideNodeKind.leaf,
          widget: 'ntars.divider',
          foldTo: FideFoldTo.none,
        ),
      );
      expect(source, contains('Divider('));
      expect(source, contains('thickness: 1.0'));
      expect(source, contains('height: 1.0'));
    });

    test('显式粗细与留白写进产物', () {
      final source = _emit(
        const FideNode(
          id: 'root.line',
          kind: FideNodeKind.leaf,
          widget: 'ntars.divider',
          foldTo: FideFoldTo.none,
          props: {'thickness': 2.0, 'spacing': 12.0},
        ),
      );
      expect(source, contains('thickness: 2.0'));
      expect(source, contains('height: 12.0'));
    });
  });

  group('ntars.sizedbox（M4-02 第 2 步）', () {
    test('宽高都缺省写成 shrink，而不是没有约束的空 SizedBox', () {
      final source = _emit(
        const FideNode(
          id: 'root.box',
          kind: FideNodeKind.leaf,
          widget: 'ntars.sizedbox',
          foldTo: FideFoldTo.none,
        ),
      );
      expect(source, contains('const SizedBox.shrink()'));
    });

    test('间距令牌折算成逻辑像素', () {
      final source = _emit(
        const FideNode(
          id: 'root.box',
          kind: FideNodeKind.leaf,
          widget: 'ntars.sizedbox',
          foldTo: FideFoldTo.none,
          props: {'width': 'space/2', 'height': 'space/4'},
        ),
      );
      expect(source, contains('width: 8.0'));
      expect(source, contains('height: 16.0'));
    });

    test('只给宽时不高到 0：产物里不出现 height 参数', () {
      final source = _emit(
        const FideNode(
          id: 'root.box',
          kind: FideNodeKind.leaf,
          widget: 'ntars.sizedbox',
          foldTo: FideFoldTo.none,
          props: {'width': 'space/3'},
        ),
      );
      expect(source, contains('SizedBox(width: 12.0)'));
      expect(source.contains('height:'), isFalse);
    });
  });

  group('ntars.center（M4-02 第 2 步）', () {
    FideNode text(String id) => FideNode(
      id: id,
      kind: FideNodeKind.leaf,
      widget: 'ntars.text',
      foldTo: FideFoldTo.none,
      // style 是 token-ref 必填项：不给就拿不到字号，生成器会明确报错。
      props: const {'value': 'hi', 'style': 'body/medium'},
    );

    test('单子节点生成 Center(child: …)', () {
      final source = _emit(
        FideNode(
          id: 'root.mid',
          kind: FideNodeKind.container,
          widget: 'ntars.center',
          foldTo: FideFoldTo.none,
          layout: const FideLayout(dir: FideLayoutDir.column, gap: 0),
          children: [text('root.mid.a')],
        ),
      );
      expect(source, contains('Center('));
      expect(source, contains('Text('));
    });

    test('多子节点不丢：包一层纵向 Flex', () {
      final source = _emit(
        FideNode(
          id: 'root.mid',
          kind: FideNodeKind.container,
          widget: 'ntars.center',
          foldTo: FideFoldTo.none,
          layout: const FideLayout(dir: FideLayoutDir.column, gap: 0),
          children: [text('root.mid.a'), text('root.mid.b')],
        ),
      );
      expect(source, contains('Center('));
      expect(source, contains('Flex('));
      // 两个 Text 都在：静默吞掉一个是最难查的生成错误。
      expect('Text('.allMatches(source).length, 2);
    });

    test('horizontalOnly 生成 Align 而不是 Center', () {
      final source = _emit(
        FideNode(
          id: 'root.mid',
          kind: FideNodeKind.container,
          widget: 'ntars.center',
          foldTo: FideFoldTo.none,
          props: const {'horizontalOnly': true},
          layout: const FideLayout(dir: FideLayoutDir.column, gap: 0),
          children: [text('root.mid.a')],
        ),
      );
      expect(source, contains('Alignment.centerLeft'));
      expect(source.contains('Center('), isFalse);
    });

    test('没有子节点时不生成空 Flex，只留一个占位', () {
      final source = _emit(
        const FideNode(
          id: 'root.mid',
          kind: FideNodeKind.container,
          widget: 'ntars.center',
          foldTo: FideFoldTo.none,
          layout: FideLayout(dir: FideLayoutDir.column, gap: 0),
        ),
      );
      expect(source, contains('const Center()'));
      // 不检查 'Flex(' 是否存在：外层 section 本身就是 Flex 生成的，
      // 这条断言永远为真，等于没写。要守的是「Center 里没有多包一层」。
      expect(source.contains('Center(\n  child:'), isFalse);
    });
  });

  group('ntars.padding（M4-02 第 2 步）', () {
    FideNode text() => const FideNode(
      id: 'root.pad.a',
      kind: FideNodeKind.leaf,
      widget: 'ntars.text',
      foldTo: FideFoldTo.none,
      props: {'value': 'hi', 'style': 'body/medium'},
    );

    FideNode pad(Map<String, Object?> props) => FideNode(
      id: 'root.pad',
      kind: FideNodeKind.container,
      widget: 'ntars.padding',
      foldTo: FideFoldTo.none,
      props: props,
      layout: const FideLayout(dir: FideLayoutDir.column, gap: 0),
      children: [text()],
    );

    test('只给 all 时生成 EdgeInsets.all', () {
      final source = _emit(pad({'all': 'space/3'}));
      expect(source, contains('EdgeInsets.all(12.0)'));
    });

    test('给分量时生成 EdgeInsets.symmetric，忽略 all', () {
      final source = _emit(
        pad({'all': 'space/5', 'horizontal': 'space/2', 'vertical': 'space/4'}),
      );
      expect(
        source,
        contains('EdgeInsets.symmetric(horizontal: 8.0, vertical: 16.0)'),
      );
      expect(source.contains('EdgeInsets.all'), isFalse);
    });

    test('只给 horizontal 时另一轴取 all，没有 all 就是 0', () {
      final source = _emit(pad({'horizontal': 'space/2'}));
      expect(
        source,
        contains('EdgeInsets.symmetric(horizontal: 8.0, vertical: 0.0)'),
      );
    });

    test('全缺省时落到 space/4 的默认内边距', () {
      final source = _emit(pad(const {}));
      expect(source, contains('EdgeInsets.all(16.0)'));
    });

    test('无子节点时给占位，不产生空的 child 行', () {
      final source = _emit(
        FideNode(
          id: 'root.pad',
          kind: FideNodeKind.container,
          widget: 'ntars.padding',
          foldTo: FideFoldTo.none,
          layout: const FideLayout(dir: FideLayoutDir.column, gap: 0),
          children: const [],
        ),
      );
      // 空容器**不**被跳过：它带着 `Semantics(identifier: …)`，是画布与
      // 大纲的定位锚点，删掉就点不中了。所以这里验的是占位形态。
      expect(source, contains('child: const SizedBox.shrink()'));
      // 并验缩进没有被重复补：`child: ` 后面必须是紧接的内容。
      expect(source.contains('child:  const'), isFalse);
    });
  });

  group('ntars.align（M4-02 第 2 步）', () {
    FideNode aligned(Map<String, Object?> props) => FideNode(
      id: 'root.al',
      kind: FideNodeKind.container,
      widget: 'ntars.align',
      foldTo: FideFoldTo.none,
      props: props,
      layout: const FideLayout(dir: FideLayoutDir.column, gap: 0),
      children: const [
        FideNode(
          id: 'root.al.a',
          kind: FideNodeKind.leaf,
          widget: 'ntars.text',
          foldTo: FideFoldTo.none,
          props: {'value': 'hi', 'style': 'body/medium'},
        ),
      ],
    );

    test('缺省对齐是 centerLeft', () {
      expect(_emit(aligned(const {})), contains('Alignment.centerLeft'));
    });

    test('显式对齐值直接拼进产物', () {
      expect(
        _emit(aligned(const {'alignment': 'bottomRight'})),
        contains('Alignment.bottomRight'),
      );
    });

    test('非法对齐值抛出而不是静默回退', () {
      expect(
        () => _emit(aligned(const {'alignment': 'middle'})),
        throwsA(isA<ArgumentError>()),
      );
    });
  });

  group('ntars.stack（M4-02 第 2 步）', () {
    FideNode stack(List<FideNode> kids, {Map<String, Object?> props = const {}}) =>
        FideNode(
          id: 'root.st',
          kind: FideNodeKind.container,
          widget: 'ntars.stack',
          foldTo: FideFoldTo.none,
          props: props,
          layout: const FideLayout(dir: FideLayoutDir.column, gap: 0),
          children: kids,
        );

    FideNode text(String id) => FideNode(
      id: id,
      kind: FideNodeKind.leaf,
      widget: 'ntars.text',
      foldTo: FideFoldTo.none,
      props: const {'value': 'x', 'style': 'body/medium'},
    );

    test('两个子节点都进 children，不合并', () {
      final source = _emit(stack([text('root.st.a'), text('root.st.b')]));
      expect(source, contains('Stack('));
      expect('Text('.allMatches(source).length, 2);
    });

    test('无子节点时给 const Stack()，不写空 children', () {
      final source = _emit(stack(const []));
      expect(source, contains('const Stack()'));
      // 不检查 'children: [' 是否存在：外层 section 本身就有 children，
      // 那条断言恒为真。要守的是「Stack 里没写 alignment 和子表」。
      expect(source.contains('Stack(\n  alignment:'), isFalse);
    });

    test('alignment 落到产物', () {
      final source = _emit(
        stack([text('root.st.a')], props: const {'alignment': 'bottomCenter'}),
      );
      expect(source, contains('Alignment.bottomCenter'));
    });
  });

  group('ntars.wrap（M4-02 第 2 步）', () {
    FideNode wrap(Map<String, Object?> props) => FideNode(
      id: 'root.wr',
      kind: FideNodeKind.container,
      widget: 'ntars.wrap',
      foldTo: FideFoldTo.none,
      props: props,
      layout: const FideLayout(dir: FideLayoutDir.column, gap: 0),
      children: const [
        FideNode(
          id: 'root.wr.a',
          kind: FideNodeKind.leaf,
          widget: 'ntars.text',
          foldTo: FideFoldTo.none,
          props: {'value': 'tag', 'style': 'body/medium'},
        ),
      ],
    );

    test('缺省间距是 space/2，runSpacing 跟随 spacing', () {
      final source = _emit(wrap(const {}));
      expect(source, contains('spacing: 8.0'));
      expect(source, contains('runSpacing: 8.0'));
    });

    test('runSpacing 单独给时不跟随 spacing', () {
      final source = _emit(
        wrap(const {'spacing': 'space/1', 'runSpacing': 'space/5'}),
      );
      expect(source, contains('spacing: 4.0'));
      expect(source, contains('runSpacing: 24.0'));
    });

    test('direction 映射到 Axis', () {
      expect(
        _emit(wrap(const {'direction': 'vertical'})),
        contains('direction: Axis.vertical'),
      );
    });
  });

  group('ntars.container（M4-02 第 2 步）', () {
    FideNode box(Map<String, Object?> props, {List<FideNode>? kids}) => FideNode(
      id: 'root.box',
      kind: FideNodeKind.container,
      widget: 'ntars.container',
      foldTo: FideFoldTo.none,
      props: props,
      layout: const FideLayout(dir: FideLayoutDir.column, gap: 0),
      children:
          kids ??
          const [
            FideNode(
              id: 'root.box.a',
              kind: FideNodeKind.leaf,
              widget: 'ntars.text',
              foldTo: FideFoldTo.none,
              props: {'value': 'x', 'style': 'body/medium'},
            ),
          ],
    );

    test('留白 + 宽高一起落到产物', () {
      final source = _emit(
        box(const {'padding': 'space/3', 'width': 'space/5', 'height': 'space/2'}),
      );
      expect(source, contains('Container('));
      expect(source, contains('padding: EdgeInsets.all(12.0)'));
      expect(source, contains('width: 24.0'));
      expect(source, contains('height: 8.0'));
    });

    test('只给留白时只是 Container，不出现空 width/height', () {
      final source = _emit(box(const {'padding': 'space/2'}));
      expect(source, contains('padding: EdgeInsets.all(8.0)'));
      expect(source.contains('width:'), isFalse);
      expect(source.contains('height:'), isFalse);
    });

    test('一个属性都没有时退化成直接包 child，不留无意义的 Container', () {
      final source = _emit(box(const {}));
      expect(source.contains('Container('), isFalse);
      expect(source, contains('Text('));
    });

    test('无子节点时给占位', () {
      final source = _emit(box(const {'padding': 'space/1'}, kids: const []));
      expect(source, contains('child: const SizedBox.shrink()'));
    });
  });

  group('Row / Column 由 layout 表达（M4-02 第 2 步）', () {
    // 手册 §6.11.1 把 Row/Column 列进布局 10 个，但它们是 Flex 的语法糖：
    // 生成器用 `Flex(direction: Axis.x)` 表达，语义完全等价，因此不另设物料。
    // 这里验的就是「等价」这件事，免得以后有人以为漏做了两个控件。
    FideNode row({required double gap}) => FideNode(
      id: 'root.grid',
      kind: FideNodeKind.container,
      foldTo: FideFoldTo.none,
      layout: FideLayout(dir: FideLayoutDir.row, gap: gap),
      children: const [
        FideNode(
          id: 'root.grid.a',
          kind: FideNodeKind.leaf,
          widget: 'ntars.text',
          foldTo: FideFoldTo.none,
          props: {'value': 'a', 'style': 'body/medium'},
        ),
        FideNode(
          id: 'root.grid.b',
          kind: FideNodeKind.leaf,
          widget: 'ntars.text',
          foldTo: FideFoldTo.none,
          props: {'value': 'b', 'style': 'body/medium'},
        ),
      ],
    );

    test('layout.dir: row 生成 Axis.horizontal 与横向 gap', () {
      final source = _emit(row(gap: 12));
      expect(source, contains('direction: Axis.horizontal'));
      expect(source, contains('SizedBox(width: 12.0)'));
      expect(source, contains('CrossAxisAlignment.center'));
    });

    test('gap 为 0 时不插入间隔节点', () {
      final source = _emit(row(gap: 0));
      expect(source.contains('SizedBox(width:'), isFalse);
    });
  });
}
