import 'daily_plan_models.dart';

/// 每日事项读写端口。
///
/// 读取返回调用者可见范围内的完整数组；开始时刻是 UTC 瞬时，范围左闭右开。
/// 写入接口只接收内容与开始时刻，不接受 owner、分页或审计字段。
abstract interface class DailyPlansRepository {
  Future<List<DailyPlan>> readRange({
    required DateTime start,
    required DateTime end,
  });

  Future<DailyPlan> create({
    required String content,
    required DateTime startInstant,
  });

  Future<DailyPlan> update(int id, {String? content, DateTime? startInstant});

  Future<void> delete(int id);
}

/// 真实适配器尚未接入时的显式失败端口，不返回假数据或假成功。
class UnavailableDailyPlansRepository implements DailyPlansRepository {
  const UnavailableDailyPlansRepository();

  static const DailyPlansFailure unavailable = DailyPlansFailure.unavailable;

  @override
  Future<List<DailyPlan>> readRange({
    required DateTime start,
    required DateTime end,
  }) async => throw unavailable;

  @override
  Future<DailyPlan> create({
    required String content,
    required DateTime startInstant,
  }) async => throw unavailable;

  @override
  Future<DailyPlan> update(
    int id, {
    String? content,
    DateTime? startInstant,
  }) async => throw unavailable;

  @override
  Future<void> delete(int id) async => throw unavailable;
}
