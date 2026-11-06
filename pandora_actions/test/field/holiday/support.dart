import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/holiday/holiday_models.dart';
import 'package:pandora_actions/field/features/holiday/holiday_repository.dart';
import 'package:pandora_actions/field/features/holiday/holiday_store.dart';

HolidayCalendarDay holidayDay(
  DateTime date,
  HolidayCalendarKind kind, {
  String? name,
}) => HolidayCalendarDay(date: date, kind: kind, name: name);

HolidayCalendarKind ordinaryKind(DateTime date) =>
    date.weekday == DateTime.saturday || date.weekday == DateTime.sunday
    ? HolidayCalendarKind.weekendRest
    : HolidayCalendarKind.regularWork;

DateTime _dateOnly(DateTime value) =>
    DateTime.utc(value.year, value.month, value.day);

DateTime _addDay(DateTime value) =>
    DateTime.utc(value.year, value.month, value.day + 1);

/// 生成 `[from, toExclusive)` 的完整日序列，模拟真实接口逐日返回。
List<HolidayCalendarDay> completeHolidayRange({
  required DateTime from,
  required DateTime toExclusive,
  Map<DateTime, HolidayCalendarDay> overrides =
      const <DateTime, HolidayCalendarDay>{},
}) {
  final Map<DateTime, HolidayCalendarDay> normalized =
      <DateTime, HolidayCalendarDay>{
        for (final MapEntry<DateTime, HolidayCalendarDay> entry
            in overrides.entries)
          _dateOnly(entry.key): entry.value,
      };
  final List<HolidayCalendarDay> result = <HolidayCalendarDay>[];
  for (
    DateTime day = _dateOnly(from);
    day.isBefore(_dateOnly(toExclusive));
    day = _addDay(day)
  ) {
    result.add(
      normalized[day] ?? HolidayCalendarDay(date: day, kind: ordinaryKind(day)),
    );
  }
  return result;
}

/// 确定性节假日读取替身；只存在于测试。
///
/// 默认像真实接口一样返回完整区间：未显式列出的日期补普通工作日/周末。
/// 测试无效响应时用 [response] 或 [onRead] 返回缺日、重复或窗口外数据。
class FakeHolidayCalendarRepository implements HolidayCalendarRepository {
  FakeHolidayCalendarRepository({
    Map<DateTime, HolidayCalendarDay>? days,
    this.failure,
    this.onRead,
    this.response,
  }) : days = days ?? <DateTime, HolidayCalendarDay>{};

  Map<DateTime, HolidayCalendarDay> days;
  Object? failure;
  Future<List<HolidayCalendarDay>> Function(
    DateTime from,
    DateTime toExclusive,
  )?
  onRead;

  /// 非 null 时原样返回，用于构造无效响应。
  List<HolidayCalendarDay>? response;

  final List<({DateTime from, DateTime toExclusive})> reads =
      <({DateTime from, DateTime toExclusive})>[];
  Completer<void>? gate;

  @override
  Future<List<HolidayCalendarDay>> readRange({
    required DateTime from,
    required DateTime toExclusive,
  }) async {
    reads.add((from: from, toExclusive: toExclusive));
    final Completer<void>? pending = gate;
    if (pending != null) await pending.future;
    if (onRead != null) return onRead!(from, toExclusive);
    final Object? error = failure;
    if (error != null) throw error;
    final List<HolidayCalendarDay>? override = response;
    if (override != null) return override;
    return completeHolidayRange(
      from: from,
      toExclusive: toExclusive,
      overrides: days,
    );
  }
}

HolidayCalendarStore holidayStore(FakeHolidayCalendarRepository repository) =>
    HolidayCalendarStore(repository: repository);

/// 生成某月全部普通日，便于断言“普通周末无休”。
List<HolidayCalendarDay> ordinaryMonth(int year, int month) =>
    completeHolidayRange(
      from: DateTime.utc(year, month),
      toExclusive: DateTime.utc(year, month + 1),
    );

/// 在测试中读取日期文字颜色（不依赖主题实现细节）。
Color? textColorOf(WidgetTester tester, Finder dateText) =>
    tester.widget<Text>(dateText).style?.color;
