import 'package:pandora_actions/core/ui/paper_icon.dart';
import 'package:pandora_actions/field/navigation/field_branch.dart';

/// 一个底部导航栏目的静态描述。
///
/// 只描述「长什么样、叫什么」，不描述页面内容：页面由各自的 owner 提供，
/// 经 `FieldPageSlots` 接进来。这样导航项集合可以与页面实现分开评审。
///
/// 图标一律取 `core/ui/paper_icon.dart` 的**同一系列手绘轮廓图形**
/// （`standard--frontend-visual-style`「图标采用同一系列的手绘轮廓语言」），
/// 页面不得各自另取一套图标。
class FieldTabDescriptor {
  const FieldTabDescriptor({
    required this.branch,
    required this.label,
    required this.tooltip,
    required this.glyph,
    this.iconSize = 28,
  });

  final FieldBranch branch;

  /// 底部导航的短文字（重要导航必须有可见文字标签）。
  final String label;

  /// 无障碍名称与长按说明。
  final String tooltip;

  /// 该入口在手绘轮廓系列中的图形。
  final PaperGlyph glyph;

  /// 顶层导航图标视觉尺寸，基线为 `28`。
  final double iconSize;
}
