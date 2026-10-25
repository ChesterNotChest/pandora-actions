import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:pandora_actions/field/features/calendar/calendar_repository.dart';
import 'package:pandora_actions/field/features/person_calendar/api/person_calendar_overview_api_repository.dart';
import 'package:pandora_actions/field/features/person_calendar/person_calendar_overview.dart';

import 'support.dart';

void main() {
  test('overviewUsesTargetMonthCountsNotCompanyRateOrRatePercent', () async {
    final FieldApiTestHarness harness = FieldApiTestHarness((
      http.Request request,
    ) async {
      expect(request.method, 'GET');
      expect(request.headers['Authorization'], 'Bearer test-token');
      expect(request.url.path, '/api/people/77/calendar-overview');
      expect(request.url.queryParameters['month'], '2026-10');
      return jsonResponse(<String, Object?>{
        'userId': 77,
        'name': '张三',
        'phone': '13800000000',
        'email': 'zhangsan@example.com',
        'month': '2026-10',
        'completed': 1,
        'executable': 3,
        'applicable': true,
        // 服务端若返回 ratePercent，页面也不得消费它；完成率必须由计数计算。
        'ratePercent': 99,
      });
    });
    final api = await harness.build();
    addTearDown(harness.dispose);
    final PersonCalendarOverview overview =
        await PersonCalendarOverviewApiRepository(api)
            .loadOverview('77', DateTime.utc(2026, 10));

    expect(overview.userId, '77');
    expect(overview.name, '张三');
    expect(overview.phone, '13800000000');
    expect(overview.email, 'zhangsan@example.com');
    expect(overview.month, DateTime.utc(2026, 10));
    expect(overview.completed, 1);
    expect(overview.executable, 3);
    expect(overview.applicable, isTrue);
    expect(overview.completionPercent, 33);
    expect(harness.requests, hasLength(1));
    expect(
      harness.requests.every(
        (http.Request request) =>
            request.url.path == '/api/people/77/calendar-overview' &&
            request.url.queryParameters['month'] == '2026-10',
      ),
      isTrue,
    );
    expect(
      harness.requests.where(
        (http.Request request) => request.url.path.contains('completion-rate'),
      ),
      isEmpty,
    );

    final FieldApiTestHarness denied = FieldApiTestHarness(
      (http.Request request) async =>
          errorResponse(403, code: 'FORBIDDEN', message: '无权查看该员工概览'),
    );
    final deniedApi = await denied.build();
    addTearDown(denied.dispose);
    await expectLater(
      PersonCalendarOverviewApiRepository(deniedApi)
          .loadOverview('77', DateTime.utc(2026, 10)),
      throwsA(
        isA<CalendarFailure>().having(
          (CalendarFailure failure) => failure.kind,
          'kind',
          CalendarFailureKind.denied,
        ),
      ),
    );
    expect(denied.requests.single.url.path, '/api/people/77/calendar-overview');
    expect(denied.requests.single.url.queryParameters['month'], '2026-10');
  });

  test('overviewRejectsMalformedMonthAndMissingCounts', () async {
    final FieldApiTestHarness harness = FieldApiTestHarness(
      (http.Request request) async => jsonResponse(<String, Object?>{
        'userId': 77,
        'month': '2026-13',
        'completed': 1,
        'executable': 3,
        'applicable': true,
      }),
    );
    final api = await harness.build();
    addTearDown(harness.dispose);
    await expectLater(
      PersonCalendarOverviewApiRepository(api)
          .loadOverview('77', DateTime.utc(2026, 10)),
      throwsA(isA<CalendarFailure>()),
    );
  });
}
