/// 图片资源存在性检查。
///
/// 手册 §6.11.1 代价 3 要求 `Image` 走字面路径时「校验器检查文件是否存在」。
/// 但 `FideValidator` 是纯函数、不碰文件系统（R-FID-06 确定性、R-FID-03 不把
/// 业务逻辑散到面板）。所以这里不塞进七条规则里，而是独立成一个诊断函数：
/// 「文件是否存在」由调用方注入——CLI 用真实磁盘，测试用内存集合。
///
/// 为什么不并入 [FideValidator]：七条规则是「正反例可枚举」的结构约束，
/// 而这是一条需要外部世界回答的问题。混在一起，校验器就没法在纯内存里跑，
/// golden 测试也要带 fixture 目录。
library;

import '../project_model/intent.dart';
import '../project_model/node.dart';

/// 规则名。出现在诊断里，CI 可按这个名字只看这一类。
const String fideImageAssetRule = 'image-asset-exists';

/// 找出所有引用了不存在图片的节点。
///
/// 只报 `warning`：缺图不会让产物编不过，只是运行时是个空白方块。按
/// [FideSeverity.blocks] 的定义，warning 不阻断 build——把人挡在门外的事
/// 留给结构性错误。
///
/// [exists] 收项目根相对的路径（与 `Image.asset` 的写法一致），由调用方
/// 决定怎么判真伪：CLI 走 `File(root/path).existsSync()`，测试直接查集合。
List<FideDiagnostic> checkImageAssets({
  required FidePage page,
  required bool Function(String relativePath) exists,
}) {
  final diagnostics = <FideDiagnostic>[];
  for (final node in page.walk()) {
    if (!_isImage(node)) continue;
    final raw = node.props['path'];
    if (raw is! String) continue;
    final path = raw.trim();
    // 空路径属于「必填没填」，由解析层和物料校验报，不在这里重复报。
    if (path.isEmpty) continue;
    if (exists(path)) continue;
    diagnostics.add(
      FideDiagnostic(
        severity: FideSeverity.warning,
        message: '图片资源不存在：$path',
        nodeId: node.id,
        hint: '把文件放到项目下，或在属性面板改成存在的路径；'
            '生成物会照抄这个路径，缺文件时运行时是空白方块。',
        rule: fideImageAssetRule,
      ),
    );
  }
  return diagnostics;
}

/// `Image` 也可能被包在自定义命名的物料里，所以按 widget 前缀判，
/// 不写死 `ntars.image`——第三方物料复用同一 emitter 时也要被查到。
bool _isImage(FideNode node) {
  final widget = node.widget;
  if (widget == null) return false;
  return widget == 'ntars.image' || widget.endsWith('.image');
}
