import 'package:pandora_actions/core/api/generated/openapi.swagger.dart' as gen;
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/time/business_time.dart';

import '../../../api/field_api.dart';
import '../../../api/field_api_mapping.dart';
import '../../calendar/calendar_repository.dart';
import '../person_calendar_overview.dart';

/// 目标员工月概览的真实适配器。
///
/// 经共享 `FieldApi.invoke` 调用已生成的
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
      final Object? raw = await api.invoke(
        (client, authorization) => client.apiPeoplePersonIdCalendarOverviewGet(
          authorization: authorization,
          personId: id,
          month: time.yearMonthToApi(month),
        ),
      );
      final gen.PersonCalendarOverview data =
          FieldApiMapping.decode<gen.PersonCalendarOverview>(
            raw,
            gen.PersonCalendarOverview.fromJson,
            'people/{personId}/calendar-overview',
          );
      return _overview(data);
    } catch (error) {
      throw _failure(error);
    }
  }

  PersonCalendarOverview _overview(gen.PersonCalendarOverview data) {
    final String? userId = data.userId?.toString();
    final DateTime? month = data.month == null
        ? null
        : _parseMonth(data.month!);
    final int? completed = _nonNegative(data.completed, 'completed');
    final int? executable = _nonNegative(data.executable, 'executable');
    final bool? applicable = data.applicable;
    if (userId == null ||
        userId.isEmpty ||
        month == null ||
        completed == null ||
        executable == null ||
        applicable == null) {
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
      name: FieldApiMapping.cleanText(data.name),
      phone: FieldApiMapping.cleanText(data.phone),
      email: FieldApiMapping.cleanText(data.email),
    );
  }

  static int? _nonNegative(int? value, String field) {
    if (value == null) return null;
    if (value < 0) {
      throw AppFailure.malformedResponse(
        developerDetail: 'calendar-overview.$field 不是非负整数。',
      );
    }
    return value;
  }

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
