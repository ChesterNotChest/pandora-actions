import 'package:pandora_actions/core/api/generated/openapi.swagger.dart' as gen;
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/time/business_time.dart';

import '../../../api/field_api.dart';
import '../../../api/field_api_mapping.dart';
import '../holiday_models.dart';
import '../holiday_repository.dart';

/// 公共节假日日历的真实读取适配器。
///
/// 端点：
/// `GET /api/holiday-calendar?from=YYYY-MM-DD&to=YYYY-MM-DD`，左闭右开。
/// 生成客户端已包含 `holidayCalendarRange` operation；本文件只使用生成的
/// `apiHolidayCalendarGet`，不手写路径、查询参数或响应 DTO。Bearer、统一
/// `ApiResponse` 拆包、超时/失败分类与会话失效仍只由共享 `BackendApi` 承担。
///
/// 响应是 `List<HolidayCalendarDayView>`（`data` 直接为数组）。适配器逐项读取
/// `date`/`kind`/`name`，再交给 [validateHolidayCalendarRange] 校验完整性与
/// 唯一性：缺日、重复、窗口外日期都拒绝整份响应，绝不静默过滤成“没有节假日”。
/// 未知 kind 或缺失 kind 仍作为合法的 `UNKNOWN` 日返回，对应日期不显示标记。
class HolidayCalendarApiRepository implements HolidayCalendarRepository {
  HolidayCalendarApiRepository(this.api, {BusinessTime? time})
    : time = time ?? BusinessTime.fromEnvironment();

  final FieldApi api;
  final BusinessTime time;

  @override
  Future<List<HolidayCalendarDay>> readRange({
    required DateTime from,
    required DateTime toExclusive,
  }) async {
    final DateTime start = _dateOnly(from);
    final DateTime end = _dateOnly(toExclusive);
    if (!end.isAfter(start)) {
      throw ArgumentError.value(
        toExclusive,
        'toExclusive',
        '节假日日历查询必须使用左闭右开且非空的日期区间',
      );
    }
    final Object? raw = await api.invoke(
      (client, authorization) => client.apiHolidayCalendarGet(
        authorization: authorization,
        from: time.dateToApi(start),
        to: time.dateToApi(end),
      ),
    );
    final List<gen.HolidayCalendarDayView> items =
        FieldApiMapping.decodeList<gen.HolidayCalendarDayView>(
          raw,
          gen.HolidayCalendarDayView.fromJson,
          'holiday-calendar',
        );

    final List<HolidayCalendarDay> rawDays = <HolidayCalendarDay>[];
    for (final gen.HolidayCalendarDayView item in items) {
      rawDays.add(
        HolidayCalendarDay(
          date: _dateOnly(item.date),
          kind: HolidayCalendarKind.fromWire(item.kind.value),
          name: FieldApiMapping.cleanText(item.name),
        ),
      );
    }

    try {
      return validateHolidayCalendarRange(
        from: start,
        toExclusive: end,
        days: rawDays,
      );
    } on HolidayCalendarDataException catch (error) {
      throw AppFailure.malformedResponse(
        developerDetail: '节假日日历响应无效：${error.message}',
      );
    }
  }

  static DateTime _dateOnly(DateTime value) =>
      DateTime.utc(value.year, value.month, value.day);
}
