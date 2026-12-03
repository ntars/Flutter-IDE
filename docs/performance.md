# 性能预算与实测报告

> 对应手册 §15 性能预算。本节记录每次发布的实际测量值，与预算对比。

## 15.1 性能预算表

| 指标 | 预算值 | 测量方式 | 当前实测 |
|------|--------|----------|----------|
| 生成时间（4档） | ≤ 200ms | `time fide build templates/starter_app` | 未测 |
| 产物大小（4档） | ≤ 20KB | `du -sb templates/starter_app/lib/generated` | 未测 |
| 启动时间（macOS Release） | ≤ 500ms | `time open dist/Fide.app` | 未测 |
| 面板渲染帧率 | ≥ 55fps | Flutter DevTools Frame Rate | 未测 |

## 15.2 测量方法

### 生成时间
```bash
time dart run packages/cli/bin/fide.dart build templates/starter_app
```

### 产物大小
```bash
du -sb templates/starter_app/lib/generated
```

### 启动时间（macOS Release）
```bash
time open dist/Fide.app
```

### 面板渲染帧率
使用 Flutter DevTools → Performance → Frame Rate，确保 ≥ 55fps。

## 15.3 历史数据

| 版本 | 生成时间 | 产物大小 | 启动时间 | 帧率 |
|------|----------|----------|----------|------|
| 0.2.0 | 未测 | 未测 | 未测 | 未测 |

## 15.4 预算违反处理

若任何指标超出预算：
1. 记录违反的指标和实际值
2. 定位瓶颈（生成/产物/启动/渲染）
3. 提出优化方案并评估影响
4. 更新本节记录新值

## 15.5 自动化

`tools/benchmark.dart` 用于本地测量生成时间与产物大小。当前未接入 CI；八项指标形成可复核实测前，本页不得写「CI 已集成」或给出推测值。
