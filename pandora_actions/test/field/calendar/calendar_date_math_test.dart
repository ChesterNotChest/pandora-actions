import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/calendar/calendar_date_math.dart';

void main() {
  group('整月七列网格', () {
    test('2026-09：从 8 月最后一周的周一开始，到 10 月第一周的周日结束', () {
      final CalendarMonthGrid grid = CalendarDateMath.monthGrid(
        DateTime.utc(2026, 9),
      );

      expect(grid.month, DateTime.utc(2026, 9));
      expect(grid.days.length % CalendarDateMath.daysPerWeek, 0);
      expect(grid.days.first, DateTime.utc(2026, 8, 31));
      expect(grid.days.first.weekday, DateTime.monday);
      expect(grid.days.last, DateTime.utc(2026, 10, 4));
      expect(grid.days.last.weekday, DateTime.sunday);
      expect(grid.weekCount, 5);
      expect(grid.days.length, 35);

      // 网格里相邻月份的日期格位置固定（它们也在网格里）。
      expect(grid.cells.first.inMonth, isFalse);
      expect(grid.cells.last.inMonth, isFalse);
      expect(
        grid.cells.where((CalendarMonthCell cell) => cell.inMonth).length,
        30,
      );
      expect(grid.contains(DateTime.utc(2026, 9, 15)), isTrue);
      expect(grid.contains(DateTime.utc(2026, 9, 1)), isTrue);
      expect(grid.contains(DateTime.utc(2026, 10, 5)), isFalse);
    });

    test('2026-02：跨月边界仍为整周，2 月 28 天', () {
      final CalendarMonthGrid grid = CalendarDateMath.monthGrid(
        DateTime.utc(2026, 2),
      );

      expect(grid.days.first, DateTime.utc(2026, 1, 26));
      expect(grid.days.first.weekday, DateTime.monday);
      expect(grid.days.last, DateTime.utc(2026, 3, 1));
      expect(grid.days.last.weekday, DateTime.sunday);
      expect(
        grid.cells.where((CalendarMonthCell cell) => cell.inMonth).length,
        28,
      );
    });

    test('2026-08：需要六周时也完整铺开，不截断', () {
      final CalendarMonthGrid grid = CalendarDateMath.monthGrid(
        DateTime.utc(2026, 8),
      );

      expect(grid.weekCount, 6);
      expect(grid.days.length, 42);
      expect(grid.days.first, DateTime.utc(2026, 7, 27));
      expect(grid.days.last, DateTime.utc(2026, 9, 6));
      expect(
        grid.cells.where((CalendarMonthCell cell) => cell.inMonth).length,
        31,
      );
    });

    test('网格每一天都是连续的七个自然日一行', () {
      final CalendarMonthGrid grid = CalendarDateMath.monthGrid(
        DateTime.utc(2026, 9),
      );
      for (int i = 1; i < grid.days.length; i++) {
        expect(
          grid.days[i].difference(grid.days[i - 1]).inDays,
          1,
          reason: '第 $i 天必须紧接前一天',
        );
      }
    });
  });

  group('周范围', () {
    test('以周一为首日、周日为末日', () {
      final List<DateTime> days = CalendarDateMath.weekDays(
        DateTime.utc(2026, 9, 3),
      );

      expect(days.first, DateTime.utc(2026, 8, 31));
      expect(days.first.weekday, DateTime.monday);
      expect(days.last, DateTime.utc(2026, 9, 6));
      expect(days.last.weekday, DateTime.sunday);
      expect(days.length, 7);
    });

    test('跨年的一周仍是连续七天，不截断于年末', () {
      final List<DateTime> days = CalendarDateMath.weekDays(
        DateTime.utc(2026, 12, 31),
      );

      expect(days.first, DateTime.utc(2026, 12, 28));
      expect(days.last, DateTime.utc(2027, 1, 3));
      expect(days.length, 7);
      for (int i = 1; i < days.length; i++) {
        expect(days[i].difference(days[i - 1]).inDays, 1);
      }
    });
  });

  group('日期与月份计算', () {
    test('月份加减跨年正确（含负数）', () {
      expect(
        CalendarDateMath.addMonths(DateTime.utc(2026, 12), 1),
        DateTime.utc(2027),
      );
      expect(
        CalendarDateMath.addMonths(DateTime.utc(2026, 1), -1),
        DateTime.utc(2025, 12),
      );
      expect(
        CalendarDateMath.addMonths(DateTime.utc(2026, 3), -5),
        DateTime.utc(2025, 10),
      );
      expect(
        CalendarDateMath.addMonths(DateTime.utc(2026, 9), 12),
        DateTime.utc(2027, 9),
      );
    });

    test('每月天数与月末（含闰年）', () {
      expect(CalendarDateMath.daysInMonth(2027, 2), 28);
      expect(CalendarDateMath.daysInMonth(2028, 2), 29);
      expect(CalendarDateMath.daysInMonth(2026, 4), 30);
      expect(CalendarDateMath.daysInMonth(2026, 12), 31);
      expect(
        CalendarDateMath.lastDayOfMonth(DateTime.utc(2026, 9)),
        DateTime.utc(2026, 9, 30),
      );
    });

    test('同月与同日判断只比较日期粒度', () {
      expect(
        CalendarDateMath.isSameMonth(
          DateTime.utc(2026, 9, 1, 8),
          DateTime.utc(2026, 9, 30, 23, 59),
        ),
        isTrue,
      );
      expect(
        CalendarDateMath.isSameMonth(
          DateTime.utc(2026, 9),
          DateTime.utc(2026, 10),
        ),
        isFalse,
      );
      expect(
        CalendarDateMath.isSameDay(
          DateTime.utc(2026, 9, 9, 0, 1),
          DateTime.utc(2026, 9, 9, 23, 59),
        ),
        isTrue,
      );
      expect(
        CalendarDateMath.isSameDay(
          DateTime.utc(2026, 9, 9),
          DateTime.utc(2026, 9, 10),
        ),
        isFalse,
      );
    });

    test('日期加减按年月日构造，跨月连续', () {
      expect(
        CalendarDateMath.addDays(DateTime.utc(2026, 9, 30), 1),
        DateTime.utc(2026, 10, 1),
      );
      expect(
        CalendarDateMath.addDays(DateTime.utc(2027, 1, 1), -1),
        DateTime.utc(2026, 12, 31),
      );
    });
  });
}
