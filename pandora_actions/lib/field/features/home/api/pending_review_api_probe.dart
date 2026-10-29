import 'package:pandora_actions/core/errors/app_failure.dart';

import '../../../api/field_api.dart';
import '../../../api/field_api_mapping.dart';
import '../pending_review_probe.dart';

/// 用既有任务集合接口读取服务端授权范围内的待审核总数。
///
/// 请求固定为 `GET /api/tasks?status=PENDING_REVIEW&status=TO_BE_CLOSED&page=0&size=1`：
/// 不传本人、下属、日期、关键词或 `associatedOnly` 限制；只解析分页 `total`，
/// 不解析列表项、不逐条读取详情。服务端仍按当前用户的任务查看权限返回总集合。
class PendingReviewApiProbe implements PendingReviewProbe {
  const PendingReviewApiProbe(this.api);

  final FieldApi api;

  @override
  Future<int> pendingReviewTotal() async {
    try {
      final Object? raw = await api.invoke(
        (client, authorization) => client.apiTasksGet(
          authorization: authorization,
          status: const <String>['PENDING_REVIEW', 'TO_BE_CLOSED'],
          page: 0,
          size: 1,
        ),
      );
      final Map<String, dynamic> data = FieldApiMapping.mapOf(raw, 'tasks');
      final Object? total = data['total'];
      if (total is! int || total < 0) {
        throw AppFailure.malformedResponse(
          developerDetail: 'tasks.total 缺失或不是非负整数。',
        );
      }
      return total;
    } on AppFailure {
      rethrow;
    } catch (error) {
      throw FieldApiMapping.failure(error);
    }
  }
}
