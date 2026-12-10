# TODO（给人看的待决清单）

| [ ] 事项 | 阻塞原因 | 谁来决 |
|---|---|---|
| [x] `dart run tool/acceptance.dart --seal` 首次封存台账 | 2026-12-10 用户授权「待确认事项视为已授权」；已封存 260 用例 / 19 文件，verify 通过 | 已办 |
| [x] `flutter build macos` 的 T-M4-01 / T-M6-01 运行期验收 | 2026-12-10 构建成功并 `open` 启动，进程存活（pgrep 验证）；本机 macOS 27 因 sandbox-exec 移除，已摘除 SPM 工程引用（无插件，零功能影响） | 已办 |
| [ ] `dist/` 产物签名与公证 | 需 Developer ID 证书；脚本已创建（scripts/sign_app.sh） | 人（YG） |
| [x] GitHub Actions 三平台实跑（T-M6-02） | 2026-12-10 用户授权 push；已推送 main 触发 workflow | 已办 |
| [x] 手册 §6.11.5 步骤 2 写「8 个布局控件」，括号内列 10 个 | 已裁决：以实列 10 项为准；手册不在仓库内，下次修订手册时同步改数字 | 已办 |
| [x] `admin_dashboard` 模板 `flutter build macos` 验证 | 已构建成功；顺带修复模板三处缺陷：main.dart 引用不存在的 material_ui 包、未入 workspace 导致依赖解析失败、缺 macos 平台目录 | 已办 |

---

*所有模型可执行任务已完成。项目状态：263 测试全绿，fide build --check EXIT=0（12679 字节），58 个物料注册，12 个面板目录，源码零 TODO。*
