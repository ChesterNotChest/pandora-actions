import 'daily_plan_models.dart';

/// 每日事项读写端口。
///
/// 读取返回与查询范围相交的完整数组；起止时刻均为 UTC 瞬时。
/// 写入接口只接收内容与起止时刻，不接受 owner、分页或审计字段。
abstract interface class DailyPlansRepository {
  Future<List<DailyPlan>> readRange({
    required DateTime start,
    required DateTime end,
  });

  Future<DailyPlan> create({
    required String content,
    required DateTime startInstant,
    DateTime? endInstant,
  });

  Future<DailyPlan> update(
    int id, {
    String? content,
    DateTime? startInstant,
    DateTime? endInstant,
  });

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
    DateTime? endInstant,
  }) async => throw unavailable;

  @override
  Future<DailyPlan> update(
    int id, {
    String? content,
    DateTime? startInstant,
    DateTime? endInstant,
  }) async => throw unavailable;

  @override
  Future<void> delete(int id) async => throw unavailable;
}
