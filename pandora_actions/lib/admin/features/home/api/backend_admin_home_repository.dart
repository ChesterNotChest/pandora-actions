import 'package:chopper/chopper.dart';

import '../../../../core/api/generated/openapi.swagger.dart' as generated;
import '../../../../core/errors/app_failure.dart';
import '../../api/admin_api_context.dart';
import '../admin_home_models.dart';
import '../admin_home_repository.dart';

/// 管理端首页五项指标的真实适配器。
///
/// 全部数据来自服务端已有的只读接口：
/// - 在岗人数：`GET /api/users/active-count`（服务端排除 DISABLED）；
/// - 部门数：`GET /api/departments/count`；
/// - 团队数：`GET /api/teams/count`；
/// - 目标数：`GET /api/goals/count`（归档目标仍计入）；
/// - 绿墙：`GET /api/journals/green-wall`，服务端按业务日期聚合。
///
/// 读取失败按 [AdminHomeRepository] 的约定抛出；权限拒绝转成
/// [MetricDenied]，其余失败转成 [BackendUnavailable]，绝不返回 0 冒充真实值。
class BackendAdminHomeRepository implements AdminHomeRepository {
  BackendAdminHomeRepository(this._context);

  final AdminApiContext _context;

  @override
  Future<int> readActiveHeadcount() => _readCount(
    (client, authorization) =>
        client.apiUsersActiveCountGet(authorization: authorization),
    (json) {
      final count = generated.ActiveCount.fromJson(asJsonMap(json)).activeCount;
      return requireInt(count, label: '在岗人数');
    },
  );

  @override
  Future<int> readDepartmentCount() => _readCount(
    (client, authorization) =>
        client.apiDepartmentsCountGet(authorization: authorization),
    (json) => requireInt(
      generated.CountResult.fromJson(asJsonMap(json)).count,
      label: '部门数',
    ),
  );

  @override
  Future<int> readTeamCount() => _readCount(
    (client, authorization) =>
        client.apiTeamsCountGet(authorization: authorization),
    (json) => requireInt(
      generated.CountResult.fromJson(asJsonMap(json)).count,
      label: '团队数',
    ),
  );

  @override
  Future<int> readGoalCount() => _readCount(
    (client, authorization) =>
        client.apiGoalsCountGet(authorization: authorization),
    (json) => requireInt(json, label: '目标数'),
  );

  Future<int> _readCount(
    Future<Response<dynamic>> Function(
      generated.Openapi client,
      String? authorization,
    )
    request,
    int Function(Object? data) parse,
  ) async {
    try {
      final data = await _context.api.invoke(request);
      return parse(data);
    } on AppFailure catch (failure) {
      throw _map(failure);
    } on Object catch (error) {
      throw BackendUnavailable(failureMessageOf(error, '指标读取失败，未取得真实数值。'));
    }
  }

  @override
  Future<JournalWallRead> readJournalDailyCounts({
    required DateTime from,
    required DateTime to,
  }) async {
    final start = DateTime.utc(from.year, from.month, from.day);
    final end = DateTime.utc(to.year, to.month, to.day);
    if (start.isAfter(end)) {
      throw const JournalWallReadException('绿墙统计范围的起止日期倒置');
    }
    try {
      final data = await _context.api.invoke(
        (client, authorization) => client.apiJournalsGreenWallGet(
          authorization: authorization,
          start: dateOnlyQuery(start),
          end: dateOnlyQuery(end),
        ),
      );
      final json = asJsonList(data);
      final days = <JournalDayCount>[];
      for (final item in json) {
        final dto = generated.JournalDayCount.fromJson(asJsonMap(item));
        final date = dto.date;
        final count = dto.count;
        if (date == null || count == null) {
          throw AppFailure.malformedResponse(message: '绿墙聚合数据缺少日期或条数。');
        }
        final businessDate = DateTime.utc(date.year, date.month, date.day);
        if (businessDate.isBefore(start) || businessDate.isAfter(end)) {
          throw const JournalWallReadException('绿墙数据包含统计范围之外的日期');
        }
        days.add(JournalDayCount(businessDate: businessDate, count: count));
      }
      days.sort((a, b) => a.businessDate.compareTo(b.businessDate));
      return JournalWallRead(from: start, to: end, days: days);
    } on JournalWallReadException {
      rethrow;
    } on AppFailure catch (failure) {
      throw _map(failure);
    } on Object catch (error) {
      throw BackendUnavailable(failureMessageOf(error, '绿墙数据读取失败，未取得真实数值。'));
    }
  }

  Object _map(AppFailure failure) {
    switch (failure.kind) {
      case FailureKind.forbidden:
      case FailureKind.admissionDenied:
        return MetricDenied(failure.userMessage);
      case FailureKind.unauthorized:
        return failure;
      default:
        return BackendUnavailable(failure.userMessage);
    }
  }
}
