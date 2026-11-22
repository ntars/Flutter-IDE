/// YAML 标量/容器 → Dart 原生值的统一转换。
///
/// 为什么单独一个文件：`yaml` 包返回 `YamlScalar` / `YamlMap` / `YamlList` 包装，
/// 不转的话下游 `is String` 全部失效。intent 与 delta 两个解析器都要这一层，
/// 各写一份必然跑偏（一处支持嵌套、一处不支持，读出来的类型不同却都不报错）。
///
/// 只处理标量与递归容器；YAML 的复杂键（map 作键）不支持——本库的文档结构
/// 用不到，支持它只会让类型系统变糊。
library;

import 'package:yaml/yaml.dart';

/// 把 yaml 包的包装值递归还原成 Dart 原生值。
///
/// 映射转 `Map<String, Object?>`（非字符串键丢弃：意图/覆盖层的键都是字符串，
/// 留着非字符串键只会让下游每处都要判类型），列表转不可变 `List`。
Object? plainYamlValue(Object? raw) {
  if (raw is YamlScalar) return raw.value;
  if (raw is YamlMap) {
    return {
      for (final e in raw.entries)
        if (e.key is String) e.key as String: plainYamlValue(e.value),
    };
  }
  if (raw is YamlList) {
    return raw.map(plainYamlValue).toList(growable: false);
  }
  return raw;
}
