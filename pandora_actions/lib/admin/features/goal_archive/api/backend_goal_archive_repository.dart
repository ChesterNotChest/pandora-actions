import '../../../../core/api/generated/openapi.swagger.dart';
import '../../../../core/errors/app_failure.dart';
import '../../api/admin_api_context.dart';
import '../goal_archive_models.dart';
import '../goal_archive_repository.dart';

/// 归档目标只读适配器。
///
/// 只查询 `ARCHIVED` 状态，按服务端 0 基分页与 `last` 判定末页；查看权限由
/// 服务端按 `goal` 查看准则判定。空集合是成功的空集合，不是失败。
class BackendGoalArchiveRepository implements GoalArchiveRepository {
  BackendGoalArchiveRepository(this._context);

  final AdminApiContext _context;

  @override
  Future<GoalArchiveReadResult> readArchivedGoals(
    GoalArchiveQuery query,
  ) async {
    try {
      final window = PageWindow.fromOffset(query.offset, query.limit);
      final data = await _context.api.invoke(
        (client, authorization) => client.apiGoalsGet(
          authorization: authorization,
          state: ApiGoalsGetState.archived,
          page: window.page,
          size: window.size,
        ),
      );
      final page = PageResultGoalView.fromJson(asJsonMap(data));
      final last = page.last;
      if (last == null) {
        return const GoalArchiveReadFailure(
          GoalArchiveFailureKind.unknown,
          message: '归档目标暂时无法读取，请稍后重试。',
        );
      }
      final views = page.items ?? const <GoalView>[];
      final skipped = window.skip >= views.length ? views.length : window.skip;
      final names = await _tryUserNames();
      final items = <GoalSummary>[];
      for (final view in views.skip(skipped)) {
        final id = view.id;
        final creatorId = view.creatorId;
        final editedAt = view.editedAt;
        if (id == null || creatorId == null || editedAt == null) {
          return const GoalArchiveReadFailure(
            GoalArchiveFailureKind.unknown,
            message: '归档目标暂时无法读取，请稍后重试。',
          );
        }
        items.add(
          GoalSummary(
            goalId: '$id',
            text: view.content ?? '',
            creator: GoalCreator(
              id: '$creatorId',
              name: names == null ? null : names[creatorId],
            ),
            lastEditedAt: _context.businessTime.parseInstant(editedAt),
            lifecycle: GoalLifecycle.archived,
          ),
        );
      }
      return GoalArchiveReadSuccess(
        items: List<GoalSummary>.unmodifiable(items),
        hasMore: !last,
        total: page.total,
      );
    } on AppFailure catch (failure) {
      return GoalArchiveReadFailure(
        _kindOf(failure),
        message: failure.userMessage,
      );
    } on Object {
      return const GoalArchiveReadFailure(GoalArchiveFailureKind.unknown);
    }
  }

  Future<Map<int, String>?> _tryUserNames() async {
    try {
      final users = await _context.users.loadAll(refresh: true);
      return <int, String>{for (final user in users) user.id: user.name};
    } on Object {
      // 创建者显示名是可选信息；读取失败时退回真实用户 id，不阻断归档列表。
      return null;
    }
  }

  GoalArchiveFailureKind _kindOf(AppFailure failure) {
    switch (failure.kind) {
      case FailureKind.forbidden:
        return GoalArchiveFailureKind.goalViewDenied;
      case FailureKind.admissionDenied:
      case FailureKind.admissionUnavailable:
        return GoalArchiveFailureKind.adminAdmissionDenied;
      case FailureKind.unauthorized:
        return GoalArchiveFailureKind.unauthenticated;
      case FailureKind.backendUnavailable:
        return GoalArchiveFailureKind.backendUnavailable;
      case FailureKind.network:
        return GoalArchiveFailureKind.network;
      case FailureKind.timeout:
        return GoalArchiveFailureKind.timeout;
      case FailureKind.server:
        return GoalArchiveFailureKind.server;
      default:
        return GoalArchiveFailureKind.unknown;
    }
  }
}
