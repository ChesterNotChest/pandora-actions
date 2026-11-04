/// 员工端主页顶部两个公司摘要的**应用层视图模型**。
///
/// 这些类型不是 API DTO：它们不参与序列化、不携带 HTTP 形状，只描述页面要
/// 呈现什么。真实后端适配由 `FieldHomeRepository` 的实现负责把已生成客户端的
/// 读数映射到这里；具体 API 调用收在独立适配器，生产入口注入真实实现。
///
/// 首页不再承载个人十大任务或今天日志；这两项能力仍由各自独立页面提供。
library;

import 'package:flutter/foundation.dart';
import 'package:pandora_actions/core/time/business_time.dart';

import '../annotations/annotation_repository.dart';
import '../../../core/ui/task_status.dart';

/// 顶部两区标识 —— 位置与标题的唯一来源。
///
/// 顺序即版式顺序：左侧公司目标，右侧公司十大重要事项。
enum HomeSectionId {
  /// 左侧：管理端设置的公司目标。
  companyGoals('公司十大目标'),

  /// 右侧：与本人关联、今天或未来到期的公司任务摘要。
  ///
  /// 可见标题按本轮需求使用「公司十大重要事项」，数据仍来自现有
  /// upcoming-home 查询，不新建“重要事项”后端资源。
  companyTasks('公司十大重要事项');

  const HomeSectionId(this.title);

  /// 大标题。**固定**，不随状态、数据量或交互变化。
  final String title;

  /// 空态标题；与读取失败、权限失败区分。
  String get emptyTitle => '暂无内容';

  /// 真实空态文字；每格各写各的，不与失败文案混用。
  String get emptyMessage => switch (this) {
    HomeSectionId.companyGoals => '管理端还没有配置公司目标。',
    HomeSectionId.companyTasks => '今天和未来没有即将到期的任务。',
  };

  /// 失败说明的标题。空态与失败必须可区分。
  String get failureTitle => '读取失败';
}

/// 目标状态 —— `backend--goal` 只有「进行中」与「已归档」两态。
enum HomeGoalState {
  ongoing('进行中'),
  archived('已归档');

  const HomeGoalState(this.label);

  final String label;
}

/// 一条公司目标（顶部左区）。
@immutable
class HomeGoalSummary {
  const HomeGoalSummary({
    required this.id,
    required this.text,
    this.state = HomeGoalState.ongoing,
  });

  final String id;
  final String text;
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

/// 一条公司任务摘要（顶部右区）。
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

  final String id;
  final String title;
  final TaskStatus status;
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

/// 业务时钟：把「今天」固定到业务时区。
///
/// 首页和每日事项表单使用它确定默认业务日期；每日事项的保存与拖动统一由
/// [BusinessTime] 换算，不使用设备本地日期。
class FieldHomeClock {
  const FieldHomeClock({Duration timeZoneOffset = BusinessTime.defaultOffset})
    : _offset = timeZoneOffset,
      _time = null;

  const FieldHomeClock.withTime(this._time) : _offset = null;

  factory FieldHomeClock.configured({BusinessTime? time}) =>
      FieldHomeClock.withTime(time ?? BusinessTime.fromEnvironment());

  factory FieldHomeClock.offset(Duration offset) =>
      FieldHomeClock.withTime(BusinessTime(offset));

  final Duration? _offset;
  final BusinessTime? _time;

  BusinessTime get time => _time ?? BusinessTime(_offset!);

  Duration get timeZoneOffset => time.offset;

  DateTime now() => DateTime.now();

  DateTime businessToday() => businessDateOf(now());

  DateTime businessDateOf(DateTime moment) => time.dateOfInstant(moment);

  static int dayIndex(DateTime date) =>
      DateTime.utc(date.year, date.month, date.day).millisecondsSinceEpoch ~/
      Duration.millisecondsPerDay;
}
