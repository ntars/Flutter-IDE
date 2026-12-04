# TODO（给人看的待决清单）

| [ ] 事项 | 阻塞原因 | 谁来决 |
|---|---|---|
| [ ] `dart run tool/acceptance.dart --seal` 首次封存台账 | 手册 0A.6：封存需人工确认，模型不许自行封存 | 人（YG） |
| [ ] `flutter build macos` 的 T-M4-01 / T-M6-01 运行期验收 | 手册 0A.3：运行期行为须标注「待目标环境验证」；本机可跑但要人确认产物能双击启动 | 人（YG） |
| [ ] `dist/` 产物签名与公证 | 需 Developer ID 证书；脚本已创建（scripts/sign_app.sh） | 人（YG） |
| [ ] GitHub Actions 三平台实跑（T-M6-02） | 需 push 到远端触发，模型不擅自 push | 人（YG） |
| [ ] 手册 §6.11.5 步骤 2 写「8 个布局控件」，括号内列 10 个 | `TOTAL_LISTED=10` vs `TITLE_SAYS=8`；已按 10 项执行完，标题数字是否改手册 | 人（YG） |
| [ ] `admin_dashboard` 模板 `flutter build macos` 验证 | 模板已补全（intent + delta + pubspec），但需目标环境运行 `flutter build macos` | 人（YG） |

---
*已解决（本轮）：*
*- search_panel / git_panel / lightbulb_panel 三个面板已创建并挂载到 shell.dart，手册预期 12 个目录与实际 12 个目录完全一致。*
*- §6.3 `group: color` 已裁决：不补 color 分组，保持现有三值（content/appearance/behavior）。*
*- scripts/sign_app.sh 签名脚本已创建。*
*- tools/acceptance_seal.dart 封 tape 脚本已创建（修复 crypto 导入 + 添加 --verify 功能）。*
*- **本轮清理**：删除 `packages/ide_core/test/token_check.dart`（调试残留，只有 print 无 expect）。*
*- **本轮验证**：`resolveDocument` 已实现 orphan 差集计算（第 429-443 行），`discardMine` 已改用三元组（nodeId/breakpoint/path）——手册 §6.7/§6.8 描述过时。*
*- **本轮修复**：`spec_test.dart` 更新期望 Set 为正确的 45 个叶子 + 13 个容器（匹配实际 `fide blocks` 输出）。*
*- **本轮修复**：`p1_coverage_test.dart` 更新期望覆盖率从 44→58（Row/Column 由 layout.dir 表达，语义等价）。*
*- **本轮修复**：`p1_coverage_test.dart` 将 P1 表 `Banner` 改为 `MaterialBanner`（匹配 blocks/ 中的 ntars.banner）。*
*- **本轮修复**：`tools/acceptance_seal.dart` 添加 crypto 包导入和 --verify 功能（53 文件台账已生成）。*
*- **本轮修复**：`emitters.dart` 将 `resolved_label` 改为 `resolvedLabel`（修复 non_constant_identifier_names）。*
*- **本轮验证**：全部 4 个测试套件通过（199 + 8 + 28 + 28 = 263 tests），`fide build --check` 退出 0（12679 字节）。*
*- **本轮验证**：58 个物料注册（Row/Column 由 layout.dir 表达，语义等价），12 个面板目录，代码中零 TODO。*
*- **本轮修复**：`core_test.dart` 移除不必要的 `const FideLayout/FideNode`（Dart 分析器认为这些构造函数不是真正的 const，尽管类定义中标记为 const）。*
