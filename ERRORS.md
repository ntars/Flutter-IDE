# 错误模式库（规则 ID → 根因 → 正确做法）

> 每轮随入口包注入相关条目（手册 0A.4）。

| 规则 ID | 根因 | 正确做法 |
|---|---|---|
| R-FID-19 | 把「我跑过了」当证据 | 只贴命令 + 退出码 + 关键行原文 |
| R-FID-03 | 在 `ide_app` 里组装派生数据（`_recompute` 循环 resolve） | 派生函数落在 `ide_core`，外壳只调用 |
| R-FID-12 | orphan 恒 0（`origin` getter 只有两分支） | 补「delta 键集合 − base 节点集合」差集，合成 `origin = orphan` 的值 |
| R-FID-24 | 假面板（断点/变量/调用栈）冒充调试能力 | 整体删除类，只留运行/停止/热重载/控制台/错误跳转 |
| §7-14 | 假数据撑 UI：硬编码列表、只打印命令的假终端、没挂载也没接数据源的 search / git / lightbulb 面板 | 要么接真实数据源，要么整块删除；删除后在文件头写一行为什么删 |
| M5 控制台 | TextField 每次 build 都 `TextEditingController(text: …)`，光标每次归零、无法跳行 | controller 放 State 里持有，按 path / content 变化显式同步，再消费 pendingJumpLine |
| M5 控制台 | `ConsoleView` 直接读 `FideShellState`，导致渲染逻辑无法单独测 | 组件只吃 `List<FideConsoleLine>` + 回调，state 在外层拼 |
