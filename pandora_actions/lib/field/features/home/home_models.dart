/// 员工端主页四格的**应用层视图模型**。
///
/// 这些类型不是 API DTO：它们不参与序列化、不携带 HTTP 形状，只描述页面要呈现
/// 什么。真实后端适配由 `FieldHomeRepository` 的实现负责把已生成客户端的读数
/// 映射到这里；具体 API 调用收在独立适配器，生产入口注入真实实现，未配置来源时如实失败。
///
/// 四个板块的数据口径来自各自 backend 规格，本文件 **不重复定义** 比较键：
/// 排序由服务端按 `backend--task` 已确认口径给出，页面只保持到达顺序。
library;

import 'package:flutter/foundation.dart';
import 'package:pandora_actions/core/time/business_time.dart';

import '../annotations/annotation_repository.dart';
import '../../../core/ui/task_status.dart';

/// 四格标识 —— 位置与标题的唯一来源（`frontend--field-home` 的固定表格）。
///
/// 顺序即版式顺序：左上 → 右上 → 左下 → 右下。
enum HomeSectionId {
  /// 左上：管理端设置的公司目标。
  companyGoals('公司十大目标'),

  /// 右上：与本人关联、今天或未来到期的最近任务（自动，非管理端手选）。
  companyTasks('公司十大任务'),

  /// 左下：标题为「个人十大任务」，但仍由系统自动取本人关联任务前十条，
  /// 不是个人十大任务面保存的手选名单；名称变更不改变数据与排序。
  myRelatedTasks('个人十大任务'),

  /// 右下：本人今天的单条日志（不是历史范围）。
  recentJournals('今天的日志');

  const HomeSectionId(this.title);

  /// 大标题。**固定**，不随状态、数据量或交互变化。
  final String title;

  /// 空态标题；日志格用友好的当日提醒，不暗示读取失败或数据缺失。
  String get emptyTitle => switch (this) {
    HomeSectionId.recentJournals => '今天还没有写日志',
    _ => '暂无内容',
  };

  /// 真实空态文字。每格各写各的：空结果与读取失败必须能区分，
  /// 也不能用「暂无数据」这类同一句话互相替代。
  ///
  /// 只写普通用户能懂的一句话：数据口径（前十条、今天、日期）留在本文件与
  /// 规格里，不作为产品文案出现，也不提任何实现细节。
  String get emptyMessage {
    switch (this) {
      case HomeSectionId.companyGoals:
        return '管理端还没有配置公司目标。';
      case HomeSectionId.companyTasks:
        return '今天和未来没有即将到期的任务。';
      case HomeSectionId.myRelatedTasks:
        return '目前没有与你有关联的任务。';
      case HomeSectionId.recentJournals:
        return '写几句今天做了什么，之后可以在这里回看。';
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

/// 一条任务摘要（右上「公司十大任务」与左下「个人十大任务」共用）。
@immutable
class HomeTaskSummary {
  final List<TagLabel> tags;
  const HomeTaskSummary({
    this.tags = const [],
    required this.id,
    required this.title,
    required this.status,
    this.dueAt,
    this.tagColorHex,
  });

  /// 任务标识 —— 点击后按它打开完整详情页。
  final String id;

  /// 任务名称。
  final String title;

  /// 任务真实状态（四状态之一）。页面如实呈现，不推算、不伪装。
  final TaskStatus status;

  /// 截止时间（结束时间）；未知时为 null，不编造。
  final DateTime? dueAt;
  final String? tagColorHex;

  @override
  bool operator ==(Object other) =>
      other is HomeTaskSummary &&
      other.id == id &&
      other.title == title &&
      other.status == status &&
      other.dueAt == dueAt &&
      other.tagColorHex == tagColorHex &&
      listEquals(other.tags, tags);

  @override
  int get hashCode =>
      Object.hash(id, title, status, dueAt, tagColorHex, Object.hashAll(tags));

  @override
  String toString() => 'HomeTaskSummary($id, $title, ${status.label})';
}

/// 一条日志摘要（右下格）。
///
/// 数据来自本人**今天的个人日志**（`backend--journal`），不是程序运行日志，
/// 也不拿历史日志补位。页面只做正文摘要；全文由日志页
/// （`frontend--field-journal`）的只读全文承载。
@immutable
class HomeJournalSummary {
  final List<TagLabel> tags;
  const HomeJournalSummary({
    this.tags = const [],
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
      other.text == text &&
      listEquals(other.tags, tags);

  @override
  int get hashCode => Object.hash(id, businessDate, text, Object.hashAll(tags));

  @override
  String toString() =>
      'HomeJournalSummary($id, ${businessDate.toIso8601String()})';
}

/// 业务时钟：把「今天」固定到 `PANDORA_TIME_ZONE` 配置的业务时区。
///
/// 主页右下格的日期范围是「今天及之前九天」，判据必须是业务日期而不是客户端
/// 本地日期 —— `backend--journal` 明确客户端本地日期不作为写入判据，
/// 读取口径同样按业务时区，否则跨时区或跨零点时范围会错一天。
class FieldHomeClock {
  /// 常量上下文使用默认业务时区；生产装配通过 [FieldHomeClock.configured]
  /// 或显式 [time] 读取编译期配置。
  const FieldHomeClock({Duration timeZoneOffset = BusinessTime.defaultOffset})
    : _offset = timeZoneOffset,
      _time = null;

  /// 从已有统一编解码器构造。
  const FieldHomeClock.withTime(this._time) : _offset = null;

  /// 从构建配置构造（默认 `PANDORA_TIME_ZONE`）。
  factory FieldHomeClock.configured({BusinessTime? time}) =>
      FieldHomeClock.withTime(time ?? BusinessTime.fromEnvironment());

  /// 兼容按偏移构造的测试与嵌入方。
  factory FieldHomeClock.offset(Duration offset) =>
      FieldHomeClock.withTime(BusinessTime(offset));

  final Duration? _offset;
  final BusinessTime? _time;

  /// 统一业务时区编解码。
  BusinessTime get time => _time ?? BusinessTime(_offset!);

  /// 业务时区相对 UTC 的偏移（兼容既有调用）。
  Duration get timeZoneOffset => time.offset;

  /// 此刻（UTC 瞬时）。测试覆写它以固定「今天」。
  DateTime now() => DateTime.now();

  /// 业务日期（UTC 标记、只含年月日）。
  DateTime businessToday() => businessDateOf(now());

  /// 把任意 UTC 瞬时折算为业务日历日。
  DateTime businessDateOf(DateTime moment) => time.dateOfInstant(moment);

  /// 日期序号：用 UTC 零点做整数除法，避免夏令时造成的 23/25 小时误差。
  static int dayIndex(DateTime date) =>
      DateTime.utc(date.year, date.month, date.day).millisecondsSinceEpoch ~/
      Duration.millisecondsPerDay;
}
