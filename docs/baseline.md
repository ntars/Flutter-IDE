# Flutter-IDE 基线报告

> 生成时间：2026-11-28T22:40:00+08:00
> 手册版本：v2（M0 定基阶段）

## 1. 测试用例统计

### ide_core（核心库）
- **50 个测试用例**，全部通过
- 覆盖：文档解析、物料校验（block-registered / token-ref）、delta 往返、断点归类、意图解析、代码生成（四档 + delta 合成）、AST 锚点定位、意图写回

### ide_app（桌面应用）
- **10 个测试用例**，全部通过
- 覆盖：加载模板项目、大纲面板渲染、属性面板分组、冲突面板、同步率面板、用户旅程（打开→编辑→保存→重开）

## 2. 物料生态

已注册 **3 个物料**：

| ID | 类型 | Flutter Widget | 版本 |
|---|---|---|---|
| `ntars.card` | 容器 | Card | v1.0.0 |
| `ntars.button` | 叶子 | FilledButton | v1.0.0 |
| `ntars.text` | 叶子 | Text | v1.0.0 |

- 设计令牌：**47 条**
- 断点档位：**4 档**（compact ≥0.0 / medium ≥600.0 / expanded ≥840.0 / large ≥1200.0）

## 3. 启动耗时

| 套件 | 用例数 | real 时间 |
|---|---|---|
| `dart test packages/ide_core` | 50 | ~1.4s |
| `flutter test packages/ide_app/test` | 10 | ~2.8s |

## 4. CLI 门禁命令

| 命令 | 结果 |
|---|---|
| `dart analyze` | exit 0（11 info，无 error/warning） |
| `fide validate --project templates/starter_app --blocks blocks` | home: 通过（6 个节点） |
| `fide build --project templates/starter_app --blocks blocks --check` | 检查完成：home（4 档，12679 字节） |

## 5. 版本信息

- 当前版本：0.2.0
- 单一真源：`VERSION` 文件
- 同步脚本：`tools/sync_version.dart --check`
