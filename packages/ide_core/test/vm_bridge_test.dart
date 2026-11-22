// VM 桥测试：用 VM Service 的 mock 响应验证点选与热重载翻译。
import 'package:fide_core/fide_core.dart';
import 'package:test/test.dart';
import 'package:vm_service/vm_service.dart';

void main() {
  group('FideVmBridge', () {
    test('readSelection 从 Inspector diagnostics 取稳定 identifier', () async {
      final service = _MockVmService();
      final bridge = FideVmBridge(service);
      addTearDown(bridge.dispose);

      service.callResponse = Response()
        ..json = {
          'description': 'Text',
          'creationLocation': {
            'file': 'lib/main.dart',
            'line': 12,
            'column': 7,
          },
          'properties': [
            {'name': 'identifier', 'value': 'hero.title'},
          ],
        };
      final selection = await bridge.readSelection('obj-1');
      expect(selection, isNotNull);
      expect(selection!.widgetName, 'Text');
      expect(selection.identifier, 'hero.title');
      expect(selection.file, 'lib/main.dart');
      expect(selection.line, 12);
      expect(selection.writable, isTrue);
    });

    test('hotReload 接受 Success 响应', () async {
      final service = _MockVmService();
      final bridge = FideVmBridge(service);
      addTearDown(bridge.dispose);

      service.callMethodResponse = Response()..json = {'type': 'Success'};
      service.callResponse = Response()..json = {'type': 'Success'};
      final result = await bridge.hotReload();
      expect(result.success, isTrue);
      expect(result.detail, isNull);
    });

    test('hotReload 把编译错误变成可读失败而不抛异常', () async {
      final service = _MockVmService();
      final bridge = FideVmBridge(service);
      addTearDown(bridge.dispose);

      service.callMethodError = StateError('compile error');
      service.callResponse = Response()..json = {'type': 'Success'};
      final result = await bridge.hotReload();
      expect(result.success, isFalse);
      expect(result.detail, contains('compile error'));
    });
  });
}

class _MockVmService extends VmService {
  _MockVmService()
      : super(
          const Stream<dynamic>.empty(),
          (_) {},
          disposeHandler: () async {},
        );

  Response? callResponse;
  Response? callMethodResponse;
  Object? callMethodError;

  @override
  Future<VM> getVM({String? isolateId}) async => VM(isolates: [
    IsolateRef(id: 'isolate-1', name: 'main', number: '1'),
  ]);

  @override
  Future<Response> callServiceExtension(
    String method, {
    String? isolateId,
    Map<String, dynamic>? args,
  }) async =>
      callResponse ?? (Response()..json = const {'type': 'Success'});

  @override
  Future<Response> callMethod(
    String method, {
    String? isolateId,
    Map<String, dynamic>? args,
  }) async {
    if (callMethodError != null) throw callMethodError!;
    return callMethodResponse ?? (Response()..json = const {'type': 'Success'});
  }
}
