import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/time/business_time.dart';

import '../../../api/field_api.dart';
import '../../../api/field_api_mapping.dart';
import '../../../api/field_api_raw.dart';
import '../../calendar/calendar_repository.dart';
import '../person_calendar_overview.dart';

/// 目标员工月概览的真实适配器。
///
/// 生成客户端当前尚未包含该 endpoint；在契约生成前经共享 `FieldApi.invoke`
/// 发真实 GET。路径与查询参数固定为
/// `GET /api/people/{personId}/calendar-overview?month=YYYY-MM`，不读公司
/// completion-rate，不遍历分页任务。
class PersonCalendarOverviewApiRepository
    implements PersonCalendarOverviewRepository {
  PersonCalendarOverviewApiRepository(this.api, {BusinessTime? time})
    : time = time ?? BusinessTime.fromEnvironment();

  final FieldApi api;
  final BusinessTime time;

  @override
  Future<PersonCalendarOverview> loadOverview(
    String personId,
    DateTime month,
  ) async {
    try {
      final int? id = int.tryParse(personId);
      if (id == null || id <= 0) {
        throw AppFailure.malformedResponse(
          developerDetail: '目标人员 id 不是正整数，不能读取月概览。',
        );
      }
      final Map<String, dynamic> data = await api.rawGetMap(
        '/api/people/$id/calendar-overview',
        query: <String, dynamic>{'month': _monthKey(month)},
      );
      return _overview(data);
    } catch (error) {
      throw _failure(error);
    }
  }

  PersonCalendarOverview _overview(Map<String, dynamic> data) {
    final Object? rawUserId = data['userId'];
    final String? userId = rawUserId?.toString();
    final Object? rawMonth = data['month'];
    final DateTime? month = rawMonth is String ? _parseMonth(rawMonth) : null;
    final int? completed = _intOf(data['completed'], 'completed');
    final int? executable = _intOf(data['executable'], 'executable');
    final Object? applicable = data['applicable'];
    if (userId == null ||
        userId.isEmpty ||
        month == null ||
        completed == null ||
        executable == null ||
        applicable is! bool) {
      throw AppFailure.malformedResponse(
        developerDetail:
            'calendar-overview 缺少 userId/month/completed/'
            'executable/applicable 或类型不符。',
      );
    }
    return PersonCalendarOverview(
      userId: userId,
      month: month,
      completed: completed,
      executable: executable,
      applicable: applicable,
      name: _textOf(data['name']),
      phone: _textOf(data['phone']),
      email: _textOf(data['email']),
    );
  }

  static int? _intOf(Object? value, String field) {
    if (value is int && value >= 0) return value;
    if (value is num && value >= 0 && value == value.roundToDouble()) {
      return value.toInt();
    }
    if (value == null) return null;
    throw AppFailure.malformedResponse(
      developerDetail: 'calendar-overview.$field 不是非负整数。',
    );
  }

  static String? _textOf(Object? value) {
    if (value == null) return null;
    if (value is! String) {
      throw AppFailure.malformedResponse(
        developerDetail: 'calendar-overview 资料字段不是字符串或 null。',
      );
    }
    final String text = value.trim();
    return text.isEmpty ? null : text;
  }

  static String _monthKey(DateTime month) =>
      '${month.year.toString().padLeft(4, '0')}-'
      '${month.month.toString().padLeft(2, '0')}';

  static DateTime? _parseMonth(String raw) {
    final RegExpMatch? match = RegExp(r'^(\d{4})-(\d{2})$')
        .firstMatch(raw.trim());
    if (match == null) return null;
    final int year = int.parse(match.group(1)!);
    final int month = int.parse(match.group(2)!);
    if (month < 1 || month > 12) return null;
    return DateTime.utc(year, month);
  }

  CalendarFailure _failure(Object error) {
    if (error is CalendarFailure) return error;
    final AppFailure failure = error is AppFailure
        ? error
        : FieldApiMapping.failure(error);
    final CalendarFailureKind kind = switch (failure.kind) {
      FailureKind.unauthorized ||
      FailureKind.forbidden => CalendarFailureKind.denied,
      FailureKind.timeout => CalendarFailureKind.timeout,
      _ => CalendarFailureKind.unknown,
    };
    return CalendarFailure(kind, failure.fieldUserMessage, code: failure.code);
  }
}
