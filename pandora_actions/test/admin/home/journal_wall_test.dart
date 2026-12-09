import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/home/admin_home_models.dart';
import 'package:pandora_actions/admin/features/home/journal_wall.dart';

/// 12 周窗口：2026-06-10（周三）至 2026-09-01（周二），共 84 天。
final DateTime _windowStart = DateTime.utc(2026, 6, 10);
final DateTime _windowEnd = DateTime.utc(2026, 9, 1);

JournalWallData _dataWith(
  List<JournalDayCount> days, {
  DateTime? from,
  DateTime? to,
}) {
  return JournalWallData.fromRead(
    requestedStart: _windowStart,
    requestedEnd: _windowEnd,
    read: JournalWallRead(
      from: from ?? _windowStart,
      to: to ?? _windowEnd,
      days: days,
    ),
  );
}

void main() {
  group('按周对齐的网格', () {
    test('八个月窗口的未来日期仅是占位，不计入数据', () {
      final start = DateTime.utc(2026, 2, 1);
      final today = DateTime.utc(2026, 9, 1);
      final data = JournalWallData.fromRead(
        requestedStart: start,
        requestedEnd: today,
        read: JournalWallRead(
          from: start,
          to: today,
          days: [JournalDayCount(businessDate: today, count: 3)],
        ),
      );
      final cells = data.weeks.expand((week) => week.cells).toList();
      expect(cells.where((cell) => cell.isData), hasLength(213));
      expect(data.days.last.businessDate, today);
      expect(data.maxCount, 3);
      final future = cells.where((cell) => cell.date.isAfter(today));
      expect(future, isNotEmpty);
      expect(future.every((cell) => !cell.isData && cell.count == 0), isTrue);
    });

    test('一格一个业务日期，列按周一起算，窗口外只留空位', () {
      final JournalWallData data = _dataWith(<JournalDayCount>[]);

      expect(data.dayCount, 84);
      expect(data.weeks, hasLength(13));
      expect(data.weeks.first.monday, DateTime.utc(2026, 6, 8));
      expect(data.weeks.last.cells.last.date, DateTime.utc(2026, 9, 6));

      int dataCells = 0;
      int placeholders = 0;
      for (final JournalWallWeek week in data.weeks) {
        expect(week.cells, hasLength(7));
        for (final JournalWallCell cell in week.cells) {
          if (cell.isData) {
            dataCells++;
          } else {
            placeholders++;
            expect(cell.count, 0);
          }
        }
      }
      expect(dataCells, 84);
      expect(placeholders, 7);
    });

    test('窗口内每一天都在网格里，未返回的日期按真实 0 条补齐', () {
      final JournalWallData data = _dataWith(<JournalDayCount>[
        JournalDayCount(businessDate: DateTime.utc(2026, 8, 20), count: 2),
      ]);

      expect(data.days, hasLength(84));
      expect(data.days.first.businessDate, _windowStart);
      expect(data.days.last.businessDate, _windowEnd);
      expect(data.countOn(DateTime.utc(2026, 8, 20)), 2);
      expect(data.countOn(DateTime.utc(2026, 8, 21)), 0);
      expect(data.maxCount, 2);
      expect(data.hasCoverageGap, isFalse);
    });

    test('同一业务日期只出现一次（同一人同日改写不重复计数）', () {
      final JournalWallData data = _dataWith(<JournalDayCount>[
        JournalDayCount(businessDate: DateTime.utc(2026, 9, 1), count: 3),
      ]);

      int occurrences = 0;
      for (final JournalDayCount day in data.days) {
        if (day.businessDate == DateTime.utc(2026, 9, 1)) {
          occurrences++;
        }
      }
      expect(occurrences, 1);
      expect(data.countOn(DateTime.utc(2026, 9, 1)), 3);
    });
  });

  group('服务端声明覆盖范围', () {
    test('覆盖更窄时只显示交集，未覆盖日期不显示为 0', () {
      final JournalWallData data = _dataWith(
        <JournalDayCount>[
          JournalDayCount(businessDate: DateTime.utc(2026, 8, 1), count: 4),
        ],
        from: DateTime.utc(2026, 8, 1),
        to: DateTime.utc(2026, 9, 1),
      );

      expect(data.displayStart, DateTime.utc(2026, 8, 1));
      expect(data.displayEnd, DateTime.utc(2026, 9, 1));
      expect(data.hasCoverageGap, isTrue);
      expect(data.dayCount, 32);
      expect(data.countOn(DateTime.utc(2026, 8, 1)), 4);
      expect(data.countOn(DateTime.utc(2026, 8, 2)), 0);
      expect(data.countOn(DateTime.utc(2026, 7, 20)), isNull);
    });

    test('覆盖更宽时显示请求窗口，不把额外日期算进窗口', () {
      final JournalWallData data = _dataWith(
        <JournalDayCount>[
          JournalDayCount(businessDate: DateTime.utc(2026, 7, 1), count: 9),
        ],
        from: DateTime.utc(2026, 1, 1),
        to: DateTime.utc(2026, 12, 31),
      );

      expect(data.displayStart, _windowStart);
      expect(data.displayEnd, _windowEnd);
      expect(data.hasCoverageGap, isFalse);
      expect(data.dayCount, 84);
      expect(data.countOn(DateTime.utc(2026, 7, 1)), 9);
    });

    test('没有交集时按读数不可信抛出，不猜也不补 0', () {
      expect(
        () => _dataWith(
          <JournalDayCount>[],
          from: DateTime.utc(2025, 1, 1),
          to: DateTime.utc(2025, 12, 31),
        ),
        throwsA(isA<JournalWallReadException>()),
      );
    });
  });

  group('读数不可信', () {
    test('同一业务日期多个值：抛异常而不是求和', () {
      expect(
        () => _dataWith(<JournalDayCount>[
          JournalDayCount(businessDate: DateTime.utc(2026, 9, 1), count: 1),
          JournalDayCount(businessDate: DateTime.utc(2026, 9, 1), count: 1),
        ]),
        throwsA(
          isA<JournalWallReadException>().having(
            (JournalWallReadException e) => e.message,
            'message',
            contains('多个值'),
          ),
        ),
      );
    });

    test('负数条数抛出', () {
      expect(
        () => _dataWith(<JournalDayCount>[
          JournalDayCount(businessDate: DateTime.utc(2026, 9, 1), count: -1),
        ]),
        throwsA(isA<JournalWallReadException>()),
      );
    });

    test('条数日期超出服务端声明范围抛出', () {
      expect(
        () => _dataWith(
          <JournalDayCount>[
            JournalDayCount(businessDate: DateTime.utc(2026, 7, 31), count: 1),
          ],
          from: DateTime.utc(2026, 8, 1),
          to: DateTime.utc(2026, 9, 1),
        ),
        throwsA(isA<JournalWallReadException>()),
      );
    });

    test('声明范围倒置抛出', () {
      expect(
        () => _dataWith(
          <JournalDayCount>[],
          from: DateTime.utc(2026, 9, 1),
          to: DateTime.utc(2026, 8, 1),
        ),
        throwsA(isA<JournalWallReadException>()),
      );
    });

    test('请求窗口倒置抛出', () {
      expect(
        () => JournalWallData.fromRead(
          requestedStart: DateTime.utc(2026, 9, 1),
          requestedEnd: DateTime.utc(2026, 6, 10),
          read: JournalWallRead(
            from: DateTime.utc(2026, 6, 10),
            to: DateTime.utc(2026, 9, 1),
            days: const <JournalDayCount>[],
          ),
        ),
        throwsA(isA<JournalWallReadException>()),
      );
    });
  });

  group('深浅标尺', () {
    test('0 条为空白格；只有真实条数决定深浅且严格单调', () {
      const JournalWallScale scale = JournalWallScale(5);

      expect(scale.shadeFor(0), 0);
      expect(scale.isEmptyWindow, isFalse);
      double previous = 0;
      for (int count = 1; count <= 5; count++) {
        final double shade = scale.shadeFor(count);
        expect(shade, greaterThan(previous));
        expect(shade, greaterThan(0));
        expect(shade, lessThanOrEqualTo(1));
        previous = shade;
      }
      expect(scale.shadeFor(5), 1);
      expect(scale.shadeFor(99), 1, reason: '超过窗口最大值仍为最深，不新增等级名');
    });

    test('两个不同条数一定得到不同深浅', () {
      const JournalWallScale scale = JournalWallScale(9);
      final Set<double> shades = <double>{
        for (int count = 1; count <= 9; count++) scale.shadeFor(count),
      };
      expect(shades, hasLength(9));
    });

    test('窗口内没有日志时标尺为空窗口，所有格为空白', () {
      const JournalWallScale scale = JournalWallScale(0);
      expect(scale.isEmptyWindow, isTrue);
      expect(scale.shadeFor(0), 0);
      expect(scale.shadeFor(3), 0);
    });

    test('最大值为 1 时唯一有日志的一天最深', () {
      const JournalWallScale scale = JournalWallScale(1);
      expect(scale.shadeFor(1), 1);
    });
  });
}
