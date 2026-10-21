import '../../../../core/api/generated/openapi.swagger.dart';
import '../../../../core/errors/app_failure.dart';
import '../../api/admin_api_context.dart';
import '../goal_models.dart';
import '../goal_repository.dart';

/// 目标池、公司十大目标配置与归档写入的真实适配器。
///
/// 后端契约：
/// - `GET /api/goals?state=...` 分页读取目标；
/// - `GET/PUT /api/goals/home` 读取/保存公司十大目标，写入必须带 `revision`
///   乐观锁；
/// - `POST /api/goals/{id}/archive?revision=...` 在同一个事务里归档目标并从
///   配置槽位移除它；
/// - 目标摘要只带创建者 id，显示名由用户目录解析，缺少时退回真实 id，不编造。
class BackendAdminGoalRepository implements AdminGoalRepository {
  BackendAdminGoalRepository(this._context);

  final AdminApiContext _context;

  int? _revision;

  @override
  Future<AdminGoalAccess> loadAccess() async {
    final actor = _context.actor;
    final role = AdminGoalRole.tryParse(actor.positionName);
    if (role == null) return const AdminGoalAccess.unknown();
    return AdminGoalAccess(
      role: role,
      canView: true,
      canEdit: role == AdminGoalRole.admin || role == AdminGoalRole.founder,
      viewerId: actor.userId,
      viewerName: actor.displayName,
    );
  }

  @override
  Future<GoalPage> listOngoingGoals({int offset = 0, int limit = 20}) =>
      _listGoals(ApiGoalsGetState.inProgress, offset, limit);

  @override
  Future<GoalPage> listArchivedGoals({int offset = 0, int limit = 20}) =>
      _listGoals(ApiGoalsGetState.archived, offset, limit);

  Future<GoalPage> _listGoals(
    ApiGoalsGetState state,
    int offset,
    int limit,
  ) async {
    try {
      final window = PageWindow.fromOffset(offset, limit);
      final data = await _context.api.invoke(
        (client, authorization) => client.apiGoalsGet(
          authorization: authorization,
          state: state,
          page: window.page,
          size: window.size,
        ),
      );
      final page = PageResultGoalView.fromJson(asJsonMap(data));
      final last = page.last;
      if (last == null) {
        throw _malformed('目标列表缺少末页标记。');
      }
      final users = await _userMap(refresh: offset == 0);
      final views = page.items ?? const <GoalView>[];
      final skipped = window.skip >= views.length ? views.length : window.skip;
      return GoalPage(
        items: List<AdminGoal>.unmodifiable(<AdminGoal>[
          for (final view in views.skip(skipped)) _toGoal(view, users),
        ]),
        hasMore: !last,
        total: page.total,
      );
    } on GoalFailure {
      rethrow;
    } on Object catch (error) {
      throw _mapFailure(error);
    }
  }

  @override
  Future<List<AdminGoal>> loadDisplayConfig() async {
    try {
      final home = await _fetchHome();
      final users = await _userMap(refresh: true);
      _revision = home.revision;
      return _goalsOfHome(home, users: users);
    } on GoalFailure {
      rethrow;
    } on Object catch (error) {
      throw _mapFailure(error);
    }
  }

  @override
  Future<AdminGoal> createGoal(String text) async {
    try {
      final data = await _context.api.invoke(
        (client, authorization) => client.apiGoalsPost(
          authorization: authorization,
          body: GoalWrite(content: text.trim()),
        ),
      );
      final users = await _userMap();
      return _toGoal(GoalView.fromJson(asJsonMap(data)), users);
    } on GoalFailure {
      rethrow;
    } on Object catch (error) {
      throw _mapFailure(error);
    }
  }

  @override
  Future<AdminGoal> updateGoalText({
    required String goalId,
    required String text,
  }) async {
    try {
      final data = await _context.api.invoke(
        (client, authorization) => client.apiGoalsIdPut(
          authorization: authorization,
          id: _goalId(goalId),
          body: GoalWrite(content: text.trim()),
        ),
      );
      final users = await _userMap();
      return _toGoal(GoalView.fromJson(asJsonMap(data)), users);
    } on GoalFailure {
      rethrow;
    } on Object catch (error) {
      throw _mapFailure(error);
    }
  }

  @override
  Future<GoalArchiveOutcome> archiveGoal({required String goalId}) async {
    try {
      final id = _goalId(goalId);
      // 归档与配置移除共用服务端主页配置版本；先读当前版本，再在同一事务里
      // 提交。版本已被他人推进时服务端返回 STATE_CONFLICT，不覆盖他人配置。
      final home = await _fetchHome();
      final users = await _userMap(refresh: true);
      final before = _goalsOfHome(home, users: users);
      final data = await _context.api.invoke(
        (client, authorization) => client.apiGoalsIdArchivePost(
          authorization: authorization,
          id: id,
          revision: home.revision,
        ),
      );
      final archived = _toGoal(GoalView.fromJson(asJsonMap(data)), users);
      final remaining = <AdminGoal>[
        for (final goal in before)
          if (goal.id != archived.id) goal,
      ];
      _revision = null; // 归档事务推进了 revision，下一次保存重新读取。
      return GoalArchiveOutcome(
        archivedGoal: archived,
        displayConfig: List<AdminGoal>.unmodifiable(remaining),
      );
    } on GoalFailure {
      rethrow;
    } on Object catch (error) {
      throw _mapFailure(error);
    }
  }

  @override
  Future<List<AdminGoal>> saveDisplayConfig(List<String> goalIds) async {
    try {
      final ids = <int>[for (final id in goalIds) _goalId(id)];
      var revision = _revision;
      if (revision == null) {
        revision = (await _fetchHome()).revision;
        _revision = revision;
      }
      final data = await _context.api.invoke(
        (client, authorization) => client.apiGoalsHomePut(
          authorization: authorization,
          body: GoalHomeWrite(goalIds: ids, revision: revision!),
        ),
      );
      final home = GoalHomeView.fromJson(asJsonMap(data));
      final users = await _userMap(refresh: true);
      _revision = home.revision;
      return _goalsOfHome(home, users: users);
    } on GoalFailure {
      rethrow;
    } on Object catch (error) {
      // 保留旧 revision：重试继续冲突，必须显式刷新配置后才用新版本提交，
      // 避免一次「重试保存」静默覆盖他人的配置。
      throw _mapFailure(error);
    }
  }

  Future<GoalHomeView> _fetchHome() async {
    final data = await _context.api.invoke(
      (client, authorization) =>
          client.apiGoalsHomeGet(authorization: authorization),
    );
    final home = GoalHomeView.fromJson(asJsonMap(data));
    if (home.revision == null) {
      throw _malformed('公司十大目标配置缺少版本号。');
    }
    return home;
  }

  List<AdminGoal> _goalsOfHome(
    GoalHomeView home, {
    required Map<int, AdminUserRecord> users,
  }) {
    return List<AdminGoal>.unmodifiable(<AdminGoal>[
      for (final goal in home.goals ?? const <GoalView>[]) _toGoal(goal, users),
    ]);
  }

  /// 创建者显示名是可选信息。
  ///
  /// 目标列表或写入已经成功时，用户目录读取失败不得把整次操作改判为失败：
  /// 界面对应显示真实的创建者 id，而不是谎称目标没有保存或没有读到。
  Future<Map<int, AdminUserRecord>> _userMap({bool refresh = false}) async {
    try {
      final all = await _context.users.loadAll(refresh: refresh);
      return <int, AdminUserRecord>{for (final user in all) user.id: user};
    } on Object {
      return const <int, AdminUserRecord>{};
    }
  }

  AdminGoal _toGoal(GoalView view, Map<int, AdminUserRecord> users) {
    final id = view.id;
    final creatorId = view.creatorId;
    final editedAt = view.editedAt;
    final content = view.content;
    if (id == null || creatorId == null || editedAt == null) {
      throw _malformed('目标摘要缺少标识、创建者或编辑时间。');
    }
    final status = switch (view.state) {
      GoalViewState.inProgress => GoalStatus.ongoing,
      GoalViewState.archived => GoalStatus.archived,
      _ => throw _malformed('目标状态无法识别。'),
    };
    final creatorName = users[creatorId]?.name ?? '$creatorId';
    return AdminGoal(
      id: '$id',
      text: content ?? '',
      creatorId: '$creatorId',
      creatorName: creatorName,
      lastEditedAt: _context.businessTime.parseInstant(editedAt),
      status: status,
    );
  }

  int _goalId(String raw) {
    final parsed = int.tryParse(raw.trim());
    if (parsed == null || parsed <= 0) {
      throw const GoalFailure(
        GoalFailureKind.validation,
        '目标标识格式不正确。',
        fieldErrors: <String, String>{'goalId': '目标标识格式不正确。'},
      );
    }
    return parsed;
  }

  GoalFailure _malformed(String message) =>
      const GoalFailure(GoalFailureKind.unexpected, '目标数据暂时无法读取，请稍后重试。');

  GoalFailure _mapFailure(Object error) {
    if (error is GoalFailure) return error;
    if (error is! AppFailure) {
      return GoalFailure.from(error);
    }
    final kind = switch (error.kind) {
      FailureKind.backendUnavailable => GoalFailureKind.backendUnavailable,
      FailureKind.network || FailureKind.timeout => GoalFailureKind.network,
      FailureKind.unauthorized => GoalFailureKind.unauthenticated,
      FailureKind.forbidden ||
      FailureKind.admissionDenied ||
      FailureKind.admissionUnavailable => GoalFailureKind.denied,
      FailureKind.notFound => GoalFailureKind.notFound,
      FailureKind.validation => GoalFailureKind.validation,
      FailureKind.conflict => GoalFailureKind.conflict,
      _ => GoalFailureKind.unexpected,
    };
    final field = error.fieldName;
    return GoalFailure(
      kind,
      error.userMessage,
      fieldErrors: field == null || field.isEmpty
          ? const <String, String>{}
          : <String, String>{field: error.userMessage},
    );
  }
}
