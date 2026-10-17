/// 员工端主页四格的**应用层视图模型**。
///
/// 这些类型不是 API DTO：它们不参与序列化、不携带 HTTP 形状，只描述页面要呈现
/// 什么。真实后端适配由 `FieldHomeRepository` 的实现负责把已生成客户端的读数
/// 映射到这里；具体业务 API 适配仍按 Q-96 后置，所以没有任何生产实现，页面默认如实失败。
///
/// 四个板块的数据口径来自各自 backend 规格，本文件 **不重复定义** 比较键：
/// 排序由服务端按 `backend--task` 已确认口径给出，页面只保持到达顺序。
library;

import 'package:flutter/foundation.dart';

import '../../../core/ui/task_status.dart';

/// 四格标识 —— 位置与标题的唯一来源（`frontend--field-home` 的固定表格）。
///
/// 顺序即版式顺序：左上 → 右上 → 左下 → 右下。
enum HomeSectionId {
  /// 左上：管理端设置的公司目标。
  companyGoals('公司十大目标'),

  /// 右上：管理端设置的公司任务。
  companyTasks('公司十大任务'),

  /// 左下：与当前用户有关联的任务前十条（系统自动产生，本人不维护）。
  myRelatedTasks('与自己有关联的任务'),

  /// 右下：本人近十个自然日的日志。
  recentJournals('最近十天的日志');

  const HomeSectionId(this.title);

  /// 大标题。**固定**，不随状态、数据量或交互变化。
  final String title;

  /// 真实空态文字。每格各写各的：空结果与读取失败必须能区分，
  /// 也不能用「暂无数据」这类同一句话互相替代。
  ///
  /// 只写普通用户能懂的一句话：数据口径（配置顺序、前十条、近十个自然日、
  /// 缺日不补足）留在本文件与规格里，不作为产品文案出现，也不提任何实现细节。
  String get emptyMessage {
    switch (this) {
      case HomeSectionId.companyGoals:
        return '管理端还没有配置公司目标。';
      case HomeSectionId.companyTasks:
        return '管理端还没有配置公司任务。';
      case HomeSectionId.myRelatedTasks:
        return '目前没有与你有关联的任务。';
      case HomeSectionId.recentJournals:
        return '最近十天（含今天）还没有你的日志。';
    }
  }

  /// 失败说明的标题。与空态区分：失败必须同时给出文字与重试入口。
  String get failureTitle => '读取失败';
}

/// 目标状态 —— `backend--goal` 只有「进行中」与「已归档」两态。
///
/// 这是显示语义枚举，不是任务状态：目标不套用待审核/已驳回/已关闭。
enum HomeGoalState {
  /// 进行中：唯一允许出现在主页配置里的状态。
  ongoing('进行中'),

  /// 已归档：已退出未结束集合，主页不再展示。
  archived('已归档');

  const HomeGoalState(this.label);

  /// 完整状态文字（不靠颜色单独表意）。
  final String label;
}

/// 一条公司目标（左上格）。
@immutable
class HomeGoalSummary {
  const HomeGoalSummary({
    required this.id,
    required this.text,
    this.state = HomeGoalState.ongoing,
  });

  /// 目标标识。
  final String id;

  /// 目标原文（后端只存原文，页面不加工、不摘要成新文案）。
  final String text;

  /// 目标状态；配置只引用进行中目标，已归档即从列表移除且不补位。
  final HomeGoalState state;

  bool get isOngoing => state == HomeGoalState.ongoing;

  @override
  bool operator ==(Object other) =>
      other is HomeGoalSummary &&
      other.id == id &&
      other.text == text &&
      other.state == state;

  @override
  int get hashCode => Object.hash(id, text, state);

  @override
  String toString() => 'HomeGoalSummary($id, $text, ${state.label})';
}

/// 一条任务摘要（右上「公司十大任务」与左下「与自己有关联的任务」共用）。
@immutable
class HomeTaskSummary {
  const HomeTaskSummary({
    required this.id,
    required this.title,
    required this.status,
    this.dueAt,
  });

  /// 任务标识 —— 点击后按它打开完整详情页。
  final String id;

  /// 任务名称。
  final String title;

  /// 任务真实状态（四状态之一）。页面如实呈现，不推算、不伪装。
  final TaskStatus status;

  /// 截止时间（结束时间）；未知时为 null，不编造。
  final DateTime? dueAt;

  @override
  bool operator ==(Object other) =>
      other is HomeTaskSummary &&
      other.id == id &&
      other.title == title &&
      other.status == status &&
      other.dueAt == dueAt;

  @override
  int get hashCode => Object.hash(id, title, status, dueAt);

  @override
  String toString() => 'HomeTaskSummary($id, $title, ${status.label})';
}

/// 管理端「公司十大任务」配置里的一条。
///
/// 显示开关属于管理端配置（`frontend--admin-task`）：关掉的条目在主页不出现，
/// 且 **不自动选择新任务补足**，其余条目保持相对顺序整体前移。
@immutable
class HomeCompanyTaskEntry {
  const HomeCompanyTaskEntry({required this.task, this.showInHome = true});

  /// 任务摘要（含真实状态）。
  final HomeTaskSummary task;

  /// 该条的显示开关；`false` → 主页不展示。
  final bool showInHome;

  @override
  bool operator ==(Object other) =>
      other is HomeCompanyTaskEntry &&
      other.task == task &&
      other.showInHome == showInHome;

  @override
  int get hashCode => Object.hash(task, showInHome);
}

/// 一条日志摘要（右下格）。
///
/// 数据来自本人**个人日志**（`backend--journal`），不是程序运行日志。
/// 页面只做单行摘要；全文由日志页（`frontend--field-journal`）的只读全文承载。
@immutable
class HomeJournalSummary {
  const HomeJournalSummary({
    required this.id,
    required this.businessDate,
    required this.text,
  });

  /// 日志标识 —— 点击后进入只读全文。
  final String id;

  /// 业务日期（东八区，日期粒度）。范围判定与倒序都按它，不按客户端本地时间。
  final DateTime businessDate;

  /// 日志原文。页面不摘要成新文案，也不在主页提供编辑。
  final String text;

  @override
  bool operator ==(Object other) =>
      other is HomeJournalSummary &&
      other.id == id &&
      other.businessDate == businessDate &&
      other.text == text;

  @override
  int get hashCode => Object.hash(id, businessDate, text);

  @override
  String toString() =>
      'HomeJournalSummary($id, ${businessDate.toIso8601String()})';
}

/// 业务时钟：把「今天」固定到后端使用的业务时区（东八区）。
///
/// 主页右下格的日期范围是「今天及之前九天」，判据必须是业务日期而不是客户端
/// 本地日期 —— `backend--journal` 明确客户端本地日期不作为写入判据，
/// 读取口径同样按业务时区，否则跨时区或跨零点时范围会错一天。
class FieldHomeClock {
  const FieldHomeClock({this.timeZoneOffset = const Duration(hours: 8)});

  /// 业务时区相对 UTC 的偏移。
  final Duration timeZoneOffset;

  /// 此刻。测试覆写它以固定「今天」。
  DateTime now() => DateTime.now();

  /// 业务日期（去时间的当天零点），供范围判定与展示分组使用。
  DateTime businessToday() => businessDateOf(now());

  /// 把任意时刻折算为业务时区下的日期（去时间）。
  DateTime businessDateOf(DateTime moment) {
    final DateTime shifted = moment.toUtc().add(timeZoneOffset);
    return DateTime(shifted.year, shifted.month, shifted.day);
  }

  /// 日期序号：用 UTC 零点做整数除法，避免夏令时造成的 23/25 小时误差。
  static int dayIndex(DateTime date) =>
      DateTime.utc(date.year, date.month, date.day).millisecondsSinceEpoch ~/
      Duration.millisecondsPerDay;
}
