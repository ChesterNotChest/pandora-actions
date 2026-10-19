import 'package:pandora_actions/core/ui/paper_icon.dart';
import 'package:pandora_actions/field/navigation/field_branch.dart';
import 'package:pandora_actions/field/navigation/field_tab.dart';

/// 员工端底部导航的**唯一权威**栏目表：恰好五个入口。
///
/// 顺序即导航顺序，与 `FieldRoutes` 的栏根一一对应：
/// 主页 `/`、视图 `/calendar`、日志 `/journal`（含个人十大任务面）、
/// AI 分析 `/ai`、我的 `/profile`。
///
/// 图形取自 `core/ui/paper_icon.dart`（同一系列手绘轮廓图标）；
/// 选中态用同一图形 + 主题的柔和黄指示底，不换成第二套图标语言。
class FieldTabRegistry {
  const FieldTabRegistry._();

  static const List<FieldTabDescriptor> descriptors = <FieldTabDescriptor>[
    FieldTabDescriptor(
      branch: FieldBranch.home,
      label: '主页',
      tooltip: '主页',
      glyph: PaperGlyph.home,
    ),
    FieldTabDescriptor(
      branch: FieldBranch.calendar,
      label: '视图',
      tooltip: '视图（日历）',
      glyph: PaperGlyph.calendar,
    ),
    FieldTabDescriptor(
      branch: FieldBranch.journal,
      label: '日志',
      tooltip: '日志（可翻转到个人十大任务）',
      glyph: PaperGlyph.journal,
    ),
    FieldTabDescriptor(
      branch: FieldBranch.ai,
      label: 'AI 分析',
      tooltip: 'AI 分析',
      glyph: PaperGlyph.ai,
    ),
    FieldTabDescriptor(
      branch: FieldBranch.profile,
      label: '我的',
      tooltip: '我的',
      glyph: PaperGlyph.person,
    ),
  ];

  /// 该栏在导航中的描述；未登记的栏是编码错误，直接失败而不是静默跳过，
  /// 否则会表现成「某个入口点了没反应」。
  static FieldTabDescriptor descriptorOf(FieldBranch branch) {
    for (final descriptor in descriptors) {
      if (descriptor.branch == branch) return descriptor;
    }
    throw ArgumentError.value(
      branch,
      'branch',
      '未在 FieldTabRegistry 登记该栏；底部导航只有五个入口',
    );
  }
}
