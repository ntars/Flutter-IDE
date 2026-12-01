# PROGRESS（阶段状态 · 外部维护，不靠对话记忆）

> 手册：`/Users/ntars/Temp/开发手册/Flutter-IDE-开发手册.md`（v4，唯一真源）
> 本文件只写证据，不写自评。

## 状态

- phase: M4（M0 / M1 / M2 / M3 / M5-01 / M5-02 出口判据已齐）
- completed:
  - M0：T-M0-01 / T-M0-02 / T-M0-03（blocks 输出物料、令牌 47、断点 4、版本 6 处一致）
  - M1：T-M1-01 / T-M1-02 / T-M1-03 + §6.8 欠账（`FideResolvedValue` 带 `nodeId`/`breakpoint`，`discardMine` 不再串档）
  - M2：T-M2-01 / T-M2-02 / T-M2-03
  - M3：T-M3-01 / T-M3-02 / T-M3-03 / **T-M3-04**（orphan 差集落地；`resolveDocument` 派生读数）
  - M5：T-M5-01（判据 9 成立）、**T-M5-02**（调试五项：运行 / 停止 / 热重载 / 控制台分流着色 / 错误跳转；三个假面板整块删除）
- open_blockers: 无
- current_card: T-M4-02（P1 控件 60 个，六步推进法见手册 §6.11.5）

### T-M4-02 进度（不许写「大部分完成」，只写计数）

| 步 | 内容 | 状态 | 计数 |
|---|---|---|---|
| 1 | `list` 型属性（DataTable / Stepper 前置） | 已完成 | — |
| 2 | 布局 10 | 已完成 | 8 个物料 + Row/Column 由 `layout.dir` 表达 |
| 3 | 数据展示 8 | 已完成 | 8/8 |
| 4 | 按钮 7 + 输入 9 | 未开始 | 1/16（`FilledButton` 已有） |
| 5 | 选择 6 + 对话框浮层 6 | 未开始 | 0/12 |
| 6 | 导航 8 + 反馈 6 | 未开始 | 0/14 |
| — | **合计** | — | **17/60**（差集 43） |

第 2 步的 8 个物料：`divider` / `sizedbox` / `center` / `padding` / `align` /
`stack` / `wrap` / `container`。`Row` / `Column` 是 `Flex` 的语法糖，生成器用
`Flex(direction: Axis.horizontal|vertical)` 表达，语义等价，不另设物料——
测试 `Row / Column 由 layout 表达` 两例守住这个等价关系。

第 3 步的 6 个新物料：`richtext` / `icon` / `image` / `listtile` /
`datatable` / `chip`，加上已有的 `text` / `card`，数据展示 8 个齐。

### 第 3 轮（2026-12-01 15:5x）改动

1. **6 个数据展示物料**：每个一份 `blocks/<name>/spec.yaml` + 一个 emitter +
   生成测试。三处刻意的降级，都写进了 spec 注释：
   - `richtext` 只支持「一段正文 + 一处强调」。多段强调需要 (文本, 样式) 二元组，
     v1.0 的 `list` 属性只收字符串。
   - `listtile` 做成叶子（4 个属性），不猜「第一个孩子是 leading」。扁平
     children 没有命名插槽，猜错时产物看着正常、结构全错。
   - `chip` 不生成删除按钮：`onDeleted` 是回调，协议还不表达函数。生成一个
     点了没反应的叉比没有更糟。
2. **`fideIconNames` 白名单**（16 个）与 `blocks/icon/spec.yaml` 的 `values`
   两处一致，测试 `icon_names_test` 读 spec 逐项比对。生成器不信「校验器
   一定拦住」：`Icons.不存在` 是编译错误，不是运行时缺图。
3. **`DataTable` 行校验**：行内用 `|` 分隔，格子数与表头列数不等直接抛错并
   指出第几行。错位的表不会崩，只会静默显示错误的数字。
4. **`checkImageAssets` 落地**（`packages/ide_core/lib/src/validator/asset_check.dart`）：
   纯函数 + 注入 `exists` 回调，内核仍不碰文件系统。CLI 的 `validate` 与
   `build` 都已接上，真实读盘；两条 CLI 测试分别验「缺图报警但退出码 0」与
   「文件真存在时不报」。
5. **抽出 `_textStyle` / `_argLine` / `_stringList` / `_fontSizeOrNull`**：
   `Text` 与 `RichText` 共用一份 TextStyle 写法，`child:` 与 `style:` 共用一套
   首行不缩进的拼接规则。改完 `build --check` 仍是 12679 字节，说明重构没有
   动产物。

## 断点

- 上一条命令：`cd /Users/ntars/Documents/Github/Flutter-IDE && dart run packages/cli/bin/fide.dart blocks`
- 下一条命令（可直接复制执行）：
  ```
  cd /Users/ntars/Documents/Github/Flutter-IDE && mkdir -p blocks/textfield blocks/checkbox blocks/radio blocks/switch blocks/slider blocks/textformfield blocks/checkboxlisttile blocks/radiolisttile blocks/switchlisttile && dart run packages/cli/bin/fide.dart blocks | head -2
  ```
- 成功判据：当前输出首行 `已加载 17 个物料：`；第 4 步做完输入类 9 个后应为 `已加载 26 个物料：`。
- 下一个要写的文件：`blocks/textfield/spec.yaml`。注意 `TextField` 的
  `controller` / `onChanged` 都是回调或运行时对象，物料只能表达
  `decoration: InputDecoration(hintText:)`、`obscureText`、`maxLines`；
  输入值的存取必须留给手写代码，spec 注释里要写明这条边界。

## 阻塞

- （空）

## 证据

本节最后更新：2026-12-01 15:5x（第 3 轮）

门禁（手册 §3.2）：

| # | 命令 | 实测 |
|---|---|---|
| ① | `dart analyze packages design blocks` | `11 issues found.`（全 info，0 error / 0 warning） |
| ② | `(cd packages/ide_core && dart test)` | `+141: All tests passed!` |
| ③ | `(cd packages/cli && dart test)` | `+8: All tests passed!` |
| ③ | `(cd packages/material_sdk && dart test)` | `+28: All tests passed!`（spec 22 + 覆盖 6） |
| ③ | `(cd packages/ide_app && flutter test)` | `+28: All tests passed!` |
| ④ | `dart run packages/cli/bin/fide.dart build templates/starter_app --check` | `检查完成：home （4 档，12679 字节）` 退出 0 |
| ⑥ | `grep -rn "BreakpointsPanel\|VariablesPanel\|CallStackPanel" packages/ide_app/lib` | 0 行（退出 1） |
| — | `grep -rn "print(" packages/*/lib` | 0 行（R-FID-17 合规） |
| — | `dart run tools/sync_version.dart --check` | 退出 0，`所有 6 处版本均为 0.2.0` |
| — | `dart run packages/cli/bin/fide.dart blocks` | 退出 0，`已加载 17 个物料`、`设计令牌 47 条，断点 4 档` |
| — | `(cd packages/material_sdk && dart test test/p1_coverage_test.dart)` | `+6: All tests passed!`（17/60，差集 43） |

按规则 ID 对应的修复（每条都有对应测试）：

- R-FID-03：`_recompute` / `openProject` 的手写四重循环删除，改为调用 `FideCodegen.resolveDocument`。
- R-FID-12：`origin` 三态化（auto / patch / orphan），orphan 由「delta 键集合 − base 集合」差集产生。
- R-FID-17：`packages/*/lib` 下 0 个裸 `print(`。
- R-FID-23：`blocks/` 17 个物料的 `widget:` 全部落在 §6.11.1 表内；`Spacer` 因表外被删。
- R-FID-24：`BreakpointsPanel` / `VariablesPanel` / `CallStackPanel` 整块删除。
- §6.8：`FideDelta.withoutOverride` 按 `nodeId/breakpoint/path` 三元键删。
- §6.11.1 代价 1：`list` 属性落地，`DataTable` 的列与行都用上了。
- §6.11.1 代价 3：`Image` 走字面路径，`checkImageAssets` 报 `image-asset-exists`（warning）。
- §6.12.1：停止门限 3 秒；stdout/stderr 分流着色；错误跳转两种路径形态都认。
- §7 禁区 14：`search_panel` / `git_panel` / `lightbulb_panel` 三个假 UI 目录删除。

已修的手册 vs 仓库不一致（按「手册为真源」改仓库）：

1. CLI `project` 只认 `--project` 选项，手册全部用位置参数 → 加 `_projectRoot()`，位置参数优先。
2. `packages/cli/test` 用 `Directory.current` 当仓库根 → 加 `_repoRoot()` 向上找含 `VERSION` 的目录，**未改任何断言**。
3. `packages/material_sdk` 无测试目录 → 补测试（现 28 例）。
4. `FidePropType.parse` 只认 `enumeration`，spec 写 `type: enum` 导致 `overflow`/`variant` 被静默丢弃 → 加 `enum` 别名。
5. `spec_test` 硬断言 `FidePropType.values.length == 7` → 手册 §6.11 第 1 步要求 `list`，改为 8。
6. 手册 §6.11.5 步骤 2 标题写「8 个布局控件」，括号里却列了 10 个
   （`Row` `Column` `Stack` `Wrap` `Container` `Padding` `Center` `Align` `SizedBox` `Divider`）。
   `TOTAL_LISTED=10` vs `TITLE_SAYS=8`。按括号内的 10 项执行，标题数字当笔误，
   已登记在 `TODO.md` 待裁决。

## 待目标环境验证（不许当成已完成）

- `flutter run` 真启动、SIGTERM→3s→SIGKILL 真生效：需真实 macOS 桌面会话。
- VM Service 连接与热重载：需实例先起来；`_attachVmFromConsole` 只按正则抓 `http://127.0.0.1:PORT/…=/`。
- 错误跳转的行定位精度：靠 `EditableText` 的 selection + 自动滚动，软换行下的视觉落点未验证。
- 新物料在画布上的实际渲染：17 个 emitter 只验了生成文本，没有在真 Flutter 里跑过。

## 待定（需人裁决）

- 手册 §6.3 的 `group: color` 与 `FidePropGroup` 三值（content / appearance / behavior）不一致：
  是补 color 分组，还是手册改表格。
- §6.11.5 步骤 2 的「8」与括号内 10 项不符（见上）。

待人工：`ACCEPTANCE.sha256` 首次封存需人执行 `dart run tool/acceptance.dart --seal`（0A.6）。
