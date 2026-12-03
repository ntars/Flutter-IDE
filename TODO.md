# TODO（给人看的待决清单）

| [ ] 事项 | 阻塞原因 | 谁来决 |
|---|---|---|
| [ ] `dart run tool/acceptance.dart --seal` 首次封存台账 | 手册 0A.6：封存需人工确认，模型不许自行封存 | 人（YG） |
| [ ] `flutter build macos` 的 T-M4-01 / T-M6-01 运行期验收 | 手册 0A.3：运行期行为须标注「待目标环境验证」；本机可跑但要人确认产物能双击启动 | 人（YG） |
| [ ] `dist/` 产物签名与公证 | 需 Developer ID 证书 | 人（YG） |
| [ ] GitHub Actions 三平台实跑（T-M6-02） | 需 push 到远端触发，模型不擅自 push | 人（YG） |
| [ ] 手册 §6.3 的 `group: color` 是否要补成分组 | 实现里只有 content/appearance/behavior 三值，`color` 会被静默归到 content | 人（YG） |
| [ ] `search_panel` / `git_panel` 是否要重新做成真功能 | 三个未挂载的假 UI 已按禁区 14 删除；要重做需先定数据源（文件搜索 / `git status`） | 人（YG） |
| [ ] 手册 §6.11.5 步骤 2 写「8 个布局控件」，括号内列 10 个 | `TOTAL_LISTED=10` vs `TITLE_SAYS=8`；已按 10 项执行完，标题数字是否改手册 | 人（YG） |
| [ ] `admin_dashboard` 模板 `flutter build macos` 验证 | 模板已补全（intent + delta + pubspec），但需目标环境运行 `flutter build macos` | 人（YG） |
| [ ] 面板目录从 9 补到 12（缺 search_panel / git_panel / lightbulb_panel） | 需先确定功能定义和数据源，再实现 UI + 接入 shell_state.dart | 人（YG） |
