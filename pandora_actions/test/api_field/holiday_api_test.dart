import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/time/business_time.dart';
import 'package:pandora_actions/field/api/field_data_sources.dart';
import 'package:pandora_actions/field/features/holiday/api/holiday_api_repository.dart';
import 'package:pandora_actions/field/features/holiday/holiday_models.dart';

import 'support.dart';

void main() {
  const BusinessTime time = BusinessTime(Duration(hours: 8));

  test('公共日历请求使用 from/to 左闭右开并映射完整区间', () async {
    final harness = FieldApiTestHarness((request) async {
      expect(request.method, 'GET');
      expect(request.url.path, '/api/holiday-calendar');
      expect(request.url.queryParameters, <String, String>{
        'from': '2026-10-01',
        'to': '2026-10-06',
      });
      expect(request.headers['authorization'], 'Bearer test-token');
      expect(request.body, isEmpty);
      return jsonResponse(<Object?>[
        <String, Object?>{
          'date': '2026-10-01',
          'kind': 'HOLIDAY_REST',
          'name': '国庆节',
        },
        <String, Object?>{'date': '2026-10-02', 'kind': 'MAKEUP_WORK'},
        <String, Object?>{'date': '2026-10-03', 'kind': 'WEEKEND_REST'},
        <String, Object?>{'date': '2026-10-04', 'kind': 'REGULAR_WORK'},
        <String, Object?>{'date': '2026-10-05', 'kind': 'UNKNOWN'},
      ]);
    });
    addTearDown(harness.dispose);
    final repository = HolidayCalendarApiRepository(
      await harness.build(),
      time: time,
    );

    final days = await repository.readRange(
      from: DateTime.utc(2026, 10, 1),
      toExclusive: DateTime.utc(2026, 10, 6),
    );

    expect(days.map((day) => day.date), <DateTime>[
      DateTime.utc(2026, 10, 1),
      DateTime.utc(2026, 10, 2),
      DateTime.utc(2026, 10, 3),
      DateTime.utc(2026, 10, 4),
      DateTime.utc(2026, 10, 5),
    ]);
    expect(days[0].kind, HolidayCalendarKind.holidayRest);
    expect(days[0].mark, CalendarHolidayMark.rest);
    expect(days[0].name, '国庆节');
    expect(days[1].mark, CalendarHolidayMark.work);
    expect(days[2].mark, isNull);
    expect(days[3].mark, isNull);
    expect(days[4].kind, HolidayCalendarKind.unknown);
    expect(days[4].mark, isNull);
  });

  test('未知 kind 不猜测标记', () async {
    final harness = FieldApiTestHarness(
      (_) async => jsonResponse(<Object?>[
        <String, Object?>{'date': '2026-10-01', 'kind': 'SOMETHING_NEW'},
      ]),
    );
    addTearDown(harness.dispose);
    final repository = HolidayCalendarApiRepository(
      await harness.build(),
      time: time,
    );

    final days = await repository.readRange(
      from: DateTime.utc(2026, 10, 1),
      toExclusive: DateTime.utc(2026, 10, 2),
    );

    expect(days, hasLength(1));
    expect(days.single.kind, HolidayCalendarKind.unknown);
    expect(days.single.mark, isNull);
  });

  test('响应不是数组、缺日、重复或窗口外日期都拒绝整份结果', () async {
    final List<({Object? data, DateTime from, DateTime to})> cases =
        <({Object? data, DateTime from, DateTime to})>[
          (
            data: <String, Object?>{'unexpected': <Object?>[]},
            from: DateTime.utc(2026, 10, 1),
            to: DateTime.utc(2026, 10, 2),
          ),
          (
            data: <Object?>[
              <String, Object?>{'kind': 'HOLIDAY_REST'},
            ],
            from: DateTime.utc(2026, 10, 1),
            to: DateTime.utc(2026, 10, 2),
          ),
          (
            data: <Object?>[
              <String, Object?>{'date': '2026-10-01', 'kind': 'HOLIDAY_REST'},
              <String, Object?>{'date': '2026-10-02', 'kind': 'REGULAR_WORK'},
            ],
            from: DateTime.utc(2026, 10, 1),
            to: DateTime.utc(2026, 10, 4),
          ),
          (
            data: <Object?>[
              <String, Object?>{'date': '2026-10-01', 'kind': 'HOLIDAY_REST'},
              <String, Object?>{'date': '2026-10-01', 'kind': 'MAKEUP_WORK'},
            ],
            from: DateTime.utc(2026, 10, 1),
            to: DateTime.utc(2026, 10, 2),
          ),
          (
            data: <Object?>[
              <String, Object?>{'date': '2026-10-01', 'kind': 'HOLIDAY_REST'},
              <String, Object?>{'date': '2026-10-02', 'kind': 'MAKEUP_WORK'},
            ],
            from: DateTime.utc(2026, 10, 1),
            to: DateTime.utc(2026, 10, 2),
          ),
        ];
    for (final ({Object? data, DateTime from, DateTime to}) invalid in cases) {
      final harness = FieldApiTestHarness(
        (_) async => jsonResponse(invalid.data),
      );
      addTearDown(harness.dispose);
      final repository = HolidayCalendarApiRepository(
        await harness.build(),
        time: time,
      );
      await expectLater(
        repository.readRange(from: invalid.from, toExclusive: invalid.to),
        throwsA(isA<AppFailure>()),
      );
    }
  });

  test('接口失败原样抛给 store 层收敛，不伪造成空数组', () async {
    final harness = FieldApiTestHarness(
      (_) async => errorResponse(500, code: 'INTERNAL_ERROR', message: '读取失败'),
    );
    addTearDown(harness.dispose);
    final repository = HolidayCalendarApiRepository(
      await harness.build(),
      time: time,
    );
    await expectLater(
      repository.readRange(
        from: DateTime.utc(2026, 10, 1),
        toExclusive: DateTime.utc(2026, 10, 2),
      ),
      throwsA(isA<AppFailure>()),
    );
  });

  test('FieldDataSources.fromApi 生产装配注入真实 holiday store', () async {
    final harness = FieldApiTestHarness(
      (request) async => jsonResponse(<Object?>[
        <String, Object?>{'date': '2026-10-01', 'kind': 'HOLIDAY_REST'},
      ]),
    );
    addTearDown(harness.dispose);
    final sources = FieldDataSources.fromApi(await harness.build(), time: time);
    expect(sources.holidayCalendarStore, isNotNull);

    await sources.holidayCalendarStore!.ensureRange(
      DateTime.utc(2026, 10, 1),
      DateTime.utc(2026, 10, 2),
    );
    expect(harness.requests.single.url.path, '/api/holiday-calendar');
    expect(
      sources.holidayCalendarStore!.markFor(DateTime.utc(2026, 10, 1)),
      CalendarHolidayMark.rest,
    );
  });
}
