# 更新日志

本文档记录 Flutter-IDE（产品名 Fide）的所有重要变更，格式遵循 [Keep a Changelog](https://keepachangelog.com/zh-CN/1.1.0/)，版本号遵循[语义化版本](https://semver.org/lang/zh-CN/)。

版本唯一真源是根目录 [`VERSION`](./VERSION)。

## [1.0.0] - 2026-12-11

首个正式发布版。

### 这个产品是什么

一个把「画布操作」与「可读源码」绑定的 Flutter 桌面 IDE：在画布上拖拽控件、在属性面板里改数值，产出的却是项目里标准的 Dart 代码。

判定它是否成立的唯一标准写在这里——**把 Flutter-IDE 删掉，项目还能不能正常 `flutter run`、正常被人接手开发？** 能，它成立；不能，它就只是又一个私有 Schema 平台。所以仓库里没有任何「只存在于工具内部、不在磁盘文件里」的项目结构：意图大纲、覆盖层、设计令牌全是进 git 的明文文件。

### 首次发布包含的能力

- **CLI（`fide`）**：`validate` 校验项目与断点、`build --check` 生成并验证「同输入两次生成逐字节一致」、`blocks` 检查物料库。CI 里可跑，不需要图形环境。
- **桌面外壳**：项目文件树、多标签文本编辑、输出面板、快捷操作、撤销与保存闭环。
- **画布与大纲**：双向拖拽改结构；属性面板按物料 `spec.yaml` 的七种属性类型渲染编辑器。
- **源码写回**：`package:analyzer` 做区间精确写回，改完的 Dart 文件保持人手写的排版与注释，不是整文件重排。
- **VM 桥**：运行中应用里点选控件，画布定位到对应节点；改属性后热重载回显。
- **单一真源**：设计令牌、断点策略、意图大纲进 git；叶子节点无布局权、令牌必须存在等约束由 CLI 在 CI 里校验，不靠人记。
- **分发**：macOS 产出 DMG + ZIP；Windows / Linux 的 Release 入口与 CI 产物齐备。

### 四个包的分工

| 包 | 职责 |
|---|---|
| `packages/ide_core` | 意图模型、codegen、AST 写回、校验、指标、VM 桥；**不依赖 Flutter** |
| `packages/material_sdk` | 物料协议与 `spec.yaml` 解析 |
| `packages/ide_app` | Flutter 桌面五面板外壳，UI 只有 `lib/app/ui.dart` 一个出口 |
| `packages/cli` | CI 入口，命令 `fide` |

内核不依赖 Flutter 这一点由 `packages/cli/` 证明：它能脱离桌面端独立完成校验与物料检查，也能在任意含 Dart SDK 的容器里跑。

### 实测（本版发布时现场跑出）

- `dart test packages/ide_core packages/material_sdk packages/cli` → **235 passed**
- `flutter test packages/ide_app/test` → **28 passed**
- `dart analyze` → **0 issue**
- 规模：**16790 行 / 57 个 Dart 文件**（含测试与 CLI 入口），`lib/` 口径 **10143 行**；20 个测试文件、260 处 `test` / `testWidgets` 调用

### 已知限制

- 基准测试项仍在路线图上。在它落地之前，任何性能数字都属推测，不写进文档。
- 端到端「改画布 → 热重载 → 视觉核对」只有 golden 用例覆盖，没有真机真窗口的自动化回归。

### 许可与商标

MIT。`Flutter` 是 Google 的商标，本项目与其无隶属或背书关系，产品名与商标走独立注册（见 [`TRADEMARK.md`](./TRADEMARK.md)）。
