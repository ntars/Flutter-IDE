# Fide 桌面 IDE

源码优先的 Flutter 可视化搭建 IDE 外壳。这个包只负责把内核数据投影成五个面板，
不持有项目状态；真源始终是项目目录里的 `design/intents` 与 `design/deltas`。

## 运行

```sh
# 在项目根目录
dart pub get
cd packages/ide_app
flutter run -d macos
```

默认打开 `../../templates/starter_app`。也可以传一个项目根目录参数：

```sh
flutter run -d macos -- /absolute/path/to/your_project
```

## 面板数据源

- 大纲：`FidePage.walk()`，顺序即语义顺序
- 属性：选中节点的 `props` + `FideDelta.overrides`
- 冲突：`FideResolvedValue.hasConflict`
- 同步率：`FideMetrics.fromValues`

VM Service 连接失败不影响启动；画布保持「未连接」空态。
