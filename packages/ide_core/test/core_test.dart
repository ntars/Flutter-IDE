// 内核测试：覆盖校验、delta 往返、codegen、AST 锚点与语法自检。
// 新增功能必须在这里补用例；断言失败即视为实现回归。
import 'dart:io';

import 'package:fide_core/fide_core.dart';
import 'package:fide_design/fide_design.dart';
import 'package:fide_material_sdk/fide_material_sdk.dart';
import 'package:test/test.dart';

void main() {
  group('校验器', () {
    test('foldTo 缺失报 error', () {
      final page = _page([_leaf('hero.title', foldTo: null)]);
      final diagnostics = FideValidator.standard().validate(page);
      expect(
        diagnostics.any(
          (d) => d.severity.blocks && d.message.contains('foldTo'),
        ),
        isTrue,
        reason: '「折叠不等于删除，去哪必须说清」——没有默认值。',
      );
    });

    test('叶子声明 layout 报 error', () {
      final page = _page([
        const FideNode(
          id: 'hero.title',
          kind: FideNodeKind.leaf,
          widget: 'ntars.text',
          foldTo: FideFoldTo.none,
          layout: FideLayout(dir: FideLayoutDir.column),
        ),
      ]);
      final diagnostics = FideValidator.standard().validate(page);
      expect(
        diagnostics.any((d) => d.severity.blocks),
        isTrue,
        reason: '叶子没有布局权（方案 §5.1 第 2 条）。',
      );
    });

    test('id 重复报 error', () {
      final page = _page([
        _leaf('dup', foldTo: FideFoldTo.none),
        _leaf('dup', foldTo: FideFoldTo.none),
      ]);
      final diagnostics = FideValidator.standard().validate(page);
      expect(
        diagnostics.any((d) => d.message.contains('id 重复')),
        isTrue,
        reason: '重复 id 会让写回改错节点，且语法完全正常。',
      );
    });

    test('合法文档零 error', () {
      final page = _page([
        FideNode(
          id: 'hero',
          kind: FideNodeKind.container,
          foldTo: FideFoldTo.none,
          layout: const FideLayout(dir: FideLayoutDir.column, gap: 16),
          children: [
            _leaf('hero.title', foldTo: FideFoldTo.none),
            _leaf('hero.meta', foldTo: FideFoldTo.overflow, priority: 3),
          ],
        ),
      ]);
      final diagnostics = FideValidator.standard().validate(page);
      expect(diagnostics.where((d) => d.severity.blocks), isEmpty);
    });

    test('诊断带上规则名，调用方可按规则筛', () {
      final page = _page([_leaf('hero.title', foldTo: null)]);
      final diagnostics = FideValidator.standard().validate(page);
      expect(
        diagnostics.map((d) => d.rule).toSet(),
        contains('foldto-required'),
        reason: '规则只产内容、名字由校验器统一盖：一处填写才不会有十处不一致。',
      );
      expect(diagnostics.single.toString(), contains('(foldto-required)'));
    });
  });

  group('物料注册', () {
    const registry = FideBlockRegistry({
      'probe.box': FideBlockSpec(
        id: 'probe.box',
        version: '1.0.0',
        widget: 'Container',
        props: {},
        responsive: FideResponsiveSpec(ownsLayout: false, minWidth: 0),
        a11y: FideA11ySpec(role: 'text', identifierStrategy: 'auto'),
      ),
      'probe.bigbox': FideBlockSpec(
        id: 'probe.bigbox',
        version: '1.0.0',
        widget: 'Container',
        props: {},
        responsive: FideResponsiveSpec(ownsLayout: false, minWidth: 0),
        a11y: FideA11ySpec(role: 'text', identifierStrategy: 'auto'),
      ),
    });

    test('未注册物料报 error', () {
      final page = _page([
        const FideNode(
          id: 'ghost',
          kind: FideNodeKind.leaf,
          widget: 'probe.nothing',
          foldTo: FideFoldTo.none,
        ),
      ]);
      final hits = FideValidator.standard(
        blocks: registry,
      ).validate(page).where((d) => d.rule == 'block-registered').toList();

      expect(hits, hasLength(1));
      expect(hits.single.severity, FideSeverity.error);
      expect(hits.single.message, contains('probe.nothing'));
    });

    test('拼错一个字符时给出最接近的已注册 id', () {
      final page = _page([
        const FideNode(
          id: 'typo',
          kind: FideNodeKind.leaf,
          // box → bog：编辑距离 1。
          widget: 'probe.bog',
          foldTo: FideFoldTo.none,
        ),
      ]);
      final hit = FideValidator.standard(
        blocks: registry,
      ).validate(page).firstWhere((d) => d.rule == 'block-registered');

      expect(
        hit.hint,
        contains('probe.box'),
        reason: '只说「未注册」用户还得自己翻物料库；给出近似的正确写法才可执行。',
      );
    });

    test('已注册物料不报', () {
      final page = _page([
        const FideNode(
          id: 'ok',
          kind: FideNodeKind.leaf,
          widget: 'probe.bigbox',
          foldTo: FideFoldTo.none,
        ),
      ]);
      final hits = FideValidator.standard(
        blocks: registry,
      ).validate(page).where((d) => d.rule == 'block-registered');
      expect(hits, isEmpty);
    });

    test('容器节点不查物料（容器没有 widget 身份）', () {
      final page = _page([
        const FideNode(
          id: 'hero',
          kind: FideNodeKind.container,
          foldTo: FideFoldTo.none,
          layout: FideLayout(dir: FideLayoutDir.column),
          children: [FideNode(id: 'a', kind: FideNodeKind.leaf, widget: 'probe.box', foldTo: FideFoldTo.none)],
        ),
      ]);
      final hits = FideValidator.standard(
        blocks: registry,
      ).validate(page).where((d) => d.rule == 'block-registered');
      expect(hits, isEmpty);
    });

    test('没有物料库时不猜：空注册表零诊断', () {
      final page = _page([
        const FideNode(
          id: 'ghost',
          kind: FideNodeKind.leaf,
          widget: 'probe.nothing',
          foldTo: FideFoldTo.none,
        ),
      ]);
      expect(
        FideValidator.standard()
            .validate(page)
            .where((d) => d.rule == 'block-registered'),
        isEmpty,
        reason: '协议不在就无从判断，报「未注册」会诬告所有项目。',
      );
    });

    test('官方物料库：未注册物料与令牌校验不会互相掩盖', () {
      final official = FideBlockRegistry.load(
        '${_workspaceRoot().path}/blocks',
      );
      final page = _page([
        const FideNode(
          id: 'ghost',
          kind: FideNodeKind.leaf,
          widget: 'ntars.typo',
          foldTo: FideFoldTo.none,
          // 令牌也写错：两条问题都要报出来，不能因为物料未注册就跳过令牌检查。
          props: {'radius': 'radius/bogus'},
        ),
      ]);
      final rules = FideValidator.standard(
        blocks: official,
      ).validate(page).map((d) => d.rule).toSet();

      expect(rules, contains('block-registered'));
      expect(
        rules,
        isNot(contains('token-ref')),
        reason: '物料未注册时查不到它的 spec，令牌规则无从下手——这正是必须先报物料缺失的原因。',
      );
    });
  });

  group('token-ref 由物料协议驱动', () {
    // 一份最小的探针协议：只声明 color 是 token-ref，label 是普通字符串。
    // 用它而不是官方物料，才能证明「内核不认识任何属性名」——换成任意
    // 属性名，规则都得跟着协议走。
    const probe = FideBlockRegistry({
      'probe.box': FideBlockSpec(
        id: 'probe.box',
        version: '1.0.0',
        widget: 'Container',
        props: {
          'color': FidePropSpec(
            name: 'color',
            type: FidePropType.tokenRef,
            group: FidePropGroup.appearance,
          ),
          'label': FidePropSpec(name: 'label', type: FidePropType.string),
        },
        responsive: FideResponsiveSpec(ownsLayout: false, minWidth: 0),
        a11y: FideA11ySpec(role: 'text', identifierStrategy: 'auto'),
      ),
    });

    FidePage probePage(Map<String, Object?> props) => _page([
      FideNode(
        id: 'box',
        kind: FideNodeKind.leaf,
        widget: 'probe.box',
        foldTo: FideFoldTo.none,
        props: props,
      ),
    ]);

    test('协议声明 color 为 token-ref：非法令牌报 error', () {
      final diagnostics = FideValidator.standard(
        blocks: probe,
      ).validate(probePage({'color': 'surface/bass'}));

      final hits = _tokenHits(diagnostics).toList();
      expect(hits, hasLength(1), reason: '拼错令牌不会崩，只会静默回退默认值。');
      expect(hits.single.severity, FideSeverity.error);
      expect(hits.single.message, contains('surface/bass'));
      expect(
        hits.single.hint,
        contains('surface/base'),
        reason: '报错必须可执行：同组已注册令牌要列出来。',
      );
    });

    test('协议声明 color 为 token-ref：合法令牌不报', () {
      final diagnostics = FideValidator.standard(
        blocks: probe,
      ).validate(probePage({'color': 'ink/primary'}));
      expect(_tokenHits(diagnostics), isEmpty);
    });

    test('协议未声明为 token-ref 的属性不被检查', () {
      // label 是 string 类型，即便写成一条根本不存在的令牌名也不该报——
      // 协议没说要查，内核就不许自己加戏。
      final diagnostics = FideValidator.standard(
        blocks: probe,
      ).validate(probePage({'label': '不存在的/令牌'}));
      expect(_tokenHits(diagnostics), isEmpty);
    });

    test('token-ref 属性填裸值（非字符串）也报 error', () {
      final diagnostics = FideValidator.standard(
        blocks: probe,
      ).validate(probePage({'color': 24}));
      final hits = _tokenHits(diagnostics).toList();
      expect(hits, hasLength(1));
      expect(
        hits.single.message,
        contains('必须是设计令牌名'),
        reason: '裸值是硬编码色的入口，必须在写盘前拦住。',
      );
    });

    test('没有物料库时不猜：空注册表下零诊断', () {
      final diagnostics = FideValidator.standard()
          .validate(probePage({'color': 'surface/bass'}));
      expect(
        diagnostics,
        isEmpty,
        reason: '没有协议就无从判断哪个属性该填令牌，宁可不报也不许硬编码属性名。',
      );
    });

    test('官方物料库：button 的 radius 查令牌，text 的 style 也查', () {
      final registry = FideBlockRegistry.load(
        '${_workspaceRoot().path}/blocks',
      );
      expect(registry.specs, isNotEmpty, reason: '官方物料库缺失应让用例失败，不得静默跳过。');

      final page = _page([
        const FideNode(
          id: 'cta',
          kind: FideNodeKind.leaf,
          widget: 'ntars.button',
          foldTo: FideFoldTo.none,
          props: {'label': '继续', 'radius': 'radius/bogus'},
        ),
        const FideNode(
          id: 'title',
          kind: FideNodeKind.leaf,
          widget: 'ntars.text',
          foldTo: FideFoldTo.none,
          props: {'value': '标题', 'style': 'display/medium'},
        ),
      ]);

      final diagnostics = FideValidator.standard(blocks: registry).validate(page);
      final hits = _tokenHits(diagnostics).toList();
      expect(
        hits.map((d) => d.nodeId).toList(),
        ['cta'],
        reason: '只应命中 radius 写错的那个节点；style 合法则不报。',
      );
    });

    test('官方物料库：text 的 maxLines 是 int 不是令牌，填数字不报', () {
      final registry = FideBlockRegistry.load(
        '${_workspaceRoot().path}/blocks',
      );
      final page = _page([
        const FideNode(
          id: 'meta',
          kind: FideNodeKind.leaf,
          widget: 'ntars.text',
          foldTo: FideFoldTo.none,
          props: {'value': '三行', 'maxLines': 3},
        ),
      ]);
      final diagnostics = FideValidator.standard(blocks: registry).validate(page);
      expect(_tokenHits(diagnostics), isEmpty);
    });

    // T-M1-01 补充：priority-range 规则（§6.12 表格第 4 条）
    group('priority-range', () {
      test('priority 超出 [0, 4] 报 error', () {
        final page = _page([
          const FideNode(
            id: 'overflow',
            kind: FideNodeKind.container,
            layout: FideLayout(dir: FideLayoutDir.column),
            foldTo: FideFoldTo.none,
            priority: 999,
          ),
        ]);

        final diagnostics = FideValidator.standard().validate(page);
        final hits = diagnostics.where((d) => d.rule == 'priority-range').toList();
        expect(hits, hasLength(1));
        expect(
          hits.single.message,
          contains('priority'),
          reason: '超出定义域的 priority 必须被拦截',
        );
      });

      test('priority = -1 报 error', () {
        final page = _page([
          const FideNode(
            id: 'negative',
            kind: FideNodeKind.container,
            layout: FideLayout(dir: FideLayoutDir.column),
            foldTo: FideFoldTo.none,
            priority: -1,
          ),
        ]);

        final diagnostics = FideValidator.standard().validate(page);
        final hits = diagnostics.where((d) => d.rule == 'priority-range').toList();
        expect(hits, hasLength(1));
      });

      test('priority 在 [1, 3] 内不报', () {
        for (final p in [1, 2, 3]) {
          final page = _page([
            FideNode(
              id: 'ok',
              kind: FideNodeKind.container,
              // ignore: prefer_const_constructors — loop variable p prevents const
              layout: FideLayout(dir: FideLayoutDir.column),
              foldTo: FideFoldTo.none,
              priority: p,
            ),
          ]);

          final diagnostics = FideValidator.standard().validate(page);
          expect(
            diagnostics.where((d) => d.rule == 'priority-range'),
            isEmpty,
            reason: 'priority=$p 应在合法范围内',
          );
        }
      });
    });

    // T-M1-01 补充：container-has-children 规则（§6.12 表格第 7 条，warning 级）
    group('container-has-children', () {
      test('容器没有子节点报 warning（非阻断）', () {
        final page = _page([
          const FideNode(
            id: 'empty-box',
            kind: FideNodeKind.container,
            layout: FideLayout(dir: FideLayoutDir.column),
            foldTo: FideFoldTo.none,
          ),
        ]);

        final diagnostics = FideValidator.standard().validate(page);
        final hits = diagnostics.where((d) => d.rule == 'container-has-children').toList();
        expect(hits, hasLength(1));
        expect(
          hits.single.severity.blocks,
          isFalse,
          reason: 'container-has-children 是 warning，不阻断 codegen',
        );
      });

      test('容器有子节点不报', () {
        final page = _page([
          // ignore: prefer_const_constructors — FideLayout/FideNode have non-const methods
          FideNode(
            id: 'box',
            kind: FideNodeKind.container,
            // ignore: prefer_const_constructors — same reason
            layout: FideLayout(dir: FideLayoutDir.column),
            foldTo: FideFoldTo.none,
            children: [
              // ignore: prefer_const_constructors — same reason
              FideNode(
                id: 'box.child',
                kind: FideNodeKind.leaf,
                widget: 'ntars.text',
                foldTo: FideFoldTo.none,
              ),
            ],
          ),
        ]);

        final diagnostics = FideValidator.standard().validate(page);
        expect(
          diagnostics.where((d) => d.rule == 'container-has-children'),
          isEmpty,
        );
      });

      test('叶子节点不检查 children 规则', () {
        final page = _page([
          const FideNode(
            id: 'leaf',
            kind: FideNodeKind.leaf,
            widget: 'ntars.text',
            foldTo: FideFoldTo.none,
          ),
        ]);

        final diagnostics = FideValidator.standard().validate(page);
        expect(
          diagnostics.where((d) => d.rule == 'container-has-children'),
          isEmpty,
        );
      });
    });
  });

  group('base + delta 合成', () {
    test('delta 命中即胜出', () {
      const delta = FideDelta(
        version: 1,
        page: 'home',
        overrides: {
          'hero.title/compact/props.style': FideOverride(
            nodeId: 'hero.title',
            breakpoint: 'compact',
            path: 'props.style',
            value: 'display/small',
          ),
        },
      );

      final resolved = FideCodegen.resolve(
        nodeId: 'hero.title',
        breakpoint: 'compact',
        path: 'props.style',
        base: 'display/medium',
        delta: delta,
      );

      expect(resolved.effective, 'display/small');
      expect(resolved.origin, FideValueOrigin.patch);
      expect(resolved.hasConflict, isTrue);
    });

    test('未命中走 base', () {
      final resolved = FideCodegen.resolve(
        nodeId: 'hero.title',
        breakpoint: 'expanded',
        path: 'props.style',
        base: 'display/medium',
        delta: FideDelta.empty('home'),
      );

      expect(resolved.effective, 'display/medium');
      expect(resolved.origin, FideValueOrigin.auto);
      expect(resolved.hasConflict, isFalse);
    });
  });

  // T-M3-04：同步率的三态必须全部可达，否则面板上的 orphan 恒 0，
  // 「有人绕过系统」这件事会被计数吞掉（手册 §6.7）。
  group('同步率三态与回收（T-M3-04）', () {
    FideNode title({
      Map<String, Object?> props = const {
        'style': 'display/medium',
        'maxLines': 2,
      },
    }) => FideNode(
      id: 'hero.title',
      kind: FideNodeKind.leaf,
      widget: 'ntars.text',
      props: props,
      foldTo: FideFoldTo.none,
    );

    FideNode heroBox({
      FideLayoutDir dir = FideLayoutDir.row,
      double gap = 16,
      List<FideNode> children = const [],
    }) => FideNode(
      id: 'hero',
      kind: FideNodeKind.container,
      layout: FideLayout(dir: dir, gap: gap),
      foldTo: FideFoldTo.none,
      priority: 1,
      children: children,
    );

    test('读数带节点与档位：冲突仲裁靠它精确定位（§6.8）', () {
      final resolved = FideCodegen.resolve(
        nodeId: 'hero.title',
        breakpoint: 'compact',
        path: 'props.style',
        base: 'display/medium',
        delta: FideDelta.empty('test'),
      );
      expect(resolved.nodeId, 'hero.title');
      expect(resolved.breakpoint, 'compact');
    });

    test('三态判定：auto / patch / orphan 全部可达（判据 8）', () {
      const delta = FideDelta(
        version: 1,
        page: 'test',
        overrides: {
          'hero.title/compact/props.style': FideOverride(
            nodeId: 'hero.title',
            breakpoint: 'compact',
            path: 'props.style',
            value: 'display/small',
          ),
        },
      );

      final auto = FideCodegen.resolve(
        nodeId: 'hero.title',
        breakpoint: 'expanded',
        path: 'props.style',
        base: 'display/medium',
        delta: delta,
      );
      final patch = FideCodegen.resolve(
        nodeId: 'hero.title',
        breakpoint: 'compact',
        path: 'props.style',
        base: 'display/medium',
        delta: delta,
      );
      final orphan = FideCodegen.resolve(
        nodeId: 'hero.title',
        breakpoint: 'compact',
        path: 'props.style',
        base: null,
        delta: delta,
      );

      expect(auto.origin, FideValueOrigin.auto);
      expect(patch.origin, FideValueOrigin.patch);
      expect(orphan.origin, FideValueOrigin.orphan);
      expect(orphan.isOrphan, isTrue);
      expect(
        orphan.hasConflict,
        isFalse,
        reason: '无主覆盖不是冲突：没有可对比的新基线，只有残留',
      );
    });

    test('删掉一个 base 节点后 orphan 计数大于 0', () {
      final page = _page([title()]);
      const delta = FideDelta(
        version: 1,
        page: 'test',
        overrides: {
          'hero.deleted/compact/props.style': FideOverride(
            nodeId: 'hero.deleted',
            breakpoint: 'compact',
            path: 'props.style',
            value: 'display/small',
          ),
        },
      );

      final values = FideCodegen.resolveDocument(page: page, delta: delta);
      final metrics = FideMetrics.fromValues(values);

      expect(values.where((v) => v.isOrphan).length, 1);
      expect(metrics.orphanCount, 1);
      expect(metrics.ratioOf(FideValueOrigin.orphan), greaterThan(0));
      expect(
        metrics.alerts.map((a) => a.kind),
        contains(FideValueOrigin.orphan),
        reason: '无主覆盖超过 10% 要报警：2 个属性 + 1 条无主 ≈ 33%',
      );
    });

    test('节点还在但属性被删：那条覆盖同样是无主的', () {
      final page = _page([
        title(props: const {'style': 'display/medium'}),
      ]);
      const delta = FideDelta(
        version: 1,
        page: 'test',
        overrides: {
          'hero.title/compact/props.maxLines': FideOverride(
            nodeId: 'hero.title',
            breakpoint: 'compact',
            path: 'props.maxLines',
            value: 3,
          ),
        },
      );

      final orphans = FideCodegen
          .resolveDocument(page: page, delta: delta)
          .where((v) => v.isOrphan)
          .toList();

      expect(orphans.length, 1);
      expect(orphans.single.path, 'props.maxLines');
      expect(orphans.single.delta, 3);
    });

    test('布局覆设计入读数：只改 gap 也会让 patch 比例上升', () {
      final page = _page([heroBox(children: [title()])]);
      const delta = FideDelta(
        version: 1,
        page: 'test',
        overrides: {
          'hero/expanded/layout.gap': FideOverride(
            nodeId: 'hero',
            breakpoint: 'expanded',
            path: 'layout.gap',
            value: 8.0,
          ),
        },
      );

      final metrics = FideMetrics.fromValues(
        FideCodegen.resolveDocument(page: page, delta: delta),
      );

      expect(metrics.patchCount, 1);
      expect(
        metrics.ratioOf(FideValueOrigin.patch),
        greaterThan(0),
        reason: '只统计 props 会让「只改了布局」的微调在面板上完全不可见',
      );
      expect(metrics.orphanCount, 0);
    });

    test('withoutOverride 只删一处：同节点其它档位与属性都留着', () {
      const delta = FideDelta(
        version: 1,
        page: 'test',
        overrides: {
          'hero.title/compact/props.style': FideOverride(
            nodeId: 'hero.title',
            breakpoint: 'compact',
            path: 'props.style',
            value: 'display/small',
          ),
          'hero.title/expanded/props.style': FideOverride(
            nodeId: 'hero.title',
            breakpoint: 'expanded',
            path: 'props.style',
            value: 'display/large',
          ),
          'hero.title/compact/props.maxLines': FideOverride(
            nodeId: 'hero.title',
            breakpoint: 'compact',
            path: 'props.maxLines',
            value: 5,
          ),
        },
      );

      final next = delta.withoutOverride(
        nodeId: 'hero.title',
        breakpoint: 'compact',
        path: 'props.style',
      );

      expect(next.overrides.length, 2);
      expect(next.pick('hero.title', 'expanded', 'props.style')?.value, 'display/large');
      expect(next.pick('hero.title', 'compact', 'props.maxLines')?.value, 5);
      expect(next.pick('hero.title', 'compact', 'props.style'), isNull);
      expect(
        identical(
          next.withoutOverride(
            nodeId: 'hero.title',
            breakpoint: 'compact',
            path: 'props.style',
          ),
          next,
        ),
        isTrue,
        reason: '删不存在的键返回同一实例，调用方据 identical 判断「没事发生」',
      );
    });

    test('全 auto 时比例是 0 而不是 NaN', () {
      final metrics = FideMetrics.fromValues(
        FideCodegen.resolveDocument(
          page: _page([title()]),
          delta: FideDelta.empty('test'),
        ),
      );
      expect(metrics.orphanCount, 0);
      expect(metrics.ratioOf(FideValueOrigin.orphan), 0);
      expect(metrics.alerts, isEmpty);
    });
  });

  group('覆盖层往返', () {
    test('空 delta 往返：解析 → 序列化 → 再解析，逐字段相等', () {
      const source = '''
version: 1
page: home
overrides: {}
''';
      final first = FideDelta.parse(source);
      expect(first.overrides, isEmpty);
      expect(first.page, 'home');
      expect(first.version, 1);

      final second = FideDelta.parse(first.toYaml());
      expect(second.version, first.version);
      expect(second.page, first.page);
      expect(second.overrides.keys, first.overrides.keys);

      // 再转一次字符串必须逐字节相同：稳定输出才谈得上「打开再保存不改文件」。
      expect(second.toYaml(), first.toYaml());
    });

    test('含 3 条覆盖的 delta 往返，逐字段相等', () {
      const source = '''
version: 1
page: home
overrides:
  hero.title:
    compact:
      props.style: display/small
    expanded:
      props.style: display/medium
  hero:
    expanded:
      layout.dir: row
''';
      final first = FideDelta.parse(source);
      expect(
        first.overrides.length,
        3,
        reason: '嵌套结构必须展平成三条 nodeId/档位/路径 单键，否则面板查不到。',
      );
      expect(first.pick('hero.title', 'compact', 'props.style')?.value, 'display/small');
      expect(first.pick('hero', 'expanded', 'layout.dir')?.value, 'row');

      final second = FideDelta.parse(first.toYaml());
      for (final key in first.overrides.keys) {
        final a = first.overrides[key]!;
        final b = second.overrides[key]!;
        expect(b.nodeId, a.nodeId);
        expect(b.breakpoint, a.breakpoint);
        expect(b.path, a.path);
        expect(b.value, a.value, reason: '值必须在往返中保型，类型变了下游校验就失效。');
      }
      expect(second.toYaml(), first.toYaml(), reason: '稳定输出：两次序列化必须逐字节一致。');
    });

    test('路径里带令牌斜杠（值含 /）不被误当成层级', () {
      const source = '''
version: 1
page: home
overrides:
  hero.title:
    medium:
      props.style: display/small
''';
      final delta = FideDelta.parse(source);
      // 令牌值 display/small 里的斜杠属于值，不属于路径段。
      expect(delta.overrides.keys.single, 'hero.title/medium/props.style');
      expect(delta.overrides.values.single.value, 'display/small');
    });

    test('数值与布尔保型：16.0 不会退化成 int，字符串 "123" 不会变成 int', () {
      const delta = FideDelta(
        version: 1,
        page: 'home',
        overrides: {
          'x/compact/layout.gap': FideOverride(
            nodeId: 'x',
            breakpoint: 'compact',
            path: 'layout.gap',
            value: 16.0,
          ),
          'x/compact/props.label': FideOverride(
            nodeId: 'x',
            breakpoint: 'compact',
            path: 'props.label',
            value: '123',
          ),
          'x/compact/props.enabled': FideOverride(
            nodeId: 'x',
            breakpoint: 'compact',
            path: 'props.enabled',
            value: false,
          ),
        },
      );

      final round = FideDelta.parse(delta.toYaml());
      expect(round.pick('x', 'compact', 'layout.gap')!.value, isA<double>());
      expect(round.pick('x', 'compact', 'layout.gap')!.value, 16.0);
      expect(round.pick('x', 'compact', 'props.label')!.value, isA<String>());
      expect(round.pick('x', 'compact', 'props.enabled')!.value, isFalse);
    });

    test('仓库里的示例 delta 能被真实解析', () {
      // 测试工作目录随调用方式变化（包根或仓库根），所以往上找到工作区根再拼，
      // 不写死 '../..'——写死会在某一种调用方式下静默错位。
      final sample = File(
        '${_workspaceRoot().path}/templates/starter_app/design/deltas/home.delta.yaml',
      );
      expect(
        sample.existsSync(),
        isTrue,
        reason: '示例文件缺失应让用例失败，而不是静默跳过变成假绿。',
      );
      final delta = FideDelta.parse(sample.readAsStringSync());
      expect(delta.page, 'home');
      expect(delta.overrides.length, 3);
      expect(delta.pick('hero', 'expanded', 'layout.dir')?.value, 'row');
    });

    test('非法档位名报中文错并给出合法值', () {
      const source = '''
version: 1
page: home
overrides:
  hero.title:
    tiny:
      props.style: display/small
''';
      expect(
        () => FideDelta.parse(source),
        throwsA(
          isA<FideDeltaFormatException>().having(
            (e) => e.toString(),
            '消息',
            allOf(contains('tiny'), contains('compact')),
          ),
        ),
        reason: '非法档位名不会报错、只会永远不生效，必须解析期拦住。',
      );
    });

    test('缺少 page 报中文错', () {
      expect(
        () => FideDelta.parse('version: 1\noverrides: {}\n'),
        throwsA(
          isA<FideDeltaFormatException>().having(
            (e) => e.message,
            '消息',
            contains('page'),
          ),
        ),
      );
    });
  });

  group('断点策略表', () {
    test('按容器宽度归类，数值取自 Material 3', () {
      expect(FideBreakpoints.classify(0).id, 'compact');
      expect(FideBreakpoints.classify(599.9).id, 'compact');
      expect(FideBreakpoints.classify(600).id, 'medium');
      expect(FideBreakpoints.classify(840).id, 'expanded');
      expect(FideBreakpoints.classify(1200).id, 'large');
    });

    test('span 只向更窄档位继承', () {
      const span = FideSpan(byBreakpoint: {'compact': 4, 'expanded': 12});
      // compact 直接命中。
      expect(span.spanOf('compact'), 4);
      // medium 未声明 → 继承 compact（更窄），不继承 expanded。
      expect(span.spanOf('medium'), 4);
      expect(span.spanOf('expanded'), 12);
    });
  });

  group('设计令牌', () {
    test('display/medium 已注册，拼错的键不存在', () {
      expect(FideTokens.contains('display/medium'), isTrue);
      expect(
        FideTokens.contains('Display/Medium'),
        isFalse,
        reason: '不做大小写模糊匹配——给拼写错误开后门',
      );
      expect(FideTokens.lookup('display/medium')!.value, 32);
    });
  });

  group('意图解析', () {
    test('合法文档解析成功', () {
      const source = '''
version: 1
page:
  id: home
  route: /
  priority: 1
  role: landing
  sections:
    - id: hero
      kind: container
      foldTo: none
''';
      final result = FideIntent.parse(source);
      result as FideParseSuccess;
      expect(result.intent.page.id, 'home');
      expect(result.intent.page.sections.single.id, 'hero');
      expect(result.intent.page.sections.single.foldTo, FideFoldTo.none);
    });

    test('foldTo 缺失在解析阶段就报 error', () {
      const source = '''
version: 1
page:
  id: home
  route: /
  role: landing
  sections:
    - id: hero
      kind: container
''';
      final result = FideIntent.parse(source);
      expect(result, isA<FideParseError>());
    });

    test('语法错误返回 FideParseError 而不是抛异常', () {
      final result = FideIntent.parse('version: [broken');
      expect(result, isA<FideParseError>());
    });
  });

  group('codegen 端到端', () {
    FideIntent sampleIntent() {
      final result = FideIntent.parse('''version: 1
page:
  id: home
  route: /
  priority: 1
  role: landing
  sections:
    - id: hero
      kind: container
      foldTo: none
      layout: { dir: column, gap: 16 }
      children:
        - id: hero.title
          kind: leaf
          widget: ntars.text
          foldTo: none
          props: { value: 标题, style: display/medium }
''');
      return switch (result) {
        FideParseSuccess(:final intent) => intent,
        FideParseError() => throw StateError('样例意图解析失败'),
      };
    }

    test('四档生成 + delta 合成，输出确定性', () {
      final intent = sampleIntent();
      final delta = FideDelta.parse('''version: 1
page: home
overrides:
  hero.title:
    compact:
      props.style: display/small
  hero:
    expanded:
      layout.dir: row
''');
      final codegen = FideCodegen(emitters: fideOfficialEmitters());
      final first = codegen.generate(intent, delta);
      final second = codegen.generate(intent, delta);

      expect(first.map((f) => f.nodeId), [
        'home/compact',
        'home/medium',
        'home/expanded',
        'home/large',
      ]);
      expect(first.map((f) => f.source), second.map((f) => f.source));
      expect(first.first.source, contains("identifier: 'hero.title'"));
      expect(first.first.source, contains('fontSize: 28.0'));
      expect(first.first.source, isNot(contains('fontSize: 32.0')));

      final expanded = first.firstWhere((f) => f.nodeId == 'home/expanded').source;
      expect(expanded, contains('Axis.horizontal'));
      expect(expanded, contains('fontSize: 32.0'));
    });

    test('生成物中的锚点可被 ast_writer 定位', () {
      final intent = sampleIntent();
      final delta = FideDelta.empty('home');
      final source = '''
Widget build(BuildContext context) {
  return ${FideCodegen(emitters: fideOfficialEmitters()).generate(intent, delta).first.source};
}
''';
      final located = FideAstWriter.locateDetailed(source, 'hero');
      expect(located.isFound, isTrue, reason: '生成物必须能按稳定 id 写回。');
      expect(
        source.substring(
          located.range!.offset,
          located.range!.offset + located.range!.length,
        ),
        contains('Text('),
      );
    });

    test('delta withOverride 同键替换且校验路径', () {
      const delta = FideDelta(version: 1, page: 'home');
      final first = delta.withOverride(
        nodeId: 'hero.title',
        breakpoint: 'compact',
        path: 'props.value',
        value: '甲',
      );
      final second = first.withOverride(
        nodeId: 'hero.title',
        breakpoint: 'compact',
        path: 'props.value',
        value: '乙',
      );
      expect(second.overrides, hasLength(1));
      expect(second.pick('hero.title', 'compact', 'props.value')!.value, '乙');
      expect(
        () => delta.withOverride(
          nodeId: 'bad/id',
          breakpoint: 'compact',
          path: 'props.value',
          value: 'x',
        ),
        throwsArgumentError,
      );
    });

    test('ast_writer 拒绝写入语法错误的生成产物', () async {
      final dir = Directory.systemTemp.createTempSync('fide_ast_writer_');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}/broken.page.dart');

      await expectLater(
        FideAstWriter.writeGeneratedFile(
          path: file.path,
          source: 'void main() {',
        ),
        throwsA(isA<FideSyntaxException>()),
      );
      expect(file.existsSync(), isFalse, reason: '语法体检失败时绝不能落盘半成品。');
    });

    test('delta 页面不匹配时拒绝生成', () {
      expect(
        () => FideCodegen(emitters: fideOfficialEmitters())
            .generate(sampleIntent(), FideDelta.empty('other')),
        throwsArgumentError,
      );
    });

    test('模板产物与 CLI 渲染的同源码语法自检通过', () {
      final generated = File(
        '${_workspaceRoot().path}/templates/starter_app/lib/generated/home.page.dart',
      ).readAsStringSync();
      expect(FideAstWriter.checkSyntax(generated), isEmpty);
    });

    // F1.1: delta 合并边界测试
    test('clearNode 清空某节点全部覆盖', () {
      const delta = FideDelta(
        version: 1,
        page: 'home',
        overrides: {
          'hero.title/compact/props.style': FideOverride(
            nodeId: 'hero.title',
            breakpoint: 'compact',
            path: 'props.style',
            value: 'display/small',
          ),
          'hero/expanded/layout.dir': FideOverride(
            nodeId: 'hero',
            breakpoint: 'expanded',
            path: 'layout.dir',
            value: 'row',
          ),
        },
      );

      final cleared = delta.clearNode('hero.title');
      expect(cleared.overrides.length, 1);
      expect(cleared.pick('hero.title', 'compact', 'props.style'), isNull);
      expect(cleared.pick('hero', 'expanded', 'layout.dir')?.value, 'row');
    });

    test('clearNode 对空 delta 无副作用', () {
      final cleared = FideDelta.empty('home').clearNode('nonexistent');
      expect(cleared.overrides, isEmpty);
    });

    test('同键多次 withOverride 只保留最后一条', () {
      const delta = FideDelta(version: 1, page: 'home');

      final first = delta.withOverride(
        nodeId: 'x',
        breakpoint: 'compact',
        path: 'props.label',
        value: '甲',
      );
      final second = first.withOverride(
        nodeId: 'x',
        breakpoint: 'compact',
        path: 'props.label',
        value: '乙',
      );

      expect(second.overrides.length, 1);
      expect(second.pick('x', 'compact', 'props.label')!.value, '乙');
    });

    test('未知 nodeId 的 withOverride 不抛异常（delta 独立于 intent）', () {
      const delta = FideDelta(version: 1, page: 'home');

      // withOverride 只校验 nodeId 非空且不含斜杠，不校验节点是否在 intent 中存在。
      // delta 是独立于 intent 的数据结构，生成器在合成时才会检查 nodeId 是否存在。
      final result = delta.withOverride(
        nodeId: 'nonexistent',
        breakpoint: 'compact',
        path: 'props.label',
        value: 'x',
      );
      expect(result.overrides.length, 1);
      expect(result.pick('nonexistent', 'compact', 'props.label')?.value, 'x');
    });

    test('空 delta 的 pathsOf 返回空集', () {
      final empty = FideDelta.empty('home');
      expect(empty.pathsOf('any', 'compact'), isEmpty);
    });

    // F1.2: intent YAML 往返测试
    test('FideIntent.toYaml 字段顺序稳定', () {
      const intent = FideIntent(
        version: 1,
        page: FidePage(
          id: 'home',
          route: '/',
          priority: 1,
          role: FidePageRole.landing,
          sections: [
            FideNode(
              id: 'a',
              kind: FideNodeKind.leaf,
              widget: 'ntars.text',
              foldTo: FideFoldTo.none,
            ),
          ],
        ),
      );

      final first = intent.toYaml();
      final second = intent.toYaml();
      expect(second, first, reason: '同一 intent 两次 toYaml 必须逐字节一致。');
    });

    test('非法 foldTo 值报错并给出可读信息', () {
      const source = '''
version: 1
page:
  id: home
  route: /
  priority: 1
  role: landing
  sections:
    - id: hero
      kind: container
      foldTo: invalid_value
''';
      final result = FideIntent.parse(source);
      expect(result, isA<FideParseError>());

      final errors = (result as FideParseError).diagnostics;
      expect(errors.any((e) => e.message.contains('foldTo')), isTrue,
          reason: '非法 foldTo 必须报告具体字段名，方便定位到出错位置。');
    });

    // F1.3: AST 写回边界测试
    test('identifier 不存在时 replaceNodeArgument 返回失败', () {
      const source = '''
Widget build(BuildContext context) {
  return Column(children: [
    Semantics(identifier: 'hero.title', child: Text('标题')),
  ]);
}
''';
      final result = FideAstWriter.replaceNodeArgument(
        source: source,
        identifier: 'nonexistent',
        argument: 'maxLines',
        replacement: '3',
      );
      expect(result.success, isFalse);
    });

    test('节点被删后 replaceNodeArgument 返回失败', () {
      const source = '''
Widget build(BuildContext context) {
  return Column(children: [
    Semantics(identifier: 'hero.title', child: Text('标题')),
  ]);
}
''';
      // 源中只有 hero.title，尝试写回已不存在的 hero.subtitle
      final result = FideAstWriter.replaceNodeArgument(
        source: source,
        identifier: 'hero.subtitle',
        argument: 'maxLines',
        replacement: '3',
      );
      expect(result.success, isFalse);
    });

    test('writeGeneratedFile 对已存在且语法正确的文件覆盖写入', () async {
      final dir = Directory.systemTemp.createTempSync('fide_ast_writer_');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}/home.page.dart');

      // 先写入一个合法的 Flutter 文件
      await file.writeAsString('''
Widget build(BuildContext context) {
  return Text('hello');
}
''');

      // 用新的合法源码覆盖写入
      await FideAstWriter.writeGeneratedFile(
        path: file.path,
        source: '''
Widget build(BuildContext context) {
  return Semantics(
    identifier: 'hero.title',
    child: Text('标题'),
  );
}
''',
      );

      expect(file.existsSync(), isTrue);
      final content = file.readAsStringSync();
      expect(content, contains("identifier: 'hero.title'"));
    });

    test('writeGeneratedFile 对语法错误拒绝写入且原文件不变', () async {
      final dir = Directory.systemTemp.createTempSync('fide_ast_writer_');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}/home.page.dart');

      // 先写入一个合法的 Flutter 文件
      await file.writeAsString('''
Widget build(BuildContext context) {
  return Text('hello');
}
''');

      final originalContent = file.readAsStringSync();

      // 尝试写入语法错误的源码
      await expectLater(
        FideAstWriter.writeGeneratedFile(
          path: file.path,
          source: 'Widget build( { broken',
        ),
        throwsA(isA<FideSyntaxException>()),
      );

      // 原文件内容不应改变
      expect(file.readAsStringSync(), originalContent);
    });
  });

  group('AST 锚点定位', () {
    // 生成器产出的形态：Semantics 包住 child，identifier 是字符串字面量。
    const anchored = '''
Widget build() {
  return Semantics(
    identifier: 'hero.title',
    child: Text('标题'),
  );
}
''';

    test('命中单处：返回 child 表达式区间', () {
      final range = FideAstWriter.locateByIdentifier(anchored, 'hero.title');
      expect(range, isNotNull, reason: '锚点存在时必须命中，否则写回永远不生效。');
      expect(
        anchored.substring(range!.offset, range.offset + range.length),
        "Text('标题')",
        reason: '区间必须精确覆盖 child 的表达式源码，多一个字符就会改坏括号。',
      );
    });

    test('未命中返回 null 且给出可读原因', () {
      final result = FideAstWriter.locateDetailed(anchored, 'hero.subtitle');
      expect(result.range, isNull);
      expect(result.message, contains('未找到'));
    });

    test('多重匹配返回 null 并留诊断', () {
      const duplicated = '''
Widget build() {
  return Column(children: [
    Semantics(identifier: 'hero.title', child: Text('甲')),
    Semantics(identifier: 'hero.title', child: Text('乙')),
  ]);
}
''';
      final result = FideAstWriter.locateDetailed(duplicated, 'hero.title');
      expect(
        result.range,
        isNull,
        reason: 'id 本应唯一；出现两处说明生成链路有 bug，猜一处会默默改错节点。',
      );
      expect(result.message, contains('2 次'));
    });

    test('语法错误的源码返回 null 而不是抛异常', () {
      final result = FideAstWriter.locateDetailed('Widget build( {', 'x');
      expect(result.range, isNull);
      expect(result.message, contains('语法错误'));
    });

    test('嵌套锚点各自定位，互不吞并', () {
      const nested = '''
Widget build() {
  return Semantics(
    identifier: 'outer',
    child: Semantics(identifier: 'inner', child: Text('内层')),
  );
}
''';
      final outer = FideAstWriter.locateByIdentifier(nested, 'outer')!;
      final inner = FideAstWriter.locateByIdentifier(nested, 'inner')!;
      expect(
        nested.substring(inner.offset, inner.offset + inner.length),
        "Text('内层')",
      );
      expect(
        nested.substring(outer.offset, outer.offset + outer.length),
        contains("identifier: 'inner'"),
        reason: '外层区间应包住内层 Semantics 整段，而不是只取 Text。',
      );
    });
  });
  group('意图写回与 AST 参数替换', () {
    test('FideIntent.toYaml 往返保留节点、属性类型与 span', () {
      const intent = FideIntent(
        version: 1,
        page: FidePage(
          id: 'home',
          route: '/',
          priority: 1,
          role: FidePageRole.landing,
          sections: [
            FideNode(
              id: 'hero',
              kind: FideNodeKind.container,
              foldTo: FideFoldTo.none,
              layout: FideLayout(
                dir: FideLayoutDir.column,
                gap: 16,
                span: FideSpan(byBreakpoint: {'compact': 12}),
              ),
              children: [
                FideNode(
                  id: 'hero.title',
                  kind: FideNodeKind.leaf,
                  widget: 'ntars.text',
                  foldTo: FideFoldTo.none,
                  props: {'value': '标题', 'maxLines': 2},
                ),
              ],
            ),
          ],
        ),
      );
      final result = FideIntent.parse(intent.toYaml());
      result as FideParseSuccess;
      expect(result.intent.page.sections.single.children.single.props['maxLines'], 2);
      expect(result.intent.page.sections.single.layout?.span?.byBreakpoint['compact'], 12);
      expect(result.intent.page.sections.single.id, 'hero');
    });

    test('FideProject.writeIntent 落盘后可重新打开', () {
      final root = Directory.systemTemp.createTempSync('fide_intent_');
      try {
        File('${root.path}/pubspec.yaml').writeAsStringSync('name: demo\n');
        final project = FideProject.open(root.path)!;
        final intent = FideIntent(
          version: 1,
          page: FidePage(
            id: 'home',
            route: '/',
            priority: 1,
            role: FidePageRole.landing,
            sections: [_leaf('hero.title', foldTo: FideFoldTo.none)],
          ),
        );
        project.writeIntent('home', intent);
        final reopened = FideProject.open(root.path)!.readIntent('home');
        expect(reopened, isA<FideParseSuccess>());
        expect((reopened as FideParseSuccess).intent.page.sections.single.id, 'hero.title');
      } finally {
        root.deleteSync(recursive: true);
      }
    });

    test('replaceNodeArgument 只替换目标节点参数，重复锚点拒绝写入', () {
      const source = '''
Widget build(BuildContext context) {
  return Column(children: [
    Semantics(identifier: 'hero.title', child: Text('标题', maxLines: 2)),
    Semantics(identifier: 'hero.subtitle', child: Text('副标题', maxLines: 2)),
  ]);
}
''';
      final result = FideAstWriter.replaceNodeArgument(
        source: source,
        identifier: 'hero.title',
        argument: 'maxLines',
        replacement: '3',
      );
      expect(result.success, isTrue, reason: result.error);
      expect(result.source, contains("identifier: 'hero.title', child: Text('标题', maxLines: 3)"));
      expect(result.source, contains("identifier: 'hero.subtitle', child: Text('副标题', maxLines: 2)"));
      expect(FideAstWriter.checkSyntax(result.source!), isEmpty);

      final missing = FideAstWriter.replaceNodeArgument(
        source: source,
        identifier: 'missing',
        argument: 'maxLines',
        replacement: '3',
      );
      expect(missing.success, isFalse);
      final duplicatedSource = source.replaceFirst('hero.subtitle', 'hero.title');
      final duplicated = FideAstWriter.replaceNodeArgument(
        source: duplicatedSource,
        identifier: 'hero.title',
        argument: 'maxLines',
        replacement: '3',
      );
      expect(duplicated.success, isFalse);
    });

    // 调用 golden 测试（在 main() 内部）
    _goldenTests();
  });

}
FidePage _page(List<FideNode> sections) => FidePage(
  id: 'test',
  route: '/test',
  priority: 1,
  role: FidePageRole.landing,
  sections: sections,
);

/// 只留 token-ref 规则的诊断。按规则名筛而不是匹配文案：文案会改，
/// 规则名是标识（校验器统一注入，见 `FideValidator.validate`）。
List<FideDiagnostic> _tokenHits(List<FideDiagnostic> diagnostics) =>
    diagnostics.where((d) => d.rule == 'token-ref').toList();

FideNode _leaf(String id, {required FideFoldTo? foldTo, int priority = 2}) =>
    FideNode(
      id: id,
      kind: FideNodeKind.leaf,
      widget: 'ntars.text',
      priority: priority,
      foldTo: foldTo,
    );

/// 向上找到含 `pubspec.yaml` 且声明 `workspace:` 的目录，即仓库根。
///
/// 为什么不写死 `../..`：`dart test packages/ide_core`（仓库根调用）与
/// 在包内 `dart test` 的工作目录不同，写死路径会在其中一种下静默错位，
/// 让「读仓库示例」的用例变成永远跳过。
Directory _workspaceRoot() {
  var dir = Directory.current.absolute;
  while (true) {
    final pubspec = File('${dir.path}/pubspec.yaml');
    if (pubspec.existsSync() &&
        pubspec.readAsStringSync().contains('workspace:')) {
      return dir;
    }
    final parent = dir.parent;
    if (parent.path == dir.path) {
      throw StateError('未能从 ${Directory.current.path} 向上找到工作区根。');
    }
    dir = parent;
  }
}

/// Golden 测试：断点归类（CORE-04）。
void _goldenTests() {
  group('断点归类 golden 用例（CORE-04）', () {

    /// 构建一个多节点意图文档，用于 golden 测试。
    FideIntent goldenIntent() {
      final result = FideIntent.parse('''version: 1
page:
  id: home
  route: /
  priority: 1
  role: landing
  sections:
    - id: hero
      kind: container
      foldTo: none
      layout: { dir: column, gap: 16 }
      children:
        - id: hero.title
          kind: leaf
          widget: ntars.text
          foldTo: none
          props: { value: 标题, style: display/large }
        - id: hero.subtitle
          kind: leaf
          widget: ntars.text
          foldTo: none
          props: { value: 副标题, style: body/medium }
        - id: hero.action
          kind: leaf
          widget: ntars.button
          foldTo: none
          props: { label: 开始 }
    - id: features
      kind: container
      foldTo: none
      layout: { dir: column, gap: 24 }
      children:
        - id: features.card1
          kind: container
          foldTo: none
          layout: { dir: row, gap: 12 }
          children:
            - id: features.card1.icon
              kind: leaf
              widget: ntars.text
              foldTo: none
              props: { value: ★, style: display/medium }
            - id: features.card1.text
              kind: leaf
              widget: ntars.text
              foldTo: none
              props: { value: 特性一, style: title/large }
        - id: features.card2
          kind: container
          foldTo: none
          layout: { dir: row, gap: 12 }
          children:
            - id: features.card2.icon
              kind: leaf
              widget: ntars.text
              foldTo: none
              props: { value: ★, style: display/medium }
            - id: features.card2.text
              kind: leaf
              widget: ntars.text
              foldTo: none
              props: { value: 特性二, style: title/large }
''');
      return switch (result) {
        FideParseSuccess(:final intent) => intent,
        FideParseError() => throw StateError('golden 意图解析失败'),
      };
    }

    test('四档生成各档 fontSize 正确对应断点档位', () {
      final intent = goldenIntent();

      // 无 delta：所有档位使用 base display/large → fontSize: 40.0
      final codegen = FideCodegen(emitters: fideOfficialEmitters());
      final noDelta = codegen.generate(intent, FideDelta.empty('home'));

      // 验证四个断点档位都存在
      expect(noDelta.map((f) => f.nodeId), [
        'home/compact',
        'home/medium',
        'home/expanded',
        'home/large',
      ]);

      // 所有档位（包括 compact）都应使用 display/large → fontSize: 40.0
      for (final fragment in noDelta) {
        expect(fragment.source, contains("fontSize: 40.0"),
            reason: '${fragment.nodeId} 应使用 display/large');
      }

      // 有 delta：compact 档覆盖为 display/small → fontSize: 28.0
      final delta = FideDelta.parse('''version: 1
page: home
overrides:
  hero.title:
    compact:
      props.style: display/small
''');

      final withDelta = codegen.generate(intent, delta);

      // compact 档应使用 delta 覆盖的 display/small → fontSize: 28.0
      final compact = withDelta.firstWhere((f) => f.nodeId == 'home/compact');
      expect(compact.source, contains("fontSize: 28.0"),
          reason: 'compact 档应使用 delta 覆盖的 display/small');

      // compact 档不应包含 display/large 的 fontSize
      expect(compact.source, isNot(contains("fontSize: 40.0")),
          reason: 'compact 档不应使用 base display/large');

      // 其他档位不受 delta 影响，仍使用 display/large → fontSize: 40.0
      for (final fragment in withDelta) {
        if (fragment.nodeId == 'home/compact') continue;
        expect(fragment.source, contains("fontSize: 40.0"),
            reason: '${fragment.nodeId} 不受 delta 影响');
      }

      // hero.subtitle 使用 body/medium → fontSize: 14.0，所有档位都应如此
      for (final fragment in withDelta) {
        expect(fragment.source, contains("fontSize: 14.0"),
            reason: 'body/medium → fontSize: 14.0 应出现在所有档位');
      }
    });

    test('LayoutBuilder 动态断点处理', () {
      final intent = goldenIntent();
      final codegen = FideCodegen(emitters: fideOfficialEmitters());
      final fragments = codegen.generate(intent, FideDelta.empty('home'));

      // 验证所有档位都使用 LayoutBuilder
      for (final fragment in fragments) {
        expect(fragment.source, contains('LayoutBuilder'),
            reason: '${fragment.nodeId} 应使用 LayoutBuilder');
      }

      // 验证所有档位都包含 fontSize: 40.0（display/large）
      for (final fragment in fragments) {
        expect(fragment.source, contains("fontSize: 40.0"),
            reason: '${fragment.nodeId} 应使用 display/large');
      }

      // 验证 body/medium → fontSize: 14.0 出现在所有档位
      for (final fragment in fragments) {
        expect(fragment.source, contains("fontSize: 14.0"),
            reason: 'body/medium → fontSize: 14.0 应出现在所有档位');
      }

      // 验证 display/medium → fontSize: 32.0（features.card1.icon）
      for (final fragment in fragments) {
        expect(fragment.source, contains("fontSize: 32.0"),
            reason: 'display/medium → fontSize: 32.0 应出现在所有档位');
      }

      // 验证 title/large → fontSize: 20.0（features.card1.text）
      for (final fragment in fragments) {
        expect(fragment.source, contains("fontSize: 20.0"),
            reason: 'title/large → fontSize: 20.0 应出现在所有档位');
      }
    });

    test('FideBreakpoints 正确定义四档断点', () {
      // 验证 FideBreakpoints.all 包含四个档位
      expect(FideBreakpoints.ids, ['compact', 'medium', 'expanded', 'large']);
      expect(FideBreakpoints.all.length, 4);

      // 验证各档 minWidth
      final compact = FideBreakpoints.byId('compact');
      expect(compact?.minWidth, 0);
      expect(compact?.cols, 4);

      final medium = FideBreakpoints.byId('medium');
      expect(medium?.minWidth, 600);
      expect(medium?.cols, 8);

      final expanded = FideBreakpoints.byId('expanded');
      expect(expanded?.minWidth, 840);
      expect(expanded?.cols, 12);

      final large = FideBreakpoints.byId('large');
      expect(large?.minWidth, 1200);
      expect(large?.cols, 12);

      // 验证 classify() 按容器宽度正确归类
      expect(FideBreakpoints.classify(0).id, 'compact');
      expect(FideBreakpoints.classify(-1).id, 'compact'); // 负数按 compact
      expect(FideBreakpoints.classify(599).id, 'compact');
      expect(FideBreakpoints.classify(600).id, 'medium');
      expect(FideBreakpoints.classify(839).id, 'medium');
      expect(FideBreakpoints.classify(840).id, 'expanded');
      expect(FideBreakpoints.classify(1199).id, 'expanded');
      expect(FideBreakpoints.classify(1200).id, 'large');
      expect(FideBreakpoints.classify(9999).id, 'large');

      // 验证 colsOf()
      expect(FideBreakpoints.colsOf('compact'), 4);
      expect(FideBreakpoints.colsOf('medium'), 8);
      expect(FideBreakpoints.colsOf('expanded'), 12);
      expect(FideBreakpoints.colsOf('large'), 12);
      expect(FideBreakpoints.colsOf('invalid'), isNull);
    });

    test('span 继承：未声明档位向更窄档位继承', () {
      // span 继承方向：从更窄档位往上取，绝不从更宽的往下取
      const spanCompactOnly = FideSpan(byBreakpoint: {'compact': 4});
      expect(spanCompactOnly.spanOf('compact'), 4);
      // 未声明档位继承自更窄的 compact（而非 null）
      expect(spanCompactOnly.spanOf('medium'), 4);
      expect(spanCompactOnly.spanOf('expanded'), 4);
      expect(spanCompactOnly.spanOf('large'), 4);

      const spanCompactMedium = FideSpan(
          byBreakpoint: {'compact': 4, 'medium': 8});
      expect(spanCompactMedium.spanOf('compact'), 4);
      expect(spanCompactMedium.spanOf('medium'), 8);
      expect(spanCompactMedium.spanOf('expanded'), 8); // 继承 medium
      expect(spanCompactMedium.spanOf('large'), 8); // 继承 medium

      const spanAll = FideSpan(byBreakpoint: {
        'compact': 4,
        'medium': 8,
        'expanded': 6,
        'large': 12,
      });
      expect(spanAll.spanOf('compact'), 4);
      expect(spanAll.spanOf('medium'), 8);
      expect(spanAll.spanOf('expanded'), 6);
      expect(spanAll.spanOf('large'), 12);

      // 部分声明：compact 和 large，medium/expanded 继承 compact
      const spanCompactLarge = FideSpan(
          byBreakpoint: {'compact': 4, 'large': 12});
      expect(spanCompactLarge.spanOf('compact'), 4);
      expect(spanCompactLarge.spanOf('medium'), 4); // 继承 compact
      expect(spanCompactLarge.spanOf('expanded'), 4); // 继承 compact
      expect(spanCompactLarge.spanOf('large'), 12);
    });

    test('FideTokens 字号令牌值正确', () {
      final tokens = FideTokens.all;

      // display 系列
      expect(tokens['display/large']?.value, 40.0);
      expect(tokens['display/medium']?.value, 32.0);
      expect(tokens['display/small']?.value, 28.0);

      // title 系列
      expect(tokens['title/large']?.value, 20.0);
      expect(tokens['title/medium']?.value, 17.0);
      expect(tokens['title/small']?.value, 15.0);

      // body 系列
      expect(tokens['body/large']?.value, 15.0);
      expect(tokens['body/medium']?.value, 14.0);
      expect(tokens['body/small']?.value, 13.0);

      // label 系列
      expect(tokens['label/medium']?.value, 12.0);
      expect(tokens['label/small']?.value, 11.0);

      // 验证 lookup()
      expect(FideTokens.lookup('display/large')?.value, 40.0);
      expect(FideTokens.lookup('nonexistent'), isNull);

      // 验证 contains()
      expect(FideTokens.contains('display/large'), isTrue);
      expect(FideTokens.contains('nonexistent'), isFalse);

      // 验证 namesOf()
      final fontSizeNames = FideTokens.namesOf(FideTokenKind.fontSize);
      expect(fontSizeNames, contains('display/large'));
      expect(fontSizeNames, contains('body/medium'));
    });

  });

  group('覆盖层 golden 用例（CORE-07）', () {
    test('有 delta 时 compact 档使用 display/small，其他档位使用 display/large',
        () {
      final result = FideIntent.parse('''version: 1
page:
  id: home
  route: /
  priority: 1
  role: landing
  sections:
    - id: hero
      kind: container
      foldTo: none
      layout: { dir: column, gap: 16 }
      children:
        - id: hero.title
          kind: leaf
          widget: ntars.text
          foldTo: none
          props: { value: 标题, style: display/large }
        - id: hero.subtitle
          kind: leaf
          widget: ntars.text
          foldTo: none
          props: { value: 副标题, style: body/medium }
        - id: hero.action
          kind: leaf
          widget: ntars.button
          foldTo: none
          props: { label: 开始 }
    - id: features
      kind: container
      foldTo: none
      layout: { dir: column, gap: 24 }
      children:
        - id: features.card1
          kind: container
          foldTo: none
          layout: { dir: row, gap: 12 }
          children:
            - id: features.card1.icon
              kind: leaf
              widget: ntars.text
              foldTo: none
              props: { value: ★, style: display/medium }
            - id: features.card1.text
              kind: leaf
              widget: ntars.text
              foldTo: none
              props: { value: 卡片一, style: body/large }
        - id: features.card2
          kind: container
          foldTo: none
          layout: { dir: row, gap: 12 }
          children:
            - id: features.card2.icon
              kind: leaf
              widget: ntars.text
              foldTo: none
              props: { value: ★, style: display/medium }
            - id: features.card2.text
              kind: leaf
              widget: ntars.text
              foldTo: none
              props: { value: 卡片二, style: body/large }
''');

      final intent = switch (result) {
        FideParseSuccess(:final intent) => intent,
        FideParseError() => throw StateError('意图解析失败'),
      };

      final codegen = FideCodegen(emitters: fideOfficialEmitters());
      final base = codegen.generate(intent, FideDelta.empty('home'));

      // 验证四个断点档位都存在
      expect(base.map((f) => f.nodeId), [
        'home/compact',
        'home/medium',
        'home/expanded',
        'home/large',
      ]);

      // 无 delta：所有档位使用 display/large (40.0)
      for (final fragment in base) {
        expect(fragment.source, contains('fontSize: 40.0'),
            reason: '${fragment.nodeId} 应使用 display/large → 40.0');
      }

      // 有 delta：compact 档使用 display/small (28.0)，其他档位仍用 display/large
      final delta = FideDelta.parse('''version: 1
page: home
overrides:
  hero.title:
    compact:
      props.style: display/small
''');

      final withDelta = codegen.generate(intent, delta);

      // compact 档应使用 delta 覆盖的 display/small → fontSize: 28.0
      final compact = withDelta.firstWhere((f) => f.nodeId == 'home/compact');
      expect(compact.source, contains('fontSize: 28.0'),
          reason: 'compact 档应使用 delta 覆盖的 display/small');

      // compact 档不应包含 display/large 的 fontSize
      expect(compact.source, isNot(contains('fontSize: 40.0')),
          reason: 'compact 档不应使用 base display/large');

      // 其他档位应仍使用 display/large → fontSize: 40.0
      for (final fragment in withDelta) {
        if (fragment.nodeId == 'home/compact') continue;
        expect(fragment.source, contains('fontSize: 40.0'),
            reason: '${fragment.nodeId} 档应使用 display/large → 40.0');
      }
    });

    test('LayoutBuilder 动态断点处理：所有档位使用 LayoutBuilder', () {
      final result = FideIntent.parse('''version: 1
page:
  id: home
  route: /
  priority: 1
  role: landing
  sections:
    - id: hero
      kind: container
      foldTo: none
      layout: { dir: column, gap: 16 }
      children:
        - id: hero.title
          kind: leaf
          widget: ntars.text
          foldTo: none
          props: { value: 标题, style: display/large }
        - id: hero.subtitle
          kind: leaf
          widget: ntars.text
          foldTo: none
          props: { value: 副标题, style: body/medium }
        - id: hero.action
          kind: leaf
          widget: ntars.button
          foldTo: none
          props: { label: 开始 }
    - id: features
      kind: container
      foldTo: none
      layout: { dir: column, gap: 24 }
      children:
        - id: features.card1
          kind: container
          foldTo: none
          layout: { dir: row, gap: 12 }
          children:
            - id: features.card1.icon
              kind: leaf
              widget: ntars.text
              foldTo: none
              props: { value: ★, style: display/medium }
            - id: features.card1.text
              kind: leaf
              widget: ntars.text
              foldTo: none
              props: { value: 卡片一, style: body/large }
        - id: features.card2
          kind: container
          foldTo: none
          layout: { dir: row, gap: 12 }
          children:
            - id: features.card2.icon
              kind: leaf
              widget: ntars.text
              foldTo: none
              props: { value: ★, style: display/medium }
            - id: features.card2.text
              kind: leaf
              widget: ntars.text
              foldTo: none
              props: { value: 卡片二, style: body/large }
''');

      final intent = switch (result) {
        FideParseSuccess(:final intent) => intent,
        FideParseError() => throw StateError('意图解析失败'),
      };

      final codegen = FideCodegen(emitters: fideOfficialEmitters());
      final base = codegen.generate(intent, FideDelta.empty('home'));

      // 所有档位都使用 LayoutBuilder + ConstrainedBox 动态断点处理
      for (final fragment in base) {
        expect(fragment.source, contains('LayoutBuilder'),
            reason: '${fragment.nodeId} 应使用 LayoutBuilder');
        expect(fragment.source, contains('ConstrainedBox'),
            reason: '${fragment.nodeId} 应使用 ConstrainedBox');
      }

      // 验证 fontSize 值正确对应各档位
      final compact = base.firstWhere((f) => f.nodeId == 'home/compact');
      expect(compact.source, contains('fontSize: 40.0'),
          reason: 'compact 档 hero.title 应使用 display/large → 40.0');
      expect(compact.source, contains('fontSize: 14.0'),
          reason: 'compact 档 hero.subtitle 应使用 body/medium → 14.0');

      final expanded = base.firstWhere((f) => f.nodeId == 'home/expanded');
      expect(expanded.source, contains('fontSize: 32.0'),
          reason: 'expanded 档 features.card1.icon 应使用 display/medium → 32.0');
      expect(expanded.source, contains("identifier: 'hero.action'"),
          reason: 'expanded 档应包含 hero.action 节点');
      expect(expanded.source, contains('FilledButton'),
          reason: 'expanded 档 hero.action 应使用 FilledButton');
    });

    test('FideBreakpoints 正确定义四档断点', () {
      const breakpoints = FideBreakpoints.all;
      expect(breakpoints.length, 4);

      final compact = breakpoints[0];
      expect(compact.id, 'compact');
      expect(compact.minWidth, 0.0);
      expect(FideBreakpoints.colsOf(compact.id), 4);

      final medium = breakpoints[1];
      expect(medium.id, 'medium');
      expect(medium.minWidth, 600.0);
      expect(FideBreakpoints.colsOf(medium.id), 8);

      final expanded = breakpoints[2];
      expect(expanded.id, 'expanded');
      expect(expanded.minWidth, 840.0);
      expect(FideBreakpoints.colsOf(expanded.id), 12);

      final large = breakpoints[3];
      expect(large.id, 'large');
      expect(large.minWidth, 1200.0);
      expect(FideBreakpoints.colsOf(large.id), 12);

      // classify() 按容器宽度正确归类
      expect(FideBreakpoints.classify(0).id, 'compact');
      expect(FideBreakpoints.classify(599.9).id, 'compact');
      expect(FideBreakpoints.classify(600).id, 'medium');
      expect(FideBreakpoints.classify(839.9).id, 'medium');
      expect(FideBreakpoints.classify(840).id, 'expanded');
      expect(FideBreakpoints.classify(1199.9).id, 'expanded');
      expect(FideBreakpoints.classify(1200).id, 'large');
      expect(FideBreakpoints.classify(9999).id, 'large');

      // colsOf() 正确返回列数
      expect(FideBreakpoints.colsOf('compact'), 4);
      expect(FideBreakpoints.colsOf('medium'), 8);
      expect(FideBreakpoints.colsOf('expanded'), 12);
      expect(FideBreakpoints.colsOf('large'), 12);
      expect(FideBreakpoints.colsOf('invalid'), isNull);
    });

    test('span 继承：未声明档位向更窄档位继承', () {
      const spanCompactOnly = FideSpan(
        byBreakpoint: {'compact': 4},
      );

      // compact 直接命中。
      expect(spanCompactOnly.spanOf('compact'), 4);

      // medium 未声明 → 继承 compact（更窄）。
      expect(spanCompactOnly.spanOf('medium'), 4);

      // expanded 未声明 → 继承 compact（更窄）。
      expect(spanCompactOnly.spanOf('expanded'), 4);

      // large 未声明 → 继承 compact（更窄）。
      expect(spanCompactOnly.spanOf('large'), 4);

      // 多档位声明：spanMediumExpanded 在 compact 未声明 → 继承 medium。
      const spanMulti = FideSpan(
        byBreakpoint: {'compact': 4, 'medium': 8},
      );
      expect(spanMulti.spanOf('compact'), 4);
      expect(spanMulti.spanOf('medium'), 8);
      expect(spanMulti.spanOf('expanded'), 8); // 继承 medium（更窄）
      expect(spanMulti.spanOf('large'), 8); // 继承 medium（更窄）
    });

    test('FideTokens 字号令牌值正确', () {
      final tokens = FideTokens.all;

      // display 系列
      expect(tokens['display/large']?.value, 40.0);
      expect(tokens['display/medium']?.value, 32.0);
      expect(tokens['display/small']?.value, 28.0);

      // title 系列
      expect(tokens['title/large']?.value, 20.0);
      expect(tokens['title/medium']?.value, 17.0);
      expect(tokens['title/small']?.value, 15.0);

      // body 系列
      expect(tokens['body/large']?.value, 15.0);
      expect(tokens['body/medium']?.value, 14.0);
      expect(tokens['body/small']?.value, 13.0);

      // label 系列
      expect(tokens['label/medium']?.value, 12.0);
      expect(tokens['label/small']?.value, 11.0);

      // 验证 lookup()
      expect(FideTokens.lookup('display/large')?.value, 40.0);
      expect(FideTokens.lookup('nonexistent'), isNull);

      // 验证 contains()
      expect(FideTokens.contains('display/large'), isTrue);
      expect(FideTokens.contains('nonexistent'), isFalse);

      // 验证 namesOf()
      final fontSizeNames = FideTokens.namesOf(FideTokenKind.fontSize);
      expect(fontSizeNames, contains('display/large'));
      expect(fontSizeNames, contains('body/medium'));
    });

  });

}
