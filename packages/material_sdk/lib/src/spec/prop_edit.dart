/// 属性输入框的文本 → 属性值（手册 §6.11 第 1 步）。
///
/// 放在物料协议层而不是面板层：类型转换规则是协议的一部分（`int` 解析失败
/// 回落到基线、`list` 按逗号切），换一个前端也得照同一套走，否则同一个
/// spec 在两个前端里读出不同的值。
library;

import 'block_spec.dart';

/// 输入框文本 → 属性值。
///
/// 抽成纯函数而不是留在 `State._commit` 里：类型转换的边界（`int` 解析失败
/// 回落到基线、列表怎么切）必须能单测。藏在 State 里就只能靠点界面验证，
/// 一旦回归没人发现。
Object? commitPropText({
  required FidePropType? type,
  required Object? baseValue,
  required String raw,
}) => switch (type ?? FidePropType.string) {
  FidePropType.int => int.tryParse(raw.trim()) ?? baseValue,
  FidePropType.double => double.tryParse(raw.trim()) ?? baseValue,
  FidePropType.bool => raw.trim().toLowerCase() == 'true',
  // 列表按逗号切；空白项丢掉——用户在末尾多打一个逗号不该产生空元素。
  FidePropType.list => raw
      .split(',')
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toList(growable: false),
  _ => raw,
};
