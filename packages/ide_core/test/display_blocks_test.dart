// 数据展示类物料（M4-02 第 3 步）的生成契约。
//
// 六个物料：`richtext` / `icon` / `image` / `listtile` / `datatable` / `chip`。
// 除了「参数有没有落到产物」，这里还守三件更容易悄悄坏掉的事：
//
// 1. 图标白名单两处一致（spec 的 `values` 与生成器的 `fideIconNames`）；
// 2. `DataTable` 行里格子数与表头不符时**抛错**，不生成错位的表；
// 3. 图片路径缺失只是 `warning`，不阻断 build。

import 'dart:io';

import 'package:fide_core/fide_core.dart';
import 'package:test/test.dart';

FidePage _pageWith(List<FideNode> children) => FidePage(
  id: 'display',
  route: '/display',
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
      FideDelta.empty('display'),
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

/// 测试的工作目录是包目录，物料在仓库根。向上找含 `blocks/` 的那一层，
/// 不写死 `../../`：包挪位置时断言不该跟着红。
String _repoRoot() {
  var dir = Directory.current;
  while (true) {
    if (Directory('${dir.path}/blocks').existsSync()) return dir.path;
    final parent = dir.parent;
    if (parent.path == dir.path) {
      throw StateError('从 ${Directory.current.path} 向上找不到 blocks/ 目录。');
    }
    dir = parent;
  }
}

void main() {
  group('ntars.icon', () {
    test('只给名字时不留空参数', () {
      final source = _emit(_leaf('root.ic', 'ntars.icon', {'name': 'settings'}));
      expect(source, contains('Icon('));
      expect(source, contains('Icons.settings'));
      expect(source.contains('size:'), isFalse);
      expect(source.contains('semanticLabel:'), isFalse);
    });

    test('尺寸与无障碍标签都落值', () {
      final source = _emit(
        _leaf('root.ic', 'ntars.icon', {
          'name': 'home',
          'size': 'body/medium',
          'semanticLabel': '首页',
        }),
      );
      expect(source, contains('size: 14.0'));
      expect(source, contains("semanticLabel: '首页'"));
    });

    test('白名单外的名字直接抛，不生成不存在的 Icons 标识符', () {
      expect(
        () => _emit(_leaf('root.ic', 'ntars.icon', {'name': 'definitely_not'})),
        throwsA(isA<ArgumentError>()),
      );
    });
  });

  group('ntars.richtext', () {
    test('没有强调片段时只有一段 TextSpan', () {
      final source = _emit(
        _leaf('root.rt', 'ntars.richtext', {
          'text': '全部文字',
          'style': 'body/medium',
        }),
      );
      expect(source, contains('RichText('));
      expect(source, contains("TextSpan(text: '全部文字')"));
      expect(source, contains('maxLines: 2'));
    });

    test('强调片段切成三段，中间那段独立加粗', () {
      final source = _emit(
        _leaf('root.rt', 'ntars.richtext', {
          'text': '共 3 条',
          'highlight': '3',
          'style': 'body/medium',
          'maxLines': 1,
        }),
      );
      expect(source, contains("TextSpan(text: '共 ')"));
      expect(source, contains("TextSpan(text: ' 条')"));
      expect(source, contains("fontVariations: [FontVariation('wght', 600.0)]"));
      expect(source, contains('maxLines: 1'));
    });

    test('强调片段不在正文里时退回单段，不抛也不吞字', () {
      final source = _emit(
        _leaf('root.rt', 'ntars.richtext', {
          'text': '正文',
          'highlight': '不存在的词',
          'style': 'body/medium',
        }),
      );
      expect(source, contains("TextSpan(text: '正文')"));
      expect(source, isNot(contains('不存在的词')));
    });

    test('强调字号单独给时用它，不再强加 600', () {
      final source = _emit(
        _leaf('root.rt', 'ntars.richtext', {
          'text': 'a1b',
          'highlight': '1',
          'style': 'body/medium',
          'highlightStyle': 'title/large',
        }),
      );
      expect(source, contains('fontSize: 20.0'));
      expect(source.contains('600.0'), isFalse);
    });
  });

  group('ntars.image', () {
    test('缺省 fit 是 cover，不留空宽高', () {
      final source = _emit(
        _leaf('root.img', 'ntars.image', {'path': 'assets/hero.png'}),
      );
      expect(source, contains('Image.asset('));
      expect(source, contains("'assets/hero.png'"));
      expect(source, contains('fit: BoxFit.cover'));
      expect(source.contains('width:'), isFalse);
    });

    test('宽高走间距令牌', () {
      final source = _emit(
        _leaf('root.img', 'ntars.image', {
          'path': 'assets/a.png',
          'fit': 'contain',
          'width': 'space/5',
          'height': 'space/3',
        }),
      );
      expect(source, contains('fit: BoxFit.contain'));
      expect(source, contains('width: 24.0'));
      expect(source, contains('height: 12.0'));
    });
  });

  group('ntars.listtile', () {
    test('四个位置都给了就都生成', () {
      final source = _emit(
        _leaf('root.lt', 'ntars.listtile', {
          'title': '账号',
          'subtitle': '已登录',
          'leadingIcon': 'person',
          'trailingText': '修改',
        }),
      );
      expect(source, contains('leading: Icon(Icons.person)'));
      expect(source, contains("title: Text('账号')"));
      expect(source, contains("subtitle: Text('已登录')"));
      expect(source, contains("trailing: Text('修改')"));
      expect(source.contains('enabled:'), isFalse);
    });

    test('只给标题时不生成空插槽', () {
      final source = _emit(
        _leaf('root.lt', 'ntars.listtile', {'title': '只有标题'}),
      );
      expect(source.contains('leading:'), isFalse);
      expect(source.contains('subtitle:'), isFalse);
      expect(source.contains('trailing:'), isFalse);
    });

    test('禁用时写 enabled: false', () {
      final source = _emit(
        _leaf('root.lt', 'ntars.listtile', {
          'title': '不可用',
          'enabled': false,
        }),
      );
      expect(source, contains('enabled: false'));
    });
  });

  group('ntars.datatable', () {
    test('列与行都按顺序生成', () {
      final source = _emit(
        _leaf('root.dt', 'ntars.datatable', {
          'columns': ['姓名', '年龄'],
          'rows': ['张三|30', '李四|28'],
        }),
      );
      expect(source, contains("DataColumn(label: Text('姓名'))"));
      expect(source, contains("DataCell(Text('张三'))"));
      expect(source, contains("DataCell(Text('28'))"));
      expect(source.contains('headingRowHeight:'), isFalse);
    });

    test('格子数少于表头列数时抛错，并指出第几行', () {
      expect(
        () => _emit(
          _leaf('root.dt', 'ntars.datatable', {
            'columns': ['a', 'b'],
            'rows': ['只有一格'],
          }),
        ),
        throwsA(
          isA<ArgumentError>().having(
            (e) => e.message.toString(),
            'message',
            contains('第 1 行'),
          ),
        ),
      );
    });

    test('没有列时抛错，不生成一张没有表头的表', () {
      expect(
        () => _emit(_leaf('root.dt', 'ntars.datatable', {'columns': <String>[]})),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('关掉表头时用 headingRowHeight: 0', () {
      final source = _emit(
        _leaf('root.dt', 'ntars.datatable', {
          'columns': ['a'],
          'showHeader': false,
        }),
      );
      expect(source, contains('headingRowHeight: 0'));
    });
  });

  group('ntars.chip', () {
    test('选中与图标都生成', () {
      final source = _emit(
        _leaf('root.chip', 'ntars.chip', {
          'label': '已归档',
          'avatarIcon': 'check',
          'selected': true,
        }),
      );
      expect(source, contains("label: Text('已归档')"));
      expect(source, contains('avatar: Icon(Icons.check, size: 16.0)'));
      expect(source, contains('selected: true'));
    });

    test('禁用时写 isEnabled: false，缺省不写', () {
      final disabled = _emit(
        _leaf('root.chip', 'ntars.chip', {'label': 'x', 'enabled': false}),
      );
      expect(disabled, contains('isEnabled: false'));
      final normal = _emit(_leaf('root.chip', 'ntars.chip', {'label': 'x'}));
      expect(normal.contains('isEnabled:'), isFalse);
    });
  });

  group('图标白名单一致性', () {
    test('spec 的 values 与 fideIconNames 逐项相等', () {
      final file = File('${_repoRoot()}/blocks/icon/spec.yaml');
      final lines = file.readAsLinesSync();
      final start = lines.indexWhere((line) => line.trimLeft().startsWith('values:'));
      expect(start, greaterThanOrEqualTo(0), reason: 'spec 里找不到 values 行');
      final raw = lines[start].substring(lines[start].indexOf('[') + 1);
      final values = raw
          .replaceAll(']', '')
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
      expect(values, fideIconNames);
    });
  });

  group('checkImageAssets', () {
    FidePage pageWith(FideNode node) => _pageWith([node]);

    test('缺图报 warning，带上节点与规则名', () {
      final page = pageWith(
        _leaf('root.img', 'ntars.image', {'path': 'assets/missing.png'}),
      );
      final result = checkImageAssets(page: page, exists: (_) => false);
      expect(result, hasLength(1));
      expect(result.single.severity, FideSeverity.warning);
      expect(result.single.nodeId, 'root.img');
      expect(result.single.rule, fideImageAssetRule);
      expect(result.single.message, contains('assets/missing.png'));
      expect(result.single.severity.blocks, isFalse);
    });

    test('文件存在时不报', () {
      final page = pageWith(
        _leaf('root.img', 'ntars.image', {'path': 'assets/ok.png'}),
      );
      expect(
        checkImageAssets(page: page, exists: (path) => path == 'assets/ok.png'),
        isEmpty,
      );
    });

    test('非 Image 节点不参与检查', () {
      final page = pageWith(
        _leaf('root.t', 'ntars.text', {'value': 'x', 'style': 'body/medium'}),
      );
      expect(checkImageAssets(page: page, exists: (_) => false), isEmpty);
    });
  });
}
