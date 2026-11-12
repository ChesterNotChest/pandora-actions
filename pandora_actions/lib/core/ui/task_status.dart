import 'package:flutter/painting.dart' show Color;

/// 任务五状态的**显示语义**枚举。
///
/// 这不是 API DTO，也不参与序列化：`backend--task` 是状态的唯一来源，
/// 这里只给后端定义的状态提供统一的显示名称与着色入口，不改写状态、
/// 来源、排序或审核规则。
///
/// 状态包含待审核、已驳回、进行中、已完成与待验收；
/// 页面排序仍按后端返回，不按本枚举重排。
enum TaskStatus {
  /// 待审核 —— 柔和黄。
  pendingReview('待审核'),

  /// 已驳回 —— 珊瑚粉。
  rejected('已驳回'),

  /// 进行中 —— 浅蓝。
  ongoing('进行中'),

  /// 已完成 —— 淡紫。
  closed('已完成'),

  /// 待验收 —— 等待验收审批，尚未完成。
  toBeClosed('待验收');

  const TaskStatus(this.label);

  /// 完整状态名称。着色不得单独表意：标签与任务行/条必须同时显示该文字。
  final String label;

  /// 与颜色无关的冗余标识（形状/文字）之一，供无障碍与「不靠色相判断」使用。
  String get shapeKey => name;

  /// 宽松解析后端既有字面量。
  ///
  /// 无法识别时返回 `null` —— **不猜测**、不落到默认状态。调用方据此显示
  /// 「未知状态」并保留原始文字，而不是把未知情况伪装成四状态之一。
  static TaskStatus? tryParse(Object? raw) {
    if (raw is TaskStatus) return raw;
    if (raw == null) return null;

    final String text = raw.toString().trim();
    if (text.isEmpty) return null;

    for (final TaskStatus status in TaskStatus.values) {
      if (status.name == text || status.label == text) return status;
    }

    final String normalized = text
        .replaceAll(RegExp(r'[\s_\-]'), '')
        .toLowerCase();
    switch (normalized) {
      case 'pendingreview':
      case 'pending':
      case 'review':
      case '待审核':
        return TaskStatus.pendingReview;
      case 'rejected':
      case 'reject':
      case '已驳回':
      case '驳回':
        return TaskStatus.rejected;
      case 'ongoing':
      case 'inprogress':
      case 'active':
      case '进行中':
        return TaskStatus.ongoing;
      case 'tobeclosed':
      case '待关闭': // 兼容旧服务端/缓存，仅新名称用于显示。
      case '待验收':
        return TaskStatus.toBeClosed;
      case 'closed':
      case 'close':
      case 'done':
      case '已关闭':
      case '已完成':
      case '关闭':
        return TaskStatus.closed;
      default:
        return null;
    }
  }
}

/// [TaskColor] 所需的最小着色接口，由 `theme/AppColors` 实现。
///
/// 抽象成接口而不是直接依赖 `AppColors`，是为了让只用到状态色的部件
/// （日历画布、任务条）不必拖入主题实现，同时仍保证全应用只有一套算法。
abstract interface class TaskColors {
  /// 状态色以 `0.60` 不透明度叠加到内容表面之后的**最终**底色。
  Color taskTint(TaskStatus status);

  /// 最终底色之上的文字色，保证对比度。
  Color taskInk(TaskStatus status);

  /// 重叠任务条仍可辨认的 `1` 像素边界。
  Color get taskBorder;
}

/// 任务着色 —— 低饱和、半透明，各处一致。
///
/// `standard--frontend-visual-style` 规定：状态色以对应色板值的 `0.60` 不透明度
/// 叠加在内容表面之上，文字使用主文字色，并显示完整状态名称。月格任务行、
/// 周视图任务条、日视图任务卡与详情状态标签 **共用本类**，不各算一套。
class TaskColor {
  const TaskColor._();

  /// 叠加底色时使用的不透明度。
  static const double tintOpacity = 0.60;

  /// 已与内容表面合成的最终底色（不透明），用于任务行 / 任务条 / 任务卡 / 标签。
  static Color tint(TaskColors colors, TaskStatus status) =>
      colors.taskTint(status);

  /// 底色之上的文字色，保证对比度。
  static Color ink(TaskColors colors, TaskStatus status) =>
      colors.taskInk(status);

  /// 重叠任务条仍可辨认的 `1` 像素边界。
  static Color border(TaskColors colors, TaskStatus status) =>
      colors.taskBorder;

  /// 不依赖色相的冗余标识：完整状态名称。
  static String accessibleLabel(TaskStatus status) => status.label;
}
