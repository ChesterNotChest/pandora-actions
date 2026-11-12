import 'package:pandora_actions/core/api/generated/openapi.swagger.dart' as gen;
import 'package:pandora_actions/core/errors/app_failure.dart';

import '../../api/admin_api.dart';
import '../../api/admin_api_context.dart' show asJsonMap;
import '../task_history_repository.dart';

/// 复用管理端认证及生成客户端，不另写 HTTP 路径或复制凭据。
class BackendTaskHistoryRepository implements TaskHistoryRepository {
  BackendTaskHistoryRepository(this.api);
  final AdminApi api;

  HistoryJson _map(Object? value) {
    try {
      return asJsonMap(value);
    } catch (_) {
      throw AppFailure.malformedResponse();
    }
  }

  HistoryPage<T> _page<T>(Object? value, T Function(HistoryJson) decode) {
    final json = _map(value);
    try {
      return HistoryPage(
        (json['items'] as List).map((e) => decode(_map(e))).toList(),
        (json['page'] as num).toInt(),
        (json['total'] as num).toInt(),
        json['last'] as bool,
      );
    } catch (_) {
      throw AppFailure.malformedResponse();
    }
  }

  HistoryDetail _detail(Object? value) {
    final json = _map(value);
    try {
      return HistoryDetail(
        HistoryVersion(_map(json['version'])),
        _map(json['snapshot']),
        json['currentToken'] as String,
        json['canRestore'] as bool,
      );
    } catch (_) {
      throw AppFailure.malformedResponse();
    }
  }

  @override
  Future<HistoryPage<HistoryTask>> tasks(String keyword, int page) async =>
      _page(
        await api.invoke(
          (client, auth) => client.apiAdminTaskHistoryGet(
            authorization: auth,
            keyword: keyword,
            page: page,
            size: 20,
          ),
        ),
        HistoryTask.new,
      );
  @override
  Future<HistoryPage<HistoryVersion>> versions(String taskId, int page) async =>
      _page(
        await api.invoke(
          (client, auth) => client.apiAdminTaskHistoryTaskIdVersionsGet(
            authorization: auth,
            taskId: int.parse(taskId),
            page: page,
            size: 20,
          ),
        ),
        HistoryVersion.new,
      );
  @override
  Future<HistoryDetail> detail(String taskId, String versionId) async =>
      _detail(
        await api.invoke(
          (client, auth) =>
              client.apiAdminTaskHistoryTaskIdVersionsVersionIdGet(
                authorization: auth,
                taskId: int.parse(taskId),
                versionId: int.parse(versionId),
              ),
        ),
      );
  @override
  Future<HistoryDetail> restore(
    String taskId,
    HistoryDetail version, {
    required bool assignees,
    required bool tags,
  }) async => _detail(
    await api.invoke(
      (client, auth) => client.apiAdminTaskHistoryTaskIdRestorePost(
        authorization: auth,
        taskId: int.parse(taskId),
        body: gen.TaskHistoryRestoreRequest(
          versionId: int.parse(version.version.id),
          expectedToken: version.currentToken,
          restoreAssignees: assignees,
          restoreTags: tags,
        ),
      ),
    ),
  );
}
