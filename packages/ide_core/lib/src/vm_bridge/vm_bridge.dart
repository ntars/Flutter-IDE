/// VM Service 桥：点选与热重载（方案 §7.1）。
///
/// 这一层只做协议翻译：把 VM Service 的 JSON 转成 [FideSelection]，
/// 把 `reloadSources` 的响应转成 [FideReloadResult]。不改项目、不写源码。
library;

import 'dart:async';

import 'package:vm_service/vm_service.dart';

/// 一个被选中的 Widget 的运行时快照。
final class FideSelection {
  const FideSelection({
    required this.file,
    required this.line,
    required this.column,
    required this.identifier,
    required this.diagnostics,
    required this.widgetName,
  });

  final String file;
  final int line;
  final int column;
  final String? identifier;
  final Map<String, Object?> diagnostics;
  final String widgetName;

  bool get writable => identifier != null;
}

/// Flutter Inspector 服务扩展名。
abstract final class FideInspectorExtensions {
  static const String setPubRootDirectories =
      'ext.flutter.inspector.setPubRootDirectories';
  static const String enable = 'ext.flutter.inspector.enable';
  static const String selectedWidget = 'ext.flutter.inspector.selectedWidget';
  static const String getSelectedWidget =
      'ext.flutter.inspector.getSelectedWidget';
}

/// VM Service 桥。
final class FideVmBridge {
  FideVmBridge(this._service);

  final VmService _service;
  final String _groupName = 'fide_selection';
  String? _isolateId;

  /// 订阅选中事件，返回取消订阅函数。
  Future<void Function()> onSelect(
    void Function(FideSelection) handler, {
    String? pubRoot,
    String? isolateId,
  }) async {
    _isolateId = isolateId ?? await _firstIsolateId();
    if (pubRoot != null) {
      await _call(
        FideInspectorExtensions.setPubRootDirectories,
        args: {'directories': [pubRoot]},
      );
    }
    await _call(FideInspectorExtensions.enable, args: {'enabled': true});

    final subscription = _service.onExtensionEvent.listen((event) async {
      if (event.extensionKind != FideInspectorExtensions.selectedWidget) return;
      final data = event.extensionData?.data;
      if (data == null) return;
      final objectId = _readString(_asMap(data), 'objectId') ??
          _readString(_asMap(data), 'widgetId') ??
          _readString(_asMap(data), 'selectedWidgetId');
      if (objectId == null) return;
      final selection = await readSelection(objectId);
      if (selection != null) handler(selection);
    });

    return () async {
      await subscription.cancel();
      await _call(FideInspectorExtensions.enable, args: {'enabled': false});
    };
  }

  /// 读一次当前选中项，用于界面刚打开时回填。
  Future<FideSelection?> readSelection(String objectId) async {
    final response = await _call(
      FideInspectorExtensions.getSelectedWidget,
      args: {
        'objectId': objectId,
        'groupName': _groupName,
        'includeSummaryTree': false,
      },
    );
    final json = _asMap(response.json);
    if (json.isEmpty) return null;

    final diagnostics = json['diagnostics'];
    final creationLocation = _asMap(json['creationLocation']);
    final widgetName = json['description']?.toString() ??
        json['name']?.toString() ??
        'Widget';

    return FideSelection(
      file: _readString(creationLocation, 'file') ?? '',
      line: _readInt(creationLocation, 'line') ?? 0,
      column: _readInt(creationLocation, 'column') ?? 0,
      identifier: _findIdentifier(json),
      widgetName: widgetName,
      diagnostics: {
        for (final entry in _asMap(diagnostics).entries) entry.key: entry.value,
      },
    );
  }

  /// 触发一次热重载。失败不抛异常：用户代码有编译错误是正常状态。
  Future<FideReloadResult> hotReload() async {
    try {
      final response = await _service.callMethod(
        'reloadSources',
        isolateId: _isolateId ?? await _firstIsolateId(),
        args: {'force': true, 'pause': false},
      );
      final json = _asMap(response.json);
      final success = json['type'] == 'Success' || json['success'] == true;
      return FideReloadResult(
        success: success,
        detail: success ? null : json['message']?.toString(),
      );
    } catch (e) {
      return FideReloadResult(success: false, detail: e.toString());
    }
  }

  Future<void> dispose() async => _service.dispose();

  Future<Response> _call(String method, {Map<String, dynamic>? args}) =>
      _service.callServiceExtension(
        method,
        isolateId: _isolateId,
        args: args,
      );

  Future<String> _firstIsolateId() async {
    final vm = await _service.getVM();
    final isolates = vm.isolates ?? const <IsolateRef>[];
    if (isolates.isEmpty) {
      throw StateError('目标 VM 里没有 isolate，无法连接 Inspector。');
    }
    return isolates.first.id!;
  }

  /// 只认字符串标识符；绝不把 description 的片段当 identifier。
  static String? _findIdentifier(Map<String, dynamic> json) {
    final direct = _readString(json, 'identifier');
    if (direct != null) return direct;
    final properties = json['properties'];
    if (properties is! List) return null;
    for (final item in properties) {
      final node = _asMap(item);
      if (_readString(node, 'name') == 'identifier') {
        final value = _readString(node, 'value');
        if (value != null) return value;
      }
    }
    return null;
  }

  static Map<String, dynamic> _asMap(Object? raw) =>
      raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{};

  static String? _readString(Map<String, dynamic> json, String key) {
    final value = json[key];
    return value is String && value.isNotEmpty ? value : null;
  }

  static int? _readInt(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value is int) return value;
    return int.tryParse('$value');
  }
}

/// 热重载结果。
final class FideReloadResult {
  const FideReloadResult({required this.success, this.detail});

  final bool success;
  final String? detail;
}
