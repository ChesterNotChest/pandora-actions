import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/holiday/holiday_models.dart';
import 'package:pandora_actions/field/features/holiday/holiday_repository.dart';
import 'package:pandora_actions/field/features/holiday/holiday_store.dart';

import 'support.dart';

void main() {
  test('缓存到期后再次查看会重读未知日期并显示新公告', () async {
    final day = DateTime.utc(2027, 1, 1);
    var now = DateTime.utc(2026, 11, 1);
    final repository = FakeHolidayCalendarRepository(
      days: {day: holidayDay(day, HolidayCalendarKind.unknown)},
    );
    final store = HolidayCalendarStore(
      repository: repository,
      clock: () => now,
    );
    addTearDown(store.dispose);

    await store.ensureRange(day, day.add(const Duration(days: 1)));
    expect(store.markFor(day), isNull);
    repository.days[day] = holidayDay(day, HolidayCalendarKind.holidayRest);
    now = now.add(const Duration(minutes: 59));
    await store.ensureRange(day, day.add(const Duration(days: 1)));
    expect(repository.reads, hasLength(1));
    now = now.add(const Duration(minutes: 1));
    await store.ensureRange(day, day.add(const Duration(days: 1)));
    expect(repository.reads, hasLength(2));
    expect(store.markFor(day), CalendarHolidayMark.rest);
  });

  test('缓存到期重读失败保留旧标记，随后允许重试', () async {
    final day = DateTime.utc(2027, 1, 1);
    var now = DateTime.utc(2026, 11, 1);
    final repository = FakeHolidayCalendarRepository(
      days: {day: holidayDay(day, HolidayCalendarKind.holidayRest)},
    );
    final store = HolidayCalendarStore(
      repository: repository,
      clock: () => now,
    );
    addTearDown(store.dispose);

    await store.ensureRange(day, day.add(const Duration(days: 1)));
    now = now.add(const Duration(hours: 1));
    repository.failure = StateError('offline');
    await store.ensureRange(day, day.add(const Duration(days: 1)));
    expect(store.markFor(day), CalendarHolidayMark.rest);
    expect(store.lastFailure, isNotNull);
    repository.failure = null;
    repository.days[day] = holidayDay(day, HolidayCalendarKind.makeupWork);
    await store.ensureRange(day, day.add(const Duration(days: 1)));
    expect(store.markFor(day), CalendarHolidayMark.work);
    expect(repository.reads, hasLength(3));
  });

  test('到期后同范围并发查看共用重读并可刷新已知日期', () async {
    final day = DateTime.utc(2027, 1, 1);
    var now = DateTime.utc(2026, 11, 1);
    final repository = FakeHolidayCalendarRepository(
      days: {day: holidayDay(day, HolidayCalendarKind.regularWork)},
    );
    final store = HolidayCalendarStore(
      repository: repository,
      clock: () => now,
    );
    addTearDown(store.dispose);
    await store.ensureRange(day, day.add(const Duration(days: 1)));

    now = now.add(const Duration(hours: 1));
    repository.days[day] = holidayDay(day, HolidayCalendarKind.holidayRest);
    repository.gate = Completer<void>();
    final first = store.ensureRange(day, day.add(const Duration(days: 1)));
    final second = store.ensureRange(day, day.add(const Duration(days: 1)));
    expect(repository.reads, hasLength(2));
    repository.gate!.complete();
    await Future.wait([first, second]);
    expect(store.markFor(day), CalendarHolidayMark.rest);
  });

  test('只把公告休息/补班映射为休/班，普通周末与未知不标记', () async {
    final DateTime rest = DateTime.utc(2026, 10, 1);
    final DateTime makeup = DateTime.utc(2026, 10, 10);
    final DateTime weekend = DateTime.utc(2026, 10, 11);
    final DateTime regular = DateTime.utc(2026, 10, 12);
    final DateTime unknown = DateTime.utc(2026, 10, 13);
    final repository = FakeHolidayCalendarRepository(
      days: <DateTime, HolidayCalendarDay>{
        rest: holidayDay(rest, HolidayCalendarKind.holidayRest, name: '国庆节'),
        makeup: holidayDay(makeup, HolidayCalendarKind.makeupWork),
        weekend: holidayDay(weekend, HolidayCalendarKind.weekendRest),
        regular: holidayDay(regular, HolidayCalendarKind.regularWork),
        unknown: holidayDay(unknown, HolidayCalendarKind.unknown),
      },
    );
    final store = HolidayCalendarStore(repository: repository);
    addTearDown(store.dispose);

    await store.ensureRange(
      DateTime.utc(2026, 9, 28),
      DateTime.utc(2026, 11, 2),
    );

    expect(store.markFor(rest), CalendarHolidayMark.rest);
    expect(store.markFor(makeup), CalendarHolidayMark.work);
    expect(store.markFor(weekend), isNull);
    expect(store.markFor(regular), isNull);
    expect(store.markFor(unknown), isNull);
    expect(store.kindFor(unknown), HolidayCalendarKind.unknown);
    expect(store.markFor(DateTime.utc(2026, 10, 14)), isNull);
  });

  test('同一区间只读取一次；覆盖的子区间复用缓存；force 重新读取', () async {
    final repository = FakeHolidayCalendarRepository(
      days: <DateTime, HolidayCalendarDay>{
        DateTime.utc(2026, 10, 1): holidayDay(
          DateTime.utc(2026, 10, 1),
          HolidayCalendarKind.holidayRest,
        ),
      },
    );
    final store = HolidayCalendarStore(repository: repository);
    addTearDown(store.dispose);

    await store.ensureRange(
      DateTime.utc(2026, 10, 1),
      DateTime.utc(2026, 10, 8),
    );
    await store.ensureRange(
      DateTime.utc(2026, 10, 1),
      DateTime.utc(2026, 10, 8),
    );
    await store.ensureRange(
      DateTime.utc(2026, 10, 2),
      DateTime.utc(2026, 10, 5),
    );
    expect(repository.reads, hasLength(1));

    await store.ensureRange(
      DateTime.utc(2026, 10, 1),
      DateTime.utc(2026, 10, 8),
      force: true,
    );
    expect(repository.reads, hasLength(2));
  });

  test('旧区间迟到响应不覆盖同日期的新请求结果', () async {
    final List<Completer<List<HolidayCalendarDay>>> pending =
        <Completer<List<HolidayCalendarDay>>>[];
    final repository = FakeHolidayCalendarRepository(
      onRead: (DateTime from, DateTime toExclusive) {
        final Completer<List<HolidayCalendarDay>> completer =
            Completer<List<HolidayCalendarDay>>();
        pending.add(completer);
        return completer.future;
      },
    );
    final store = HolidayCalendarStore(repository: repository);
    addTearDown(store.dispose);

    final Future<void> older = store.ensureRange(
      DateTime.utc(2026, 10, 1),
      DateTime.utc(2026, 10, 11),
    );
    final Future<void> newer = store.ensureRange(
      DateTime.utc(2026, 10, 5),
      DateTime.utc(2026, 10, 16),
    );
    expect(pending, hasLength(2));

    final DateTime shared = DateTime.utc(2026, 10, 5);
    pending[1].complete(
      completeHolidayRange(
        from: DateTime.utc(2026, 10, 5),
        toExclusive: DateTime.utc(2026, 10, 16),
        overrides: <DateTime, HolidayCalendarDay>{
          shared: holidayDay(shared, HolidayCalendarKind.makeupWork),
        },
      ),
    );
    await newer;
    pending[0].complete(
      completeHolidayRange(
        from: DateTime.utc(2026, 10, 1),
        toExclusive: DateTime.utc(2026, 10, 11),
        overrides: <DateTime, HolidayCalendarDay>{
          shared: holidayDay(shared, HolidayCalendarKind.holidayRest),
          DateTime.utc(2026, 10, 1): holidayDay(
            DateTime.utc(2026, 10, 1),
            HolidayCalendarKind.holidayRest,
          ),
        },
      ),
    );
    await older;

    expect(store.markFor(shared), CalendarHolidayMark.work);
    expect(store.markFor(DateTime.utc(2026, 10, 1)), CalendarHolidayMark.rest);
  });

  test('缺日响应整份拒绝，不写入标记也不写入覆盖缓存', () async {
    final DateTime rest = DateTime.utc(2026, 10, 1);
    final repository = FakeHolidayCalendarRepository(
      response: <HolidayCalendarDay>[
        holidayDay(rest, HolidayCalendarKind.holidayRest),
      ],
    );
    final store = HolidayCalendarStore(repository: repository);
    addTearDown(store.dispose);

    await store.ensureRange(
      DateTime.utc(2026, 10, 1),
      DateTime.utc(2026, 10, 3),
    );
    expect(store.lastFailure, isA<HolidayCalendarDataException>());
    expect(store.markFor(rest), isNull);
    expect(repository.reads, hasLength(1));

    // 没有写入覆盖缓存，因此同一区间会再次请求；完整响应可正常生效。
    repository.response = completeHolidayRange(
      from: DateTime.utc(2026, 10, 1),
      toExclusive: DateTime.utc(2026, 10, 3),
      overrides: <DateTime, HolidayCalendarDay>{
        rest: holidayDay(rest, HolidayCalendarKind.holidayRest),
      },
    );
    await store.ensureRange(
      DateTime.utc(2026, 10, 1),
      DateTime.utc(2026, 10, 3),
    );
    expect(repository.reads, hasLength(2));
    expect(store.markFor(rest), CalendarHolidayMark.rest);
  });

  test('窗口外或重复日期响应整份拒绝，不写入覆盖缓存', () async {
    final DateTime rest = DateTime.utc(2026, 10, 1);
    for (final List<HolidayCalendarDay> invalid in <List<HolidayCalendarDay>>[
      <HolidayCalendarDay>[
        holidayDay(rest, HolidayCalendarKind.holidayRest),
        holidayDay(DateTime.utc(2026, 10, 2), HolidayCalendarKind.makeupWork),
      ],
      <HolidayCalendarDay>[
        holidayDay(rest, HolidayCalendarKind.holidayRest),
        holidayDay(rest, HolidayCalendarKind.makeupWork),
      ],
    ]) {
      final repository = FakeHolidayCalendarRepository(response: invalid);
      final store = HolidayCalendarStore(repository: repository);
      addTearDown(store.dispose);

      await store.ensureRange(
        DateTime.utc(2026, 10, 1),
        DateTime.utc(2026, 10, 2),
      );
      expect(store.lastFailure, isA<HolidayCalendarDataException>());
      expect(store.markFor(rest), isNull);
      expect(repository.reads, hasLength(1));

      repository.response = completeHolidayRange(
        from: DateTime.utc(2026, 10, 1),
        toExclusive: DateTime.utc(2026, 10, 2),
        overrides: <DateTime, HolidayCalendarDay>{
          rest: holidayDay(rest, HolidayCalendarKind.holidayRest),
        },
      );
      await store.ensureRange(
        DateTime.utc(2026, 10, 1),
        DateTime.utc(2026, 10, 2),
      );
      expect(repository.reads, hasLength(2));
      expect(store.markFor(rest), CalendarHolidayMark.rest);
    }
  });

  test('较新的无效响应不影响较旧完整响应生效', () async {
    final List<Completer<List<HolidayCalendarDay>>> pending =
        <Completer<List<HolidayCalendarDay>>>[];
    final repository = FakeHolidayCalendarRepository(
      onRead: (DateTime from, DateTime toExclusive) {
        final Completer<List<HolidayCalendarDay>> completer =
            Completer<List<HolidayCalendarDay>>();
        pending.add(completer);
        return completer.future;
      },
    );
    final store = HolidayCalendarStore(repository: repository);
    addTearDown(store.dispose);

    final DateTime from = DateTime.utc(2026, 10, 1);
    final DateTime to = DateTime.utc(2026, 10, 3);
    final Future<void> older = store.ensureRange(from, to);
    final Future<void> newer = store.ensureRange(from, to, force: true);
    expect(pending, hasLength(2));

    pending[1].complete(<HolidayCalendarDay>[
      holidayDay(from, HolidayCalendarKind.holidayRest),
    ]);
    await newer;
    expect(store.lastFailure, isA<HolidayCalendarDataException>());
    expect(store.markFor(from), isNull);

    pending[0].complete(
      completeHolidayRange(
        from: from,
        toExclusive: to,
        overrides: <DateTime, HolidayCalendarDay>{
          from: holidayDay(from, HolidayCalendarKind.holidayRest),
        },
      ),
    );
    await older;
    expect(store.markFor(from), CalendarHolidayMark.rest);
  });

  test('明确 UNKNOWN 会清掉同一日期的旧标记，不保留旧值', () async {
    final DateTime day = DateTime.utc(2026, 10, 1);
    final repository = FakeHolidayCalendarRepository(
      days: <DateTime, HolidayCalendarDay>{
        day: holidayDay(day, HolidayCalendarKind.holidayRest),
      },
    );
    final store = HolidayCalendarStore(repository: repository);
    addTearDown(store.dispose);

    await store.ensureRange(
      DateTime.utc(2026, 10, 1),
      DateTime.utc(2026, 10, 2),
    );
    expect(store.markFor(day), CalendarHolidayMark.rest);

    repository.days = <DateTime, HolidayCalendarDay>{
      day: holidayDay(day, HolidayCalendarKind.unknown),
    };
    await store.ensureRange(
      DateTime.utc(2026, 10, 1),
      DateTime.utc(2026, 10, 2),
      force: true,
    );
    expect(store.markFor(day), isNull);
    expect(store.kindFor(day), HolidayCalendarKind.unknown);
  });

  test('读取失败保留已确认标记并记录失败，不显示新猜测', () async {
    final DateTime rest = DateTime.utc(2026, 10, 1);
    final repository = FakeHolidayCalendarRepository(
      days: <DateTime, HolidayCalendarDay>{
        rest: holidayDay(rest, HolidayCalendarKind.holidayRest),
      },
    );
    final store = HolidayCalendarStore(repository: repository);
    addTearDown(store.dispose);

    await store.ensureRange(
      DateTime.utc(2026, 10, 1),
      DateTime.utc(2026, 10, 2),
    );
    repository.failure = StateError('offline');
    await store.ensureRange(
      DateTime.utc(2026, 10, 1),
      DateTime.utc(2026, 10, 2),
      force: true,
    );

    expect(store.lastFailure, isA<StateError>());
    expect(store.markFor(rest), CalendarHolidayMark.rest);
    expect(store.markFor(DateTime.utc(2026, 10, 2)), isNull);
  });

  test('非 UTC 日期按年月日归一，不因本地时区偏移', () async {
    final repository = FakeHolidayCalendarRepository(
      days: <DateTime, HolidayCalendarDay>{
        DateTime.utc(2026, 10, 1): holidayDay(
          DateTime.utc(2026, 10, 1),
          HolidayCalendarKind.holidayRest,
        ),
      },
    );
    final store = HolidayCalendarStore(repository: repository);
    addTearDown(store.dispose);

    await store.ensureRange(
      DateTime(2026, 10, 1, 23, 30),
      DateTime(2026, 10, 2, 1),
    );

    expect(repository.reads.single.from, DateTime.utc(2026, 10, 1));
    expect(repository.reads.single.toExclusive, DateTime.utc(2026, 10, 2));
    expect(
      store.kindFor(DateTime(2026, 10, 1, 12)),
      HolidayCalendarKind.holidayRest,
    );
  });
}
