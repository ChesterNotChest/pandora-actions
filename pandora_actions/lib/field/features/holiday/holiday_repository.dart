/// 员工端公共节假日日历的读取端口。
///
/// 页面只依赖这个端口：生产装配注入真实 API 适配器，测试注入确定性替身。
/// 没有真实数据源时必须显式失败，不得返回空列表冒充“今天没有节假日”；页面
/// 对该失败只表现为“无标记”，不阻塞任务、日志、人员与私人事项。
library;

import 'holiday_models.dart';

/// 公共日历响应不满足“完整、唯一、窗口内”的领域合同。
class HolidayCalendarDataException implements Exception {
  const HolidayCalendarDataException(this.message);

  final String message;

  @override
  String toString() => 'HolidayCalendarDataException: $message';
}

/// 校验并归一一份公共日历区间结果。
///
/// 真实接口按日返回**完整**区间：每一个请求日期必须恰好出现一次，不能缺日、
/// 不能重复，也不能带请求窗口外的日期。任何一条不满足都拒绝整份响应，绝不
/// 只保留“看起来有效”的条目；调用方因此不会把部分响应标成完整缓存。
///
/// 返回值按日期升序、日期归一为 UTC 年月日，可直接写入 store。
List<HolidayCalendarDay> validateHolidayCalendarRange({
  required DateTime from,
  required DateTime toExclusive,
  required List<HolidayCalendarDay> days,
}) {
  final DateTime start = _dateOnly(from);
  final DateTime end = _dateOnly(toExclusive);
  if (!end.isAfter(start)) {
    throw const HolidayCalendarDataException('日期区间必须非空且左闭右开。');
  }

  final Map<DateTime, HolidayCalendarDay> byDate =
      <DateTime, HolidayCalendarDay>{};
  for (final HolidayCalendarDay day in days) {
    final DateTime date = _dateOnly(day.date);
    if (date.isBefore(start) || !date.isBefore(end)) {
      throw HolidayCalendarDataException('响应包含窗口外日期：${_isoDate(date)}。');
    }
    if (byDate.containsKey(date)) {
      throw HolidayCalendarDataException('响应包含重复日期：${_isoDate(date)}。');
    }
    byDate[date] = HolidayCalendarDay(
      date: date,
      kind: day.kind,
      name: day.name,
    );
  }

  final int expectedDays = end.difference(start).inDays;
  if (byDate.length != expectedDays) {
    DateTime? missing;
    for (DateTime date = start; date.isBefore(end); date = _addDay(date)) {
      if (!byDate.containsKey(date)) {
        missing = date;
        break;
      }
    }
    throw HolidayCalendarDataException(
      '响应日期不完整：期望 $expectedDays 天，实际 ${byDate.length} 天'
      '${missing == null ? '' : '，缺少 ${_isoDate(missing)}'}。',
    );
  }

  final List<HolidayCalendarDay> sorted = byDate.values.toList()
    ..sort(
      (HolidayCalendarDay a, HolidayCalendarDay b) => a.date.compareTo(b.date),
    );
  return List<HolidayCalendarDay>.unmodifiable(sorted);
}

DateTime _dateOnly(DateTime value) =>
    DateTime.utc(value.year, value.month, value.day);

DateTime _addDay(DateTime value) =>
    DateTime.utc(value.year, value.month, value.day + 1);

String _isoDate(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

/// 公共节假日日历读取端口。
///
/// 参数使用**左闭右开**区间 `[from, toExclusive)`，与后端
/// `GET /api/holiday-calendar` 的 `from`/`to` 参数一致。实现必须保证：
/// * 返回日期覆盖区间内**每一天且恰好一次**；缺失、重复或窗口外日期按无效
///   响应处理，调用方会拒绝整份结果；
/// * 返回日期均为业务日（只取年月日），不因本地时区偏移；
/// * 未知、无覆盖、请求失败不得返回 `HOLIDAY_REST`/`MAKEUP_WORK` 猜测值；
/// * 返回项可乱序，调用方按日期归一；解析不了的响应应显式失败，而不是静默
///   过滤成“没有标记”。
abstract interface class HolidayCalendarRepository {
  Future<List<HolidayCalendarDay>> readRange({
    required DateTime from,
    required DateTime toExclusive,
  });
}

/// 真实适配器不可用时的显式失败端口。
///
/// 这不是生产回退路径：生产装配必须注入真实适配器；仅独立 Widget 测试或
/// 未配置运行时的页面会得到该实现。
class UnavailableHolidayCalendarRepository
    implements HolidayCalendarRepository {
  const UnavailableHolidayCalendarRepository();

  @override
  Future<List<HolidayCalendarDay>> readRange({
    required DateTime from,
    required DateTime toExclusive,
  }) async {
    throw StateError('公共节假日日历数据源尚未接入。');
  }
}
