/// 员工端视图页（月 / 周 / 日）的**应用层视图数据**。
///
/// 这些类型不是 API DTO：不参与序列化、不携带 HTTP 形状、不猜端点与字段名。
/// 真实后端适配由 `FieldCalendarRepository` 的实现负责把已生成客户端的读数映射
/// 到这里；具体 API 调用收在独立适配器，生产入口注入真实实现，未配置来源时如实失败。
///
/// 日期归属与排序口径引用 `backend--task`：任务有开始时间与结束时间，
/// 查询先过滤后排序。本文件不新增第二个归属规则、不使用已废除的优先级字段，
/// 也不把日志当成日历内容。
library;

import 'package:flutter/foundation.dart';

import '../annotations/annotation_repository.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/task_status.dart';

/// 完整业务墙钟标签：`YYYY.MM.DD HH:mm`。
///
/// 日历的语义与详情入口用它表达真实起止时刻，不把业务墙钟再做时区偏移。
String formatBusinessWallClock(DateTime wall) {
  String two(int value) => value.toString().padLeft(2, '0');
  return '${AppDate.dayShort(wall)} '
      '${two(wall.hour)}:${two(wall.minute)}';
}

/// 一条任务在日历中的呈现事实。
@immutable
class CalendarTask {
  final List<TagLabel> tags;
  const CalendarTask({
    this.tags = const [],
    required this.id,
    required this.title,
    required this.start,
    required this.end,
    this.status,
    this.rawStatus,
    this.createdAt,
    this.creatorId,
    this.creatorName,
    this.assigneeNames = const <String>[],
    this.peopleLoaded = false,
    this.peopleReadFailed = false,
    this.tagColorHex,
    this.tagName,
  });

  /// 任务标识 —— 点击后按它打开完整详情。
  final String id;
  final String? tagColorHex;

  /// 与 [tagColorHex] 同一个首个有效标签的展示名称。
  ///
  /// 仅在 API 标签列表的第一项同时给出合法颜色时读取；无标签或该项没有
  /// 可读名称时为 `null`。颜色与名称必须来自同一个标签，不得错配。
  final String? tagName;

  /// 任务名称。
  final String title;

  /// 开始时刻（任务起）：**业务墙钟**，`DateTime.utc` 承载业务时区的年月日时分。
  ///
  /// 由 API 绝对时刻经 `BusinessTime.parseInstant` 换算，含真实时分；不得再对
  /// 它调用 `toLocal()` 或做第二次时区偏移。
  final DateTime start;

  /// 结束时刻（截止时间）：业务墙钟，语义同 [start]。
  final DateTime end;

  /// 识别出的四状态之一；后端给出无法识别的字面量时为 `null`（不猜测、不落默认态）。
  final TaskStatus? status;

  /// 后端返回的原始状态字面量，未知状态时如实呈现原文。
  final String? rawStatus;

  /// 创建时刻，仅用于 `backend--task` 排序口径的第三项；缺失时按 id 兜底。
  final DateTime? createdAt;

  /// 创建人标识（服务端 `creatorId`），不作为姓名显示。
  final String? creatorId;

  /// 创建人姓名，由任务详情的用户标识查询真实用户资料。
  final String? creatorName;

  /// 接收/关联人姓名，由详情 assigneeIds 查询真实用户资料。
  final List<String> assigneeNames;

  /// 已读取任务详情中的人员关系；true 且名单为空才表示确实无接收人。
  final bool peopleLoaded;

  /// 人员信息有读取失败；保留任务与已获得的姓名，不把失败当作无人关联。
  final bool peopleReadFailed;

  /// 开始日（日粒度）。
  DateTime get startDay => AppDate.dateOnly(start);

  /// 结束日（日粒度）。
  DateTime get endDay => AppDate.dateOnly(end);

  /// 跨越的自然日数（含首尾）。同日任务为 1。
  int get spanDays => endDay.difference(startDay).inDays + 1;

  /// 状态显示名：四状态用统一名称，未知状态如实显示后端原文，绝不伪装成进行中。
  String get statusLabel {
    final TaskStatus? parsed = status;
    if (parsed != null) return parsed.label;
    final String raw = (rawStatus ?? '').trim();
    return raw.isEmpty ? '未知状态' : raw;
  }

  /// 月/周任务条只显示任务名称；状态不进入条内文字。
  ///
  /// 状态仍通过颜色、语义名称与日视图状态标签表达；月/周条不为状态牺牲名称宽度。
  String get calendarLine => title;

  /// 创建人显示：真实姓名 > 真实缺失提示。不把 id 编成姓名。
  String get creatorLabel {
    final String name = (creatorName ?? '').trim();
    if (name.isNotEmpty) return name;
    return '未提供';
  }

  /// 接收/关联人显示：只列服务端实际给出的姓名；没有就如实显示未提供。
  String get assigneeLabel {
    final List<String> names = assigneeNames
        .map((String value) => value.trim())
        .where((String value) => value.isNotEmpty)
        .toList(growable: false);
    return names.isEmpty ? '未提供' : names.join('、');
  }

  /// 该任务是否覆盖某一天（含首尾，日粒度）。
  bool covers(DateTime day) {
    final DateTime target = AppDate.dateOnly(day);
    return !target.isBefore(startDay) && !target.isAfter(endDay);
  }

  /// 与该日期范围是否有交集（含首尾，日粒度）。
  bool intersects(DateTime rangeStart, DateTime rangeEnd) {
    final DateTime from = AppDate.dateOnly(rangeStart);
    final DateTime to = AppDate.dateOnly(rangeEnd);
    return !endDay.isBefore(from) && !startDay.isAfter(to);
  }

  @override
  bool operator ==(Object other) =>
      other is CalendarTask &&
      other.id == id &&
      other.title == title &&
      other.status == status &&
      other.rawStatus == rawStatus &&
      other.start == start &&
      other.end == end &&
      other.createdAt == createdAt &&
      other.creatorId == creatorId &&
      other.creatorName == creatorName &&
      other.peopleLoaded == peopleLoaded &&
      other.peopleReadFailed == peopleReadFailed &&
      other.tagColorHex == tagColorHex &&
      other.tagName == tagName &&
      listEquals(other.tags, tags) &&
      listEquals(other.assigneeNames, assigneeNames);

  @override
  int get hashCode => Object.hash(
    id,
    title,
    status,
    rawStatus,
    start,
    end,
    createdAt,
    creatorId,
    creatorName,
    peopleLoaded,
    peopleReadFailed,
    tagColorHex,
    tagName,
    Object.hashAll(assigneeNames),
    Object.hashAll(tags),
  );

  @override
  String toString() =>
      'CalendarTask($id, $title, $statusLabel, ${AppDate.dayShort(startDay)}'
      '..${AppDate.dayShort(endDay)})';
}

/// 一页任务读取结果。末页由实现（后端）显式给出，不以条数猜。
@immutable
class CalendarTaskPage {
  const CalendarTaskPage({
    required this.tasks,
    required this.hasMore,
    this.total,
    this.notModified = false,
  });

  final List<CalendarTask> tasks;

  /// `true` 表示后面还有数据；末页必须显式给 `false`。
  final bool hasMore;

  /// 可选总数；未知时为 `null`，不推算。
  final int? total;
  final bool notModified;

  static const CalendarTaskPage empty = CalendarTaskPage(
    tasks: <CalendarTask>[],
    hasMore: false,
  );

  @override
  String toString() =>
      'CalendarTaskPage(${tasks.length} 条, hasMore: $hasMore, total: $total)';
}

/// 按日期范围的读取条件（日粒度，含首尾）。
@immutable
class CalendarQuery {
  const CalendarQuery({
    required this.start,
    required this.end,
    this.offset = 0,
    this.limit = 200,
  });

  /// 范围起始日（含）。
  final DateTime start;

  /// 范围结束日（含）。
  final DateTime end;

  final int offset;
  final int limit;

  /// 查询指纹：同一数据源 + 同一查询条件 = 同一 key，供加载协调合并并发请求。
  Object get key =>
      'calendar:${AppDate.dayShort(start)}..${AppDate.dayShort(end)}';

  CalendarQuery copyWith({int? offset, int? limit}) => CalendarQuery(
    start: start,
    end: end,
    offset: offset ?? this.offset,
    limit: limit ?? this.limit,
  );

  /// 下一页（同一查询条件，偏移前进一页）。
  CalendarQuery nextPage() => copyWith(offset: offset + limit);

  @override
  bool operator ==(Object other) =>
      other is CalendarQuery &&
      other.start == start &&
      other.end == end &&
      other.offset == offset &&
      other.limit == limit;

  @override
  int get hashCode => Object.hash(start, end, offset, limit);

  @override
  String toString() =>
      'CalendarQuery(${AppDate.dayShort(start)}..${AppDate.dayShort(end)}, '
      'offset: $offset, limit: $limit)';
}

/// 月/周范围读取的完整结果（分页取到末页后合并）。
@immutable
class CalendarRangeData {
  const CalendarRangeData({
    required this.tasks,
    this.truncated = false,
    this.requestOrder = 0,
  });

  /// 已按 `backend--task` 口径排序的任务。
  final List<CalendarTask> tasks;

  /// 达到取数上限仍未到末页 —— 界面如实说明「未全部载入」，不假装完整。
  final bool truncated;

  /// 同一控制器内的请求发起顺序，用于比较重叠范围里的同一任务。
  final int requestOrder;

  static const CalendarRangeData empty = CalendarRangeData(
    tasks: <CalendarTask>[],
  );

  @override
  String toString() =>
      'CalendarRangeData(${tasks.length} 条, truncated: $truncated)';
}
