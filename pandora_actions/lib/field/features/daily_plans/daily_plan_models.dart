import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/time/business_time.dart';

/// 一条私有每日事项。
///
/// 承载服务端返回的标识、正文及起止 UTC 瞬时，不含 owner、审计字段、
/// 任务状态或标签。业务日期和墙钟通过 [BusinessTime] 派生。
@immutable
class DailyPlan {
  const DailyPlan({
    required this.id,
    required this.content,
    required this.startInstant,
    DateTime? endInstant,
  }) : endInstant = endInstant ?? startInstant;

  final int id;
  final String content;
  final DateTime startInstant;
  final DateTime endInstant;

  /// 事项所属业务日历日（UTC 标记、只含年月日）。
  DateTime businessDate(BusinessTime time) => time.dateOfInstant(startInstant);

  /// 事项的业务墙钟（UTC 标记的年月日时分秒毫秒组件）。
  DateTime wallStart(BusinessTime time) => time.toWall(startInstant);

  DailyPlan copyWith({
    String? content,
    DateTime? startInstant,
    DateTime? endInstant,
  }) => DailyPlan(
    id: id,
    content: content ?? this.content,
    startInstant: startInstant ?? this.startInstant,
    endInstant: endInstant ?? this.endInstant,
  );

  @override
  bool operator ==(Object other) =>
      other is DailyPlan &&
      other.id == id &&
      other.content == content &&
      other.startInstant == startInstant &&
      other.endInstant == endInstant;

  @override
  int get hashCode => Object.hash(id, content, startInstant, endInstant);

  @override
  String toString() => 'DailyPlan($id, $content, $startInstant)';
}

/// 表单提交的每日事项草稿。
///
/// 表单内容与起止业务墙钟；保存时按业务时区编码为 UTC 瞬时。
@immutable
class DailyPlanDraft {
  const DailyPlanDraft({
    required this.content,
    required this.businessDate,
    this.endWall,
  });

  final String content;
  final DateTime businessDate;
  final DateTime? endWall;

  String get normalizedContent => content.trim();

  bool get hasContent => normalizedContent.isNotEmpty;

  /// 起始业务墙钟，按界面精度保留年月日、时和分。
  DateTime get midnightWall => DateTime.utc(
    businessDate.year,
    businessDate.month,
    businessDate.day,
    businessDate.hour,
    businessDate.minute,
  );

  DailyPlanDraft copyWith({
    String? content,
    DateTime? businessDate,
    DateTime? endWall,
  }) => DailyPlanDraft(
    content: content ?? this.content,
    businessDate: businessDate ?? this.businessDate,
    endWall: endWall ?? this.endWall,
  );
}

/// 每日事项的时间计算统一入口。
class DailyPlanTimes {
  const DailyPlanTimes._();

  /// 业务日期零点对应的 UTC 瞬时。
  static DateTime instantForDate(BusinessTime time, DateTime businessDate) =>
      time.toInstant(
        DateTime.utc(businessDate.year, businessDate.month, businessDate.day),
      );

  /// 只改年月日、保留原事项的时/分/秒/毫秒，并编码成 UTC 瞬时。
  static DateTime moveToDate(
    BusinessTime time,
    DateTime originalInstant,
    DateTime targetDate,
  ) {
    final DateTime wall = time.toWall(originalInstant);
    return time.toInstant(
      DateTime.utc(
        targetDate.year,
        targetDate.month,
        targetDate.day,
        wall.hour,
        wall.minute,
        wall.second,
        wall.millisecond,
      ),
    );
  }

  /// 将接口时间编码为固定的 UTC `Z` 毫秒字符串。
  static String encodeInstant(BusinessTime time, DateTime instant) =>
      time.instantToApi(instant);

  /// 业务月左闭右开查询边界。
  static ({DateTime start, DateTime end}) monthRange(
    BusinessTime time,
    DateTime month,
  ) {
    final DateTime start = DateTime.utc(month.year, month.month);
    final DateTime end = DateTime.utc(month.year, month.month + 1);
    return (start: instantForDate(time, start), end: instantForDate(time, end));
  }
}

/// 每日事项失败类别。
enum DailyPlansFailureKind {
  unavailable,
  network,
  timeout,
  denied,
  notFound,
  validation,
  conflict,
  malformed,
  unknown,
}

/// 每日事项领域失败：用户文案与诊断信息分开。
@immutable
class DailyPlansFailure implements Exception {
  const DailyPlansFailure(this.kind, this.userMessage, {this.code, this.cause});

  final DailyPlansFailureKind kind;
  final String userMessage;
  final String? code;
  final Object? cause;

  static const DailyPlansFailure unavailable = DailyPlansFailure(
    DailyPlansFailureKind.unavailable,
    '每日事项暂时不可用，请稍后重试。',
  );

  static DailyPlansFailure from(Object error) {
    if (error is DailyPlansFailure) return error;
    if (error is! AppFailure) {
      return DailyPlansFailure(
        DailyPlansFailureKind.unknown,
        '操作失败，请重试。',
        cause: error,
      );
    }
    final DailyPlansFailureKind kind = switch (error.kind) {
      FailureKind.network => DailyPlansFailureKind.network,
      FailureKind.timeout => DailyPlansFailureKind.timeout,
      FailureKind.forbidden ||
      FailureKind.unauthorized => DailyPlansFailureKind.denied,
      FailureKind.notFound => DailyPlansFailureKind.notFound,
      FailureKind.validation => DailyPlansFailureKind.validation,
      FailureKind.conflict => DailyPlansFailureKind.conflict,
      FailureKind.malformedResponse => DailyPlansFailureKind.malformed,
      FailureKind.backendUnavailable => DailyPlansFailureKind.unavailable,
      _ => DailyPlansFailureKind.unknown,
    };
    final String message = switch (kind) {
      DailyPlansFailureKind.network => '网络不可用，请检查连接后重试。',
      DailyPlansFailureKind.timeout => '操作超时，请重试。',
      DailyPlansFailureKind.denied => '没有权限查看或修改每日事项。',
      DailyPlansFailureKind.notFound => '事项已不存在，可能已被删除。',
      DailyPlansFailureKind.validation => '内容或日期不符合要求，请检查后重试。',
      DailyPlansFailureKind.conflict => '事项已被更新，请刷新后重试。',
      DailyPlansFailureKind.unavailable => '每日事项暂时不可用，请稍后重试。',
      DailyPlansFailureKind.malformed => '每日事项数据暂时无法读取，请重试。',
      DailyPlansFailureKind.unknown => '操作失败，请重试。',
    };
    return DailyPlansFailure(kind, message, code: error.code, cause: error);
  }

  @override
  String toString() =>
      'DailyPlansFailure(${kind.name}${code == null ? '' : ', $code'}): '
      '$userMessage';
}

/// 每日事项表单/列表的稳定 Key。
class DailyPlansKeys {
  const DailyPlansKeys._();

  static const Key calendar = ValueKey<String>('daily-plans-calendar');
  static const Key header = ValueKey<String>('daily-plans-header');
  static const Key monthLabel = ValueKey<String>('daily-plans-month-label');
  static const Key addButton = ValueKey<String>('daily-plans-add');
  static const Key backToCurrentMonth = ValueKey<String>(
    'daily-plans-back-to-current-month',
  );
  static const Key status = ValueKey<String>('daily-plans-status');
  static const Key hiddenMenu = ValueKey<String>('daily-plans-hidden-menu');
  static const Key editor = ValueKey<String>('daily-plans-editor');
  static const Key editorContent = ValueKey<String>(
    'daily-plans-editor-content',
  );
  static const Key editorDate = ValueKey<String>('daily-plans-editor-date');
  static const Key editorSave = ValueKey<String>('daily-plans-editor-save');
  static const Key editorDelete = ValueKey<String>('daily-plans-editor-delete');

  static Key bar(int id) => ValueKey<String>('daily-plans-bar-$id');

  /// 同一事项跨周/可见区间中断时会渲染多个段，用周起始日和起始列区分。
  static Key barSegment(int id, DateTime weekStart, int startColumn) =>
      ValueKey<String>(
        'daily-plans-bar-$id-${AppDate.dayShort(weekStart)}-$startColumn',
      );
  static Key hiddenHint(DateTime day) =>
      ValueKey<String>('daily-plans-hidden-${AppDate.dayShort(day)}');
  static Key hiddenItem(int id) =>
      ValueKey<String>('daily-plans-hidden-item-$id');
  static Key dayTarget(DateTime day) =>
      ValueKey<String>('daily-plans-day-${AppDate.dayShort(day)}');
}
