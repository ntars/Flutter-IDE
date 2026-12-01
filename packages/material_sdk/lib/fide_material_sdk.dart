/// 物料协议与 SDK。
///
/// **协议的作用：让第三方能写物料而不改引擎。这是生态能不能长的分水岭**
/// （方案 §8.1）。
///
/// 这一层只定义「物料长什么样」，不含任何实现。物料本身放在仓库的 `blocks/`
/// 下，每个目录一份 `spec.yaml`。本包负责把那份 YAML 读成强类型对象，
/// 好让校验器与属性面板能基于它工作。
///
/// 协议刻意保持小而严：属性类型只有八种（第七种之后补的 `list` 是 `DataTable`
/// 这类「构造参数是 List」的控件的前置，手册 §6.11），多一种就多一份分支。
library;

export 'src/spec/block_spec.dart';
export 'src/spec/loader.dart';
export 'src/spec/prop_edit.dart';
