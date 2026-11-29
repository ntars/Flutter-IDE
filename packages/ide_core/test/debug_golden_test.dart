import 'package:fide_core/fide_core.dart';
import 'package:fide_design/fide_design.dart';
import 'package:fide_material_sdk/fide_material_sdk.dart';
import 'package:test/test.dart';

void main() {
  test('debug golden output full', () {
    final intent = FideIntent.parse('''version: 1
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
''') as FideParseSuccess;

    final codegen = FideCodegen(emitters: fideOfficialEmitters());
    final fragments = codegen.generate(intent.intent, FideDelta.empty('home'));

    print('\n=== Full home/large source ===');
    final largeFragment = fragments.firstWhere((f) => f.nodeId == 'home/large');
    print(largeFragment.source);

    // Check span inheritance
    print('\n=== Span inheritance ===');
    final spanCompactOnly = FideSpan(byBreakpoint: {'compact': 4});
    print('spanCompactOnly.spanOf(compact) = ${spanCompactOnly.spanOf('compact')}');
    print('spanCompactOnly.spanOf(medium) = ${spanCompactOnly.spanOf('medium')}');
    print('spanCompactOnly.spanOf(expanded) = ${spanCompactOnly.spanOf('expanded')}');
    print('spanCompactOnly.spanOf(large) = ${spanCompactOnly.spanOf('large')}');
  });
}
