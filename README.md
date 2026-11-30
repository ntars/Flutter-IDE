[简体中文](README.md) | [English](README_EN.md)

# Flutter-IDE

**面向 Flutter 开发者的可视化界面工具：在画布上拖拽控件、在属性面板中修改数值，生成的则是项目中标准的 Dart 代码。**

传统拖拽工具将界面锁定在自有格式中，更换工具后即无法使用。此处画布仅是代码的一种视图：关闭工具后代码仍可编译、评审，并交由任何人维护。

![Status](https://img.shields.io/badge/status-usable-2e9b6b?style=flat-square)
[![Version](https://img.shields.io/badge/version-0.2.0-fb8500.svg?style=flat-square)](#)
[![GitHub license](https://img.shields.io/github/license/ntars/Flutter-IDE?style=flat-square)](./LICENSE)
[![Dart](https://img.shields.io/badge/Dart-3.14+-0175C2.svg?style=flat-square&logo=dart&logoColor=white)](https://dart.dev/)
[![Flutter](https://img.shields.io/badge/Flutter-desktop-02569B.svg?style=flat-square&logo=flutter&logoColor=white)](https://flutter.dev/)

> **Not affiliated with or endorsed by Google.** `Flutter` 是 Google 的商标；本项目与其无关，「Flutter-IDE」只是仓库的技术标识，产品名与商标走独立注册（见 [TRADEMARK.md](TRADEMARK.md)）。

---

## 一、项目名称与定位

**名称**：Flutter-IDE（产品名 Fide）。仓库名保留技术标识，产品名与商标单独注册。

**一句话定位**：一个把「画布操作」与「可读源码」绑定的 Flutter 桌面 IDE——删掉它，项目照样 `flutter run`。

**仓库描述**：`Fide（Flutter-IDE）：面向 Flutter 开发者的可视化界面工具——画布拖拽控件、属性面板改值，生成项目中标准的 Dart 代码，删掉工具照样能编译。 | Fide: a visual editor for Flutter — drag widgets, edit values, get standard Dart source that compiles without the tool.`

**话题标签**（20 个，仅英文）： `ast`、`code-generation`、`code-first`、`cross-platform`、`dart`、`design-tokens`、`desktop-app`、`developer-tools`、`drag-and-drop`、`flutter`、`flutter-desktop`、`gui-builder`、`hot-reload`、`ide`、`layout-engine`、`responsive-design`、`source-first`、`visual-editor`、`visual-programming`、`widget-editor`

| 项 | 内容 |
|---|---|
| 版本 | 0.2.0 |
| 状态 | 产品可用：CLI 校验/生成、桌面端项目文件树/多标签文本编辑/输出面板/快捷操作/撤销保存闭环、画布与大纲拖拽、属性编辑、VM 点选与热重载、macOS DMG/ZIP 可分发，Windows/Linux Release 入口与 CI 产物齐备 |
| 仓库 | <https://github.com/ntars/Flutter-IDE> |
| 许可 | Apache-2.0 / MIT（按目录分层） |

---

## 二、项目简介

### 2.1 背景

可视化搭建工具的常见结局是「出码即断联」：工具生成的代码人看不懂、改不动，一旦离开工具就无法维护，项目被永久绑定在平台上。

### 2.2 要解决的问题

让可视化操作产出的代码**像人写的一样**：可以被接手、被 review、被 `git diff` 逐行理解。

### 2.3 核心思路

判定这个项目是否成立的唯一标准：

> 把 Flutter-IDE 删掉，项目还能不能正常 `flutter run`、正常被人接手开发？

能，项目就成立；不能，它就是又一个私有 Schema 平台。所以本仓库**没有任何只存在于工具内部、不在磁盘文件里的项目结构**——意图大纲、覆盖层、设计令牌全是进 git 的明文文件。

### 2.4 适用场景

- 需要快速搭建 Flutter 界面骨架，但不想被工具锁定；
- 团队希望设计令牌与断点策略有单一真源，而不是散落在各个页面；
- 需要 CI 里可校验的界面约束（叶子无布局权、令牌必须存在等）。

### 2.5 不适用场景

| 不做 | 理由 |
|---|---|
| 可视化逻辑编程 | 业务流程、状态管理、请求封装一律手写 Dart。可视化逻辑图的维护成本高于直接读代码 |
| 平台后端 | 不提供托管数据库、认证、云函数。绑定后端等于重演「出码断联」 |
| 运行时 AI | 任何需要在页面打开时调用模型的路径一律不做。AI 只在生成期介入，产物进 git |
| 100% 自动 | 信息架构迁移、密度档位必须由人声明。自动得越多，错得越静默 |

### 2.6 优势与局限

| 优势 | 依据 |
|---|---|
| 无私有 Schema | 意图、覆盖层、令牌均为磁盘明文，删除工具不影响构建 |
| 内核与界面分离 | `ide_core` 不依赖 Flutter，`dart test` 可单测、CI 可跑 |
| 一次改动一处 diff | 覆盖层扁平化为 `nodeId/breakpoint/path` 单键，所有权单一 |
| 确定性生成 | 运行时零 AI，同一输入两次生成结果一致 |

| 局限 | 影响范围 | 规避方式 |
|---|---|---|
| 画布内嵌 | 桌面端显示真实节点的源码投影预览，运行时点选走 VM Service | 明确标注「源码预览 · 未连接 VM」，不冒充运行时截图 |
| 仅桌面端可用 | 无 Web / 移动端 IDE | 生成产物本身跨端，工具限桌面 |
| 物料库仅 3 类 | text / button / card | 第三方可按 `material_sdk` 写物料，不改引擎 |
| 无性能数据 | 未做基准测试 | 路线图补基准，不给估算数字 |

---

## 三、核心功能

| 功能 | 触发条件 | 结果 |
|---|---|---|
| 画布预览与拖拽 | 切换断点胶囊、拖拽节点到容器、点 + 添加物料 | 显示真实节点的源码投影（明确标注非运行时截帧）；拖拽改 children 顺序，保存后写入 intent YAML |
| 属性编辑 | 在属性面板改值 | 写入覆盖层 delta，`nodeId/breakpoint/path` 单键定位 |
| 意图校验 | 保存或 CI 调用 `fide validate` | 六条硬规则：叶子无布局权、`foldTo` 必填、id 唯一、priority 范围、物料已注册、令牌存在（后两条都读物料协议） |
| 物料检查 | 调用 `fide blocks` | 列出物料库并从 `spec.yaml` 解析七种属性类型 |
| 代码生成 | `fide build` | 生成四档 LayoutBuilder 产物，`产物 = base + delta` |
| 同步率统计 | 打开同步率面板 | 按 auto / patch / orphan 三态统计 |
| 桌面编辑闭环 | 属性面板改值 / 冲突面板仲裁 / 工具条保存 | 属性写入 `design/deltas/<page>.delta.yaml`，画布/大纲拖拽与物料新增写入 `design/intents/<page>.intent.yaml`，重新打开仍生效 |
| IDE 工作区 | 工具条文件夹按钮 → 项目文件树 → 点击 intent / delta / Dart / Markdown | 相对路径多标签打开；编辑后 `Cmd/Ctrl+S` 保存，撤销/重做闭环由状态层快照保证 |
| 输出与问题面板 | 保存 / 校验 / 生成自检后查看底部区域 | 状态动作写入输出日志；校验结果进入问题面板并保留阻断诊断 |
| 点选定位 | 连接运行中应用的 VM Service 并在应用里点组件 | 桥接 Inspector 选中事件，把 identifier 映射到画布/大纲节点；支持断开与热重载 |

---

## 四、核心特性

### 4.1 源码是唯一真源

设计器、属性面板、画布都只是源码的视图，不是持有者。任何工具内部状态都能从磁盘文件重建。

### 4.2 意图是一等公民

组件只说「我是什么、我多重要、窄屏时去哪」，不说「我在第几行第几列」。排布权归容器，身份权归叶子。

### 4.3 生成时决策，运行时不决策

人填意图 → 生成器产布局 → 校验器与 golden test 把关 → 人看 diff → commit。运行时零 AI、纯静态、完全可复现。

### 4.4 双锚点定位

`creationLocation` 精确但 release 不保留；`Semantics(identifier:)` 是写进源码的稳定字符串，重构后仍有效。点选与写回各用一种。

### 4.5 三态同步

多数工具只有「同步 / 独立」二态，这里需要三态：auto（跟随 base）、patch（人工覆盖）、orphan（源组件已删除，待处理）。

---

## 五、设计细节与工程取舍

```text
┌──────────────────────────────────────────────┐
│  ide_app（Flutter Desktop 界面）               │
│  ├─ 画布容器        ├─ 大纲面板                │
│  ├─ 属性面板        ├─ 冲突仲裁                │
│  └─ 同步率面板                                │
├──────────────────────────────────────────────┤
│  ide_core（纯 Dart 内核，可独立 CLI 跑）        │
│  ├─ project_model   intent / delta / 令牌      │
│  ├─ codegen         intent+delta → Dart 片段   │
│  ├─ ast_writer      analyzer + 区间精确写回     │
│  ├─ vm_bridge       VM Service 点选与热重载     │
│  ├─ validator       五条硬规则                 │
│  └─ metrics         同步率 auto/patch/orphan   │
├──────────────────────────────────────────────┤
│  material_sdk（物料协议）+ design（令牌与断点） │
├──────────────────────────────────────────────┤
│  cli（CI 入口）                                │
└──────────────────────────────────────────────┘
```

**为什么 base + delta 而不是 fork。** 合成公式 `产物 = base + delta` 让「同步」成为默认行为，真正需要人工介入的只剩冲突仲裁——且冲突面板必须同时展示两侧的值，不许盲选。

**为什么锁 formatter 版本。** `dart_style` 3.7 的 tall-style 与 2.x 输出不兼容，同一份代码在两个版本下 diff 是整文件级别。除三条格式纪律外必须锁定 formatter 版本并写进锁文件，否则 CI 与本地互相覆盖。

**为什么 UI 层收在单一出口。** Flutter 3.50 已把 `package:flutter/material.dart` 标记为 deprecated（建议 `package:material_ui`）。骨架阶段保留前者（生态文档全部按它写），但全部界面文件只从 `packages/ide_app/lib/app/ui.dart` 一处引入——将来切换只改一行 export。这条 deprecated 提示不屏蔽。

**为什么断点只认容器宽度。** `classify()` 的入参是 `LayoutBuilder` 的 `constraints.maxWidth`，不是屏幕宽度。组件只看自己被分到多宽，搬到侧栏、搬到底部栏都自动对。参数名就叫 `containerWidth`，不给屏幕宽度留别名。

**为什么内核不依赖 Flutter。** 内核能 `dart test`、能进 CI、桌面端崩了不影响构建。这个论断由 `packages/cli/` 证明——它能独立完成校验与物料检查。

---

## 六、技术栈与依赖清单

| 层 | 技术 | 版本约束 |
|---|---|---|
| 语言 | Dart | ^3.14.0（本机与 CI 基线） |
| 工作区 | Dart 原生 pub workspaces | 一份 `pubspec.lock`，`dart pub get` 一次解析 |
| 界面 | Flutter Desktop | 由 SDK 决定 |
| 解析与写回 | `package:analyzer` | 随 Dart SDK 约束 |
| 点选与热重载 | VM Service | 随 Flutter SDK 约束 |
| 测试 | `dart test` / golden test | 随 SDK 约束 |

不引入 melos：4 个包不需要版本发布脚本。完整第三方披露见 [NOTICE](NOTICE)。

---

## 七、安装与部署

### 7.1 环境要求

| 项 | 要求 |
|---|---|
| Flutter SDK | 3.50.0（Dart 3.14+；工作区锁定该基线） |
| 操作系统 | macOS / Windows / Linux（桌面端） |
| 构建桌面应用 | Xcode（macOS 构建；若 `xcode-select` 指向 Command Line Tools，用 `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`）、Visual Studio（Windows 构建） |

### 7.2 安装

```sh
git clone https://github.com/ntars/Flutter-IDE.git
cd Flutter-IDE
dart pub get
```

### 7.3 验证

```sh
dart run packages/cli/bin/fide.dart validate --project templates/starter_app --blocks blocks

# 生成产物并做确定性自检
dart run packages/cli/bin/fide.dart build --project templates/starter_app --blocks blocks --check
```

退出码 `0` 即环境就绪。`--blocks` 指向物料库：模板项目本身不带 `blocks/`，复用仓库根的官方物料库；省略时默认读 `<project>/blocks`，找不到就明确提示「跳过 token-ref 校验」而不是假装通过。

### 7.4 升级与卸载

升级：`git pull && dart pub get`。卸载：删除目录，无系统级安装、无全局命令注册。

### 7.5 发布包

```sh
./scripts/release_macos.sh   # macOS：生成 dist/Fide-<版本>-macos.{zip,dmg}
# 统一入口（按当前系统构建）：./scripts/build_desktop.sh
# Windows / Linux 也可由 GitHub Actions 矩阵构建并上传对应平台的 Fide 产物
```

安装、升级、卸载与回滚保证见 [docs/release.md](docs/release.md)；逐项验收见 [docs/acceptance.md](docs/acceptance.md)。

### 7.6 容器化

桌面 IDE 不做容器化；`packages/cli/` 可在任意含 Dart SDK 的容器镜像中运行，用于 CI 校验。

---

## 八、快速开始

```sh
dart pub get

# 校验意图大纲（对模板项目）
dart run packages/cli/bin/fide.dart validate --project templates/starter_app --blocks blocks

# 列出物料库
dart run packages/cli/bin/fide.dart blocks --project .

# 桌面 IDE（读取 templates/starter_app 的真实 intent / delta）
cd packages/ide_app && flutter run -d macos
# 若要从任意目录启动，传项目绝对路径：
flutter run -d macos -- /absolute/path/to/your_project
```

令牌校验由物料协议驱动：哪个属性是 `token-ref` 由 `blocks/<name>/spec.yaml` 声明，校验器不认识任何属性名。物料库里没有对应物料时这条校验静默跳过——协议不在，就无从判断。`--blocks` 可指向任意物料库目录。

退出码约定（CI 依赖）：`0` 通过 / `1` 有阻断错误 / `2` 项目打不开 / `64` 参数用法错误 / `70` 生成结果不稳定或写盘前语法自检失败。

预期结果：CLI 输出 `home: 通过` 与 `检查完成`；桌面 IDE 显示五个面板，大纲/属性/冲突/同步率来自模板项目真实数据。顶部可改项目路径、保存 delta、校验自检；画布显示带来源标注的源码投影。

---

## 九、配置说明

| 配置项 | 位置 | 类型 | 默认值 | 作用 |
|---|---|---|---|---|
| 设计令牌 | `design/lib/src/tokens.dart` | Dart 常量 | 47 条 | 颜色、圆角、间距、字重 |
| 断点策略 | `design/`（断点表） | Dart 常量 | 4 档 | Material 3 window size class |
| 物料声明 | `blocks/<name>/spec.yaml` | YAML | — | 七种属性类型与默认值 |
| 意图大纲 | `<project>/design/intents/*.intent.yaml` | YAML | — | 组件身份、优先级、折叠目标 |
| 覆盖层 | `<project>/design/deltas/*.delta.yaml` | YAML | 空 | `nodeId/breakpoint/path` 单键 delta |

无运行时配置文件，无环境变量，无热更新开关：所有配置都是进 git 的明文文件，改配置即一次提交。

---

## 十、API 与模块说明

| 包 | 职责 | 公开入口 |
|---|---|---|
| `packages/ide_core` | 意图模型、codegen、AST 写回、校验、指标、VM 桥 | `FideCodegen.generate`、`FideAstWriter.replaceNodeArgument`、validator 六规则、`FideVmBridge.onSelect` |
| `packages/material_sdk` | 物料协议与 `spec.yaml` 解析 | 七种属性类型 |
| `packages/ide_app` | Flutter Desktop 五面板外壳 | `packages/ide_app/lib/app/ui.dart`（唯一 UI 出口） |
| `packages/cli` | CI 入口，命令 `fide` | `validate` / `blocks` / `build` |

CLI 退出码见第八章；`build --check` 同时验证同输入两次生成逐字节一致与生成源码语法正确。

---

## 十一、目录结构

```text
Flutter-IDE/
├── LICENSE               Apache-2.0（内核/SDK/物料）
├── LICENSE-MIT           MIT（界面/模板/文档）
├── LICENSING.md          分层路由表
├── NOTICE                第三方披露 + 生成代码豁免
├── CONTRIBUTING.md       DCO 说明
├── TRADEMARK.md          品牌使用规则
│
├── packages/
│   ├── ide_core/         纯 Dart 内核，无 Flutter 依赖
│   ├── ide_app/          Flutter Desktop 外壳（五面板）
│   ├── material_sdk/     物料协议：第三方可写物料而不改引擎
│   └── cli/              `fide` 命令行，CI 可用
│
├── blocks/               官方物料库（text / button / card）
├── design/               设计令牌 + 断点策略表（唯一真源）
├── templates/            模板（MIT）：starter_app、admin_dashboard
└── docs/                 契约文档
```

---

## 十二、性能表现

**未做基准测试**，因此不给出帧率、生成耗时或内存数字。骨架阶段的已知事实：

| 项 | 现状 |
|---|---|
| 生成确定性 | `build --check` 与内核测试双重验证同输入两次生成逐字节一致 |
| 校验性能 | 六条规则为纯静态检查，不涉及渲染 |
| 桌面外壳 | 五面板读取模板项目真实 intent / delta / 诊断 / 指标 |

路线图包含基准测试项；在此之前任何性能数字都属推测，不写入文档。

---

## 十三、安全与隐私

- **全本地运行**：不联网、不上报、不调用任何模型接口；运行时零 AI 是设计约束，不是配置项。
- **无账号体系**：不收集任何用户身份信息。
- **文件访问范围**：仅读写用户打开的项目目录与工作区锁文件。
- **生成代码归属**：用户通过本工具生成的代码版权归用户，不受本项目协议约束。
- **漏洞上报**：见 [SECURITY.md](SECURITY.md)。

---

## 十四、兼容性说明

| 项 | 支持范围 | 说明 |
|---|---|---|
| Dart | ^3.14.0 | 工作区与全部子包统一基线 |
| Flutter | 3.32+ | `material.dart` 在 3.50 标记 deprecated，本项目经单一出口隔离 |
| 操作系统 | macOS / Windows / Linux | 桌面端；macOS 为当前主要开发环境 |
| Web / 移动端 | 不支持 | 产物本身跨端，工具仅桌面 |
| 模板项目 | `starter_app`、`admin_dashboard` | 随仓库提供 |

---

## 十五、已知问题与限制

### 15.1 当前实现状态

| 模块 | 状态 | 说明 |
|---|---|---|
| design（令牌 + 断点） | 完成 | 47 条令牌、4 档断点，校验器据此判 token-ref |
| material_sdk | 完成 | 协议七种属性类型；`spec.yaml` 解析已实现 |
| ide_core 校验器 | 完成 | 叶子无布局权 / foldTo 必填 / id 唯一 / priority 范围 / 物料已注册 / 令牌存在 |
| ide_core base+delta 合成 | 完成 | `FideCodegen.resolve`：delta 无条件优先，两侧值都留给冲突面板 |
| ide_core 覆盖层读写 | 完成 | `FideDelta.parse` / `toYaml` 严格互逆：嵌套 YAML ↔ 扁平 `nodeId/档位/路径` 单键；非法档位名、缺 page、路径含斜杠都在解析期报中文错 |
| ide_core codegen | 完成 | 四档生成 + delta 合成 + 官方物料 emitter；3 例端到端测试 |
| ide_core ast_writer | 定位与写回完成 | `locateByIdentifier` 命中 `Semantics(identifier:)` 的 `child:` 区间；`replaceNodeArgument` 只替换目标节点的命名参数并做语法自检；多重匹配与语法错返回诊断不写回 |
| ide_core vm_bridge | 可用 | Inspector 选中事件、运行时诊断读取、热重载；桌面工具条可连接/断开/重连并订阅选中事件 |
| cli | validate / blocks / build 可用 | build 支持写盘、`--check` 确定性检查与写盘前 AST 语法自检；语法或稳定性问题退出码 70 |
| ide_app | 五面板 + 编辑闭环 | 大纲 / 属性 / 冲突 / 同步率从 intent + delta 派生；属性编辑、冲突仲裁、保存、校验、断点切换可用；画布与大纲均可拖拽/点选，保存写入 intent + delta；顶部 VM 控件支持连接、断开、热重载 |

### 15.2 未实现功能

| 功能 | 原因 | 计划状态 |
|---|---|---|
| 运行时画布嵌入 | 需要平台视图/截帧实测，当前用来源明确的源码投影预览 | 未排期 |
| 信息架构迁移 | 必须由人声明，不做自动推断 | 未排期 |
| 基准测试 | 需 codegen 完成才有意义 | 计划中 |

当前实现不存在标为「待完善」的核心链路；后续增强在路线图中单独列出。

### 15.3 静态检查现存 23 条诊断

`dart analyze` 当前输出 **23 条**（2 warning + 21 info），CI 因此为红。逐条如实记下，不修饰：

| 类别 | 条数 | 位置 | 说明 |
|---|---|---|---|
| `unused_import` | 2 | `packages/cli/test/cli_golden_test.dart:10`、`packages/ide_core/test/debug_golden_test.dart:2-3` | 测试文件里 import 了 `fide_core` / `fide_design` / `fide_material_sdk` 却未使用。**只有 warning 会让 `dart analyze` 以退出码 2 失败**，info 不会 —— 故红的是这一条，不是那 21 条 |
| `deprecated_member_use` | 7 | `ide_app` 五个面板与 `app_golden_test` | `package:flutter/material.dart` 自 Flutter 3.47 起标记弃用，官方改为 `package:material_ui/material_ui.dart`。这是上游迁移，不是本项目写错 |
| `use_key_in_widget_constructors` | 6 | `debugger_panel` / `git_panel` / `lightbulb_panel` / `search_panel` / `terminal_panel` | 公开 Widget 构造函数缺命名 `key` 参数 |
| `prefer_const_constructors` / `prefer_const_declarations` | 6 | `ide_core/test/core_test.dart`、`debug_golden_test.dart` | 可用 `const` 的构造与变量 |
| `no_leading_underscores_for_local_identifiers` | 1 | `core_test.dart:1201` | 局部变量 `_goldenIntent` 带下划线前缀 |
| `dangling_library_doc_comments` | 1 | `tools/sync_version.dart:1` | 库级文档注释后缺 `library` 指令 |

**为什么不改代码**：`deprecated_member_use` 那 7 条要动 `material_ui` 依赖与五个面板的 import，属跨包迁移；其余 16 条是测试文件与 Widget 签名的写法。这 23 条都在 `dart analyze` 的默认严格度下成立，与功能正确性无关 —— 但它们让 CI 长期为红，而**长期红的 CI 等于没有 CI**：真出问题那天没人会去看。

**优先级**：先删 2 处 `unused_import`（一行删除，CI 立刻转绿），再清 6+6+2 条 info，最后单独一轮做 `material_ui` 迁移。修完本节连同 16 章「`dart analyze` 零问题」那句一并删除 —— 那句话在 0.2.0 写下时成立，现在不成立。

---

## 十六、更新日志

遵循 Keep a Changelog 与语义化版本。

### [0.2.0] - 2026-11-23

- 新增：`fide build` 端到端命令，validate → codegen → 语法自检 → AST 写回；`--check` 校验确定性与语法，错误退出码 70 且不写盘。
- 新增：`FideAstWriter.locateByIdentifier` 递归定位 `Semantics(identifier:)`；多重匹配、未命中、语法错都返回可读诊断。
- 新增：`FideDelta.parse` / `toYaml` 严格互逆的扁平 delta，类型保真；`withOverride` / `clearNode` / `FideProject.writeDelta` 完成写回闭环。
- 新增：物料协议驱动的 token-ref 校验、物料注册校验、可执行中文诊断与建议。
- 新增：四档 codegen、官方 emitter、VM Bridge 点选与热重载；桌面工具条接入 VM 连接/断开/热重载与选中事件订阅。
- 新增：桌面端五面板接真实数据；属性编辑、冲突仲裁、保存/重载、断点切换、校验自检、项目路径输入；画布/大纲拖拽与物料新增写回 intent；画布为标注清楚的源码投影预览。
- 新增：`FideIntent.toYaml`、`FideProject.writeIntent`、`FideAstWriter.replaceNodeArgument` 及对应往返/写回测试。
- 新增：macOS release 构建脚本（`scripts/release_macos.sh`），产出 ZIP + DMG；发布/验收文档与写回自动化测试。
- 变更：starter_app 直接消费生成产物，模板运行态与生成产物不再分叉。
- 新增：IDE 工作区（项目文件树、文本多标签、输出/问题面板）、保存/撤销/重做闭环、快捷键与三平台 CI 产物入口。
- 测试：`dart test packages/ide_core` 50 例、`flutter test packages/ide_app/test` 10 例。当时 `dart analyze` 为零问题，该状态已不成立，现存 23 条诊断见 15.3。

### [0.1.0] - 2026-11-18

- 新增：工作区骨架（`ide_core` / `material_sdk` / `ide_app` / `cli`），Dart pub workspaces 组织。
- 新增：47 条设计令牌、4 档断点策略表、七种物料属性类型与 `spec.yaml` 解析。
- 新增：五条硬规则校验器与 base + delta 合成；`fide validate` / `fide blocks` 命令与退出码约定。

---

## 十七、后续路线图

| 计划项 | 目标版本 | 状态 |
|---|---|---|
| `ast_writer` 递归访问器与语法自检 | 0.2.0 | 已完成（定位 + 写前后自检；5 例定位测试 + 模板产物自检） |
| `delta` 覆盖层读写（parse / toYaml 互逆） | 0.2.0 | 已完成（7 例测试覆盖，含保型与非法输入） |
| codegen：单叶子 → 容器 → 断点 → delta | 0.3.0 | 已完成 |
| `vm_bridge` 点选与属性真值读取 | 0.4.0 | 已完成 |
| 冲突面板与同步率面板接真实数据 | 0.5.0 | 已完成 |
| 桌面 GUI 打包产物与人工交互回归 | 0.6.0 | 已完成：macOS Release + DMG/ZIP + `hdiutil verify`，GUI 真实启动与项目打开/工作区交互已走查；三平台 CI 产物入口已启用 |
| 基准测试与 golden test 全量覆盖 | 0.6.0 | 计划中 |

均为非承诺计划，按实际需要调整。

---

## 十八、参与贡献

- 开发环境：Flutter 3.32+ / Dart 3.14+，`dart pub get` 后即可开工。
- 分支模型：`main` 保持可构建；改动走 `feat/`、`fix/` 分支。
- 提交信息：`<type>(<scope>): <subject>`，scope 取包名（`core` / `sdk` / `app` / `cli` / `design`）。
- 贡献者须签署 DCO（Developer Certificate of Origin），提交时使用 `git commit -s`。
- 详细流程见 [CONTRIBUTING.md](CONTRIBUTING.md)。

---

## 十九、版权与许可

Copyright © 2026 ntars and contributors. Licensed under Apache-2.0 / MIT.

本项目按目录分层授权，只使用 Apache License 2.0 与 MIT 两种宽松许可证，全文见 [LICENSE](LICENSE)（Apache-2.0）与 [LICENSE-MIT](LICENSE-MIT)（MIT），分层说明见 [LICENSING.md](LICENSING.md)。

| 路径 | 许可 |
|---|---|
| `packages/ide_core/` `material_sdk/` `cli/` `design/` `blocks/` | Apache-2.0 |
| `packages/ide_app/` `templates/` `docs/` `.github/` | MIT |
| 根级 `README.md` `CONTRIBUTING.md` `SECURITY.md` `TRADEMARK.md` 等文档 | MIT |
| 根级 `pubspec.yaml` `analysis_options.yaml` 等工作区配置 | MIT |

**默认归属**：上表未列出的本项目自研文件，一律适用根 `LICENSE`（Apache-2.0）。逐路径路由与再分发须保留的文件清单见 [LICENSING.md](LICENSING.md)。

**为什么内核用 Apache-2.0**：比 MIT 多明示专利授权（第 3 条）与 NOTICE 保留义务（第 4 条 d 项）。物料作者最在意专利风险，这一条把它拆掉。

**生成代码豁免**：用户通过 Flutter-IDE 生成的全部代码，版权归用户所有，不受本项目协议约束。

**商标**：「Fide」名称与标识归 ntars 所有；代码许可只给代码权利，不给商标权。详见 [TRADEMARK.md](TRADEMARK.md)。

**禁止引入 copyleft 组件**（GPL / LGPL / AGPL / MPL）：宽松许可无法反向吸收 copyleft。第三方组件披露见 [NOTICE](NOTICE)。

---

## 二十、NOTICE 开源合规声明

第三方组件摘要：

| 组件 | 用途 | 许可 |
|---|---|---|
| `package:analyzer` | AST 解析与区间写回 | BSD-3-Clause |
| Flutter SDK / Dart SDK | 界面与运行时 | BSD-3-Clause |
| 其余开发依赖 | 测试与 lint | 见各包 `pubspec.yaml` |

完整清单与生成代码豁免条款见 [NOTICE](NOTICE)。

---

## 相关文件

- 架构与模块边界：[`docs/architecture.md`](./docs/architecture.md)
- 意图 schema（编辑器与模型之间的契约）：[`docs/intent-schema.md`](./docs/intent-schema.md)
- 块协议（区间写回机制）：[`docs/block-protocol.md`](./docs/block-protocol.md)
- 验收清单：[`docs/acceptance.md`](./docs/acceptance.md)
- 基线快照：[`docs/baseline.md`](./docs/baseline.md)
- 发布流程：[`docs/release.md`](./docs/release.md)
- 参与贡献：[`CONTRIBUTING.md`](./CONTRIBUTING.md) · [`docs/contributing.md`](./docs/contributing.md)
- 安全策略：[`SECURITY.md`](./SECURITY.md)
- 商标使用规则：[`TRADEMARK.md`](./TRADEMARK.md)
- 许可分层路由：[`LICENSING.md`](./LICENSING.md) · 第三方组件：[`NOTICE`](./NOTICE)
- English version: [`README_EN.md`](./README_EN.md)
