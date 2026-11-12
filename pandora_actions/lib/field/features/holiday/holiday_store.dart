import 'package:flutter/foundation.dart';

import 'holiday_models.dart';
import 'holiday_repository.dart';

/// 四处月历共享的公共节假日缓存与查询协调器。
///
/// 页面只调用 [ensureRange]，再通过 [markFor] 读取当前日期标记。Store 负责：
/// * 左闭右开区间归一与合并，避免连续滚动时重复请求同一段；
/// * 只有完整、唯一且全部落在窗口内的响应才写入覆盖缓存；
/// * 旧区间请求迟到时，不覆盖同一日期上更新的成功结果；无效请求不占用日期；
/// * 读取失败时保留已确认的旧值，缺失/未知日期仍返回 null（无标记）；
/// * 不把 `WEEKEND_REST`/`REGULAR_WORK`/`UNKNOWN` 映射成「休／班」。
///
/// 周末颜色不在这里计算；调用方始终按 `day.weekday` 决定，与节假日 kind 无关。
class HolidayCalendarStore extends ChangeNotifier {
  HolidayCalendarStore({required this.repository, DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final HolidayCalendarRepository repository;
  final DateTime Function() _clock;
  static const Duration cacheLifetime = Duration(hours: 1);

  final Map<DateTime, HolidayCalendarDay> _days =
      <DateTime, HolidayCalendarDay>{};

  /// 每个日期最近一次请求的序号；用于丢弃迟到旧响应。
  final Map<DateTime, int> _dateSerial = <DateTime, int>{};

  /// 完整响应的覆盖区间及过期时刻；过期后保留旧值但下次查看时重读。
  final List<({DateTime start, DateTime end, DateTime expiresAt})> _covered =
      <({DateTime start, DateTime end, DateTime expiresAt})>[];

  final Map<String, Future<void>> _inflight = <String, Future<void>>{};

  int _serial = 0;
  bool _disposed = false;
  Object? _lastFailure;

  /// 最近一次失败，仅用于测试/诊断；UI 不展示它，也不因此清空旧标记。
  Object? get lastFailure => _lastFailure;

  /// 某日期应显示的「休／班」；普通日、普通周末、未知与未读取均为 null。
  CalendarHolidayMark? markFor(DateTime day) => _days[_dateOnly(day)]?.mark;

  /// 某日期的完整分类；未读取/未知日期返回 [HolidayCalendarKind.unknown]。
  HolidayCalendarKind kindFor(DateTime day) =>
      _days[_dateOnly(day)]?.kind ?? HolidayCalendarKind.unknown;

  /// 某日期的缓存记录；未读取/未知日期返回 null。
  HolidayCalendarDay? statusFor(DateTime day) => _days[_dateOnly(day)];

  /// 确保 `[from, toExclusive)` 已请求。
  ///
  /// 默认在已覆盖或同一区间在途时直接复用；[force] 用于用户主动刷新。
  /// 任何读取错误都在内部消化，页面不会因节假日接口失败而中断。
  Future<void> ensureRange(
    DateTime from,
    DateTime toExclusive, {
    bool force = false,
  }) {
    if (_disposed) return Future<void>.value();
    final DateTime start = _dateOnly(from);
    final DateTime end = _dateOnly(toExclusive);
    if (!end.isAfter(start)) return Future<void>.value();

    _covered.removeWhere((range) => !_clock().isBefore(range.expiresAt));
    final String key = _rangeKey(start, end);
    if (!force) {
      if (_isCovered(start, end)) return Future<void>.value();
      final Future<void>? pending = _inflight[key];
      if (pending != null) return pending;
    }

    final int serial = ++_serial;
    final Future<void> request = _load(start: start, end: end, serial: serial);
    _inflight[key] = request;
    request.whenComplete(() {
      if (identical(_inflight[key], request)) _inflight.remove(key);
    });
    return request;
  }

  Future<void> _load({
    required DateTime start,
    required DateTime end,
    required int serial,
  }) async {
    try {
      final List<HolidayCalendarDay> loaded = await repository.readRange(
        from: start,
        toExclusive: end,
      );
      if (_disposed) return;
      // 先整体校验，再写入；缺日、重复或窗口外日期都拒绝整份响应，
      // 不把部分数据标成完整缓存。
      final List<HolidayCalendarDay> validated = validateHolidayCalendarRange(
        from: start,
        toExclusive: end,
        days: loaded,
      );
      bool changed = false;
      for (final HolidayCalendarDay raw in validated) {
        final DateTime date = raw.date;
        // 只有已经成功写入的更新请求才拥有日期；失败的旧/新请求都不能
        // 阻止另一份完整响应生效。较新的成功响应仍不得被较旧响应覆盖。
        final int? appliedSerial = _dateSerial[date];
        if (appliedSerial != null && appliedSerial > serial) continue;
        final HolidayCalendarDay day = HolidayCalendarDay(
          date: date,
          kind: raw.kind,
          name: raw.name,
        );
        _dateSerial[date] = serial;
        if (_days[date] != day) {
          _days[date] = day;
          changed = true;
        }
      }
      _covered.add((
        start: start,
        end: end,
        expiresAt: _clock().add(cacheLifetime),
      ));
      _lastFailure = null;
      if (changed) notifyListeners();
    } on Object catch (error) {
      // 失败只影响尚未确认的日期；旧标记保留，页面其他数据不受影响。
      _lastFailure = error;
    }
  }

  bool _isCovered(DateTime start, DateTime end) {
    for (final range in _covered) {
      if (!range.start.isAfter(start) && !range.end.isBefore(end)) return true;
    }
    return false;
  }

  static String _rangeKey(DateTime start, DateTime end) =>
      '${start.millisecondsSinceEpoch}:${end.millisecondsSinceEpoch}';

  static DateTime _dateOnly(DateTime value) =>
      DateTime.utc(value.year, value.month, value.day);

  @override
  void dispose() {
    _disposed = true;
    _inflight.clear();
    super.dispose();
  }
}
