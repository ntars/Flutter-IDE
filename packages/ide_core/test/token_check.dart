import 'package:fide_design/fide_design.dart';
import 'package:test/test.dart';

void main() {
  test('check token values', () {
    print('=== FideTokens.all ===');
    for (final entry in FideTokens.all.entries) {
      print('${entry.key}: kind=${entry.value.kind}, value=${entry.value.value}');
    }
    
    print('\n=== display tokens ===');
    for (final key in FideTokens.all.keys.where((k) => k.startsWith('display/'))) {
      final token = FideTokens.all[key];
      print('$key: ${token?.value}');
    }
    
    print('\n=== body tokens ===');
    for (final key in FideTokens.all.keys.where((k) => k.startsWith('body/'))) {
      final token = FideTokens.all[key];
      print('$key: ${token?.value}');
    }
  });
}
