# Fide 发布与安装说明（macOS）

## 1. 适用范围

本文覆盖 Fide 0.2.0 的 macOS 桌面包：从源码构建、安装、首次运行、升级、卸载与回滚保证。CLI 与内核是纯 Dart，可在任何 Dart 3.14+ 环境中独立运行。

## 2. 前置条件

| 项 | 要求 |
|---|---|
| Flutter SDK | 3.50.0（Dart 3.14+） |
| Xcode | 完整 Xcode；若 `xcode-select` 指向 Command Line Tools，脚本已通过 `DEVELOPER_DIR` 指定完整 Xcode |
| 磁盘 | 构建约 1 GB 临时空间，发布包约 40 MB |
| 签名 | 默认 ad-hoc 签名，无 Apple Developer ID；首次打开需系统「仍要打开」确认 |

## 3. 一键发布

```sh
# 从仓库根
./scripts/release_macos.sh
```

脚本执行：

1. `flutter build macos --release`，产出 `packages/ide_app/build/macos/Build/Products/Release/Fide.app`
2. 复制到 `dist/Fide.app` 并写入 `dist/BUILD_INFO.txt`（版本、时间、commit）
3. 生成 `dist/Fide-<版本>-macos.zip`
4. 生成 `dist/Fide-<版本>-macos.dmg`

`dist/` 已在 `.gitignore`，不会污染源码仓库。可通过 `FLUTTER=/path/to/flutter` 覆盖 SDK 路径，通过 `DEVELOPER_DIR` 覆盖 Xcode 路径。

## 4. 验收产物

脚本完成后应存在：

```text
dist/Fide.app/
dist/BUILD_INFO.txt
dist/Fide-<版本>-macos.zip
dist/Fide-<版本>-macos.dmg
```

DMG 应可挂载并包含 `Fide.app`；ZIP 解压后应为同一个 app。确认版本：`defaults read dist/Fide.app/Contents/Info.plist CFBundleShortVersionString`。

## 5. 安装与运行

### 5.1 DMG（推荐）

1. 双击 DMG 挂载。
2. 将 `Fide.app` 拖到「应用程序」。
3. 首次打开：右键 → 打开（或在「系统设置 → 隐私与安全性」点「仍要打开」）。
4. 应用启动后，顶部「项目」输入框填入一个含 `design/intents/` 的项目绝对路径，点「打开」。仓库自带 `templates/starter_app` 可直接试用。

### 5.2 ZIP

解压 ZIP，将 `Fide.app` 拖到「应用程序」，后续同 DMG 步骤。

## 6. 用户交互闭环

| 动作 | 位置 | 结果 |
|---|---|---|
| 打开项目 | 顶部工具条 | 大纲/画布/属性/冲突/同步率加载真实 intent + delta |
| 切换断点 | 画布顶部胶囊（窄窗时在画布底部） | 属性面板显示当前档位有效值，画布按档位缩放预览 |
| 改属性 | 属性面板输入框/开关/下拉 | 内存 delta 变化，顶部显示「未保存」 |
| 回收覆盖 | 属性面板「回收此节点全部覆盖」；冲突卡片「新基线」 | 删除对应 delta 条目，回到生成基线 |
| 保存 | 顶部「保存 delta」 | 写入 `<project>/design/deltas/<page>.delta.yaml` |
| 校验 | 顶部「校验/生成自检」 | 按 CLI 同链检查校验结果、生成四档片段并做语法自检 |
| 点选定位 | 运行中目标应用（VM Service） | `FideVmBridge.onSelect` 将 identifier 映射到大纲节点 |

画布明确标注「源码预览 · 未连接 VM」：它展示的是源码投影，而非运行时截图，不冒充运行时真值。

## 7. 升级

下载新版本 DMG/ZIP，覆盖「应用程序」中的 `Fide.app`。项目文件不需要迁移；版本变化时先读 [`acceptance.md`](acceptance.md) 的对应条目。

## 8. 卸载

删除「应用程序」中的 `Fide.app`。Fide 不写系统配置、不注册全局命令、不收集遥测；项目文件保留在用户目录中。

## 9. 回滚保证

Fide 的项目状态全部是磁盘明文：

- `design/intents/*.intent.yaml`：意图大纲
- `design/deltas/*.delta.yaml`：用户微调（扁平单键）
- `blocks/*/spec.yaml`：物料协议
- `lib/generated/*.page.dart`：可重新生成的产物

删除 Fide 后，模板或用户项目仍可直接 `flutter run`；运行 `fide build ... --check` 可从 intent + delta 重新验证产物。任何覆盖都可通过属性面板「回收」或手工删除 delta 条目回到基线。

## 10. 故障排查

| 症状 | 处理 |
|---|---|
| 首次打开被 macOS 拦截 | 右键 → 打开；或在隐私与安全性中允许 |
| 「打不开项目」 | 确认路径含 `design/intents/*.intent.yaml`；物料库可在项目 `blocks/` 或仓库根 `blocks/` |
| 属性改了没生效 | 确认当前断点档位；点「保存 delta」；再看 `design/deltas/<page>.delta.yaml` |
| 校验报错 | 看左侧状态栏诊断；`fide validate --project ... --blocks ...` 可给出同样结果 |
| 生成语法自检失败 | 退出码 70 且不写盘；检查意图与覆盖路径后重试 |
