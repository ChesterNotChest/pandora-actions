import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart' show AsyncPhase;

import 'organization_drafts.dart';
import 'organization_failure.dart';
import 'organization_messages.dart';
import 'organization_models.dart';
import 'organization_policy.dart';
import 'organization_repository.dart';

/// 组织架构页的可测试控制器：状态机、选择/展开/筛选、维护动作与校验。
///
/// 纯应用层（无 Widget 依赖，只用共享的 [AsyncPhase] 语义与共享失败类型
/// [AppFailure]），可在单元测试中注入替身仓库直接驱动。控制器从不伪造数据：
/// 读取失败即失败，空集合即空集合，维护失败按 [AppFailure] 如实呈现。
class AdminOrganizationController extends ChangeNotifier {
  AdminOrganizationController({required this.repository});

  /// 应用层端口：读取与维护都经它完成；未连接实现在读取时显式失败。
  final OrganizationRepository repository;

  AsyncPhase _phase = AsyncPhase.loading;
  OrganizationOverview? _overview;
  OrganizationPolicy? _policy;
  AppFailure? _loadFailure;
  AppFailure? _refreshFailure;
  bool _isRefreshing = false;
  bool _isSubmitting = false;
  bool _hasLoadedOnce = false;
  bool _disposed = false;
  String _filter = '';
  OrgSelection? _selection;
  String? _selectionNotice;
  String? _actionMessage;
  AppFailure? _actionFailure;
  Future<void>? _inFlightRead;
  final Set<String> _expandedDepartments = <String>{};
  final Set<String> _expandedTeams = <String>{};

  // ---------------------------------------------------------------- 读取状态

  AsyncPhase get phase => _phase;

  OrganizationOverview? get overview => _overview;

  OrganizationSnapshot? get snapshot => _overview?.snapshot;

  OrganizationViewer? get viewer => _overview?.viewer;

  OrganizationPolicy? get policy => _policy;

  /// 首次读取（或重试）失败的失败详情；已有内容时为 null。
  AppFailure? get loadFailure => _loadFailure;

  /// 已有内容时刷新失败的失败详情：旧内容保留，失败可识别。
  AppFailure? get refreshFailure => _refreshFailure;

  bool get isRefreshing => _isRefreshing;

  bool get isSubmitting => _isSubmitting;

  bool get isBusy =>
      _isRefreshing || _isSubmitting || _phase == AsyncPhase.loading;

  bool get hasContent => _overview != null;

  /// 本次读取是否只取到部分可见数据（页面须如实提示，不假装完整）。
  bool get isPartial => _overview?.snapshot.isPartial ?? false;

  String? get partialReason => _overview?.snapshot.partialReason;

  // ---------------------------------------------------------------- 浏览状态

  String get filter => _filter;

  bool get isFiltered => _filter.trim().isNotEmpty;

  OrgSelection? get selection => _selection;

  /// 所选节点在重新读取后消失时的如实说明（例如部门已被逻辑删除）。
  String? get selectionNotice => _selectionNotice;

  /// 组织树当前呈现的部门（筛选只影响呈现，不改变已读取数据）。
  List<OrgDepartment> get visibleDepartments {
    final snapshot = _overview?.snapshot;
    if (snapshot == null) return const <OrgDepartment>[];
    final needle = _filter.trim().toLowerCase();
    if (needle.isEmpty) return snapshot.departments;
    final result = <OrgDepartment>[];
    for (final department in snapshot.departments) {
      final departmentMatches = department.name.toLowerCase().contains(needle);
      final teams = departmentMatches
          ? department.teams
          : department.teams
                .where((team) => team.name.toLowerCase().contains(needle))
                .toList(growable: false);
      if (departmentMatches || teams.isNotEmpty) {
        result.add(
          OrgDepartment(
            id: department.id,
            name: department.name,
            leader: department.leader,
            teams: teams,
          ),
        );
      }
    }
    return List<OrgDepartment>.unmodifiable(result);
  }

  int get visibleTeamCount => visibleDepartments.fold<int>(
    0,
    (total, department) => total + department.teams.length,
  );

  bool get hasFilterMatches => visibleDepartments.isNotEmpty;

  /// 团队详情里可选择的候选人员：用户目录减去当前成员，按姓名稳定排序。
  List<OrgPerson> memberCandidatesFor(OrgTeam team) {
    final snapshot = _overview?.snapshot;
    if (snapshot == null) return const <OrgPerson>[];
    return List<OrgPerson>.unmodifiable(
      snapshot.sortedDirectory.where((person) => !team.hasMember(person.id)),
    );
  }

  /// 负责人候选：整个用户目录（是否属于团队部门由一致性校验判定）。
  List<OrgPerson> get leaderCandidates =>
      _overview?.snapshot.sortedDirectory ?? const <OrgPerson>[];

  String? get actionMessage => _actionMessage;

  AppFailure? get actionFailure => _actionFailure;

  // ---------------------------------------------------------------- 读取动作

  /// 首次读取：已加载过就直接复用，不重复请求；在途读取合并为同一 Future。
  Future<void> load() {
    final inFlight = _inFlightRead;
    if (inFlight != null) return inFlight;
    if (_overview != null) return Future<void>.value();
    return _read();
  }

  /// 显式刷新/重试：失败时保留已加载内容并给出失败提示。
  Future<void> refresh() => _read();

  Future<void> retry() => _read();

  Future<void> _read() {
    final inFlight = _inFlightRead;
    if (inFlight != null) return inFlight;
    final future = _performRead();
    _inFlightRead = future;
    return future.whenComplete(() {
      if (identical(_inFlightRead, future)) _inFlightRead = null;
    });
  }

  Future<void> _performRead() async {
    final hadContent = _overview != null;
    if (hadContent) {
      _isRefreshing = true;
      _refreshFailure = null;
    } else {
      _phase = AsyncPhase.loading;
      _loadFailure = null;
    }
    _notify();
    try {
      final overview = await repository.loadOverview();
      _overview = overview;
      _policy = OrganizationPolicy.fromSnapshot(
        overview.viewer,
        overview.snapshot,
      );
      _applyReadDefaults(overview.snapshot);
      _loadFailure = null;
      _refreshFailure = null;
      _phase = overview.snapshot.isEmpty ? AsyncPhase.empty : AsyncPhase.ready;
    } on AppFailure catch (failure) {
      _applyReadFailure(failure, hadContent: hadContent);
    } catch (error) {
      _applyReadFailure(
        AppFailure.unknown(cause: error),
        hadContent: hadContent,
      );
    } finally {
      _isRefreshing = false;
      _notify();
    }
  }

  void _applyReadFailure(AppFailure failure, {required bool hadContent}) {
    if (hadContent) {
      _refreshFailure = failure;
      _phase = AsyncPhase.ready;
      return;
    }
    _loadFailure = failure;
    _phase = OrganizationFailures.isAccessDenied(failure)
        ? AsyncPhase.denied
        : AsyncPhase.failed;
  }

  void _applyReadDefaults(OrganizationSnapshot snapshot) {
    final departmentIds = snapshot.departments
        .map((department) => department.id)
        .toSet();
    final teamIds = <String>{
      for (final department in snapshot.departments)
        for (final team in department.teams) team.id,
    };
    if (!_hasLoadedOnce) {
      // 首次读取：展开全部部门，让“部门下展示团队”直接可见。
      _expandedDepartments
        ..clear()
        ..addAll(departmentIds);
      _hasLoadedOnce = true;
    } else {
      _expandedDepartments.removeWhere((id) => !departmentIds.contains(id));
    }
    _expandedTeams.removeWhere((id) => !teamIds.contains(id));
    _reconcileSelection(snapshot);
  }

  void _reconcileSelection(OrganizationSnapshot snapshot) {
    final current = _selection;
    if (current != null && _selectionExists(snapshot, current)) return;
    final fallback = snapshot.departments.isEmpty
        ? null
        : OrgSelection.department(snapshot.departments.first.id);
    _selection = fallback;
    if (current != null && fallback != null) {
      final name = snapshot.departmentOf(fallback.id)?.name ?? fallback.id;
      _selectionNotice = '原所选节点已不在当前可见范围内（可能已被逻辑删除或超出查看范围），已切换到「$name」。';
    } else if (current != null) {
      _selectionNotice = '原所选节点已不在当前可见范围内，当前没有可展示的节点。';
    }
  }

  bool _selectionExists(OrganizationSnapshot snapshot, OrgSelection selection) {
    return switch (selection.kind) {
      OrgNodeKind.department => snapshot.departmentOf(selection.id) != null,
      OrgNodeKind.team => snapshot.teamOf(selection.id) != null,
    };
  }

  // ---------------------------------------------------------------- 浏览动作

  void select(OrgSelection? selection) {
    if (_selection == selection) return;
    _selection = selection;
    _selectionNotice = null;
    _notify();
  }

  bool isDepartmentExpanded(String departmentId) =>
      _expandedDepartments.contains(departmentId);

  void toggleDepartment(String departmentId) {
    if (!_expandedDepartments.remove(departmentId)) {
      _expandedDepartments.add(departmentId);
    }
    _notify();
  }

  bool isTeamExpanded(String teamId) => _expandedTeams.contains(teamId);

  void toggleTeam(String teamId) {
    if (!_expandedTeams.remove(teamId)) {
      _expandedTeams.add(teamId);
    }
    _notify();
  }

  void setFilter(String value) {
    if (_filter == value) return;
    _filter = value;
    _notify();
  }

  void clearFilter() => setFilter('');

  void clearActionFeedback() {
    if (_actionMessage == null && _actionFailure == null) return;
    _actionMessage = null;
    _actionFailure = null;
    _notify();
  }

  // ---------------------------------------------------------------- 维护动作

  Future<OrgActionResult> createDepartment(NewDepartmentDraft draft) {
    final errors = <String, String>{};
    final name = draft.name.trim();
    if (name.isEmpty) {
      errors[OrgFieldIds.name] = OrgValidationMessages.departmentNameRequired;
    }
    final leader = _personOf(draft.leaderUserId);
    if (draft.leaderUserId.isEmpty) {
      errors[OrgFieldIds.leader] =
          OrgValidationMessages.departmentLeaderRequired;
    } else if (leader == null) {
      errors[OrgFieldIds.leader] = OrgValidationMessages.personNotInDirectory(
        draft.leaderUserId,
      );
    }
    if (errors.isNotEmpty) {
      return Future<OrgActionResult>.value(_validationFailure(errors));
    }
    return _mutate(
      request: () => repository.createDepartment(
        NewDepartmentDraft(name: name, leaderUserId: draft.leaderUserId),
      ),
      successMessage: OrgSuccessMessages.departmentCreated(name, leader!.name),
    );
  }

  Future<OrgActionResult> updateDepartment(DepartmentUpdateDraft draft) {
    final errors = <String, String>{};
    final department = _snapshot?.departmentOf(draft.departmentId);
    if (department == null) {
      return Future<OrgActionResult>.value(
        _validationFailure(
          const <String, String>{},
          message: OrgValidationMessages.departmentNotVisible,
          developerDetail: 'departmentId=${draft.departmentId}',
        ),
      );
    }
    final name = draft.name.trim();
    if (name.isEmpty) {
      errors[OrgFieldIds.name] = OrgValidationMessages.departmentNameRequired;
    }
    final leader = _personOf(draft.leaderUserId);
    if (draft.leaderUserId.isEmpty) {
      errors[OrgFieldIds.leader] =
          OrgValidationMessages.departmentLeaderRequired;
    } else if (leader == null) {
      errors[OrgFieldIds.leader] = OrgValidationMessages.personNotInDirectory(
        draft.leaderUserId,
      );
    }
    if (errors.isNotEmpty) {
      return Future<OrgActionResult>.value(_validationFailure(errors));
    }
    return _mutate(
      request: () => repository.updateDepartment(
        DepartmentUpdateDraft(
          departmentId: draft.departmentId,
          name: name,
          leaderUserId: draft.leaderUserId,
        ),
      ),
      successMessage: OrgSuccessMessages.departmentUpdated(name, leader!.name),
    );
  }

  Future<OrgActionResult> deleteDepartment(DepartmentDeletion deletion) {
    final department = _snapshot?.departmentOf(deletion.departmentId);
    if (department == null) {
      return Future<OrgActionResult>.value(
        _validationFailure(
          const <String, String>{},
          message: OrgValidationMessages.departmentNotVisible,
          developerDetail: 'departmentId=${deletion.departmentId}',
        ),
      );
    }
    return _mutate(
      request: () => repository.deleteDepartment(
        DepartmentDeletion(departmentId: deletion.departmentId),
      ),
      successMessage: OrgSuccessMessages.departmentDeleted(
        department.name,
        department.teamCount,
      ),
    );
  }

  Future<OrgActionResult> createTeam(NewTeamDraft draft) {
    final errors = <String, String>{};
    final department = _snapshot?.departmentOf(draft.departmentId);
    if (department == null) {
      errors[OrgFieldIds.department] =
          OrgValidationMessages.departmentNotVisible;
    }
    final name = draft.name.trim();
    if (name.isEmpty) {
      errors[OrgFieldIds.name] = OrgValidationMessages.teamNameRequired;
    }
    final leader = _personOf(draft.leaderUserId);
    if (draft.leaderUserId.isEmpty) {
      errors[OrgFieldIds.leader] = OrgValidationMessages.teamLeaderRequired;
    } else if (leader == null) {
      errors[OrgFieldIds.leader] = OrgValidationMessages.personNotInDirectory(
        draft.leaderUserId,
      );
    } else if (department != null &&
        leader.membershipIn(department.id) == false) {
      errors[OrgFieldIds.leader] = OrgValidationMessages.departmentConsistency(
        leader.name,
        department.name,
      );
    }
    if (errors.isNotEmpty) {
      return Future<OrgActionResult>.value(_validationFailure(errors));
    }
    return _mutate(
      request: () => repository.createTeam(
        NewTeamDraft(
          departmentId: draft.departmentId,
          name: name,
          leaderUserId: draft.leaderUserId,
        ),
      ),
      successMessage: OrgSuccessMessages.teamCreated(
        name,
        department!.name,
        leader!.name,
      ),
    );
  }

  Future<OrgActionResult> updateTeam(TeamUpdateDraft draft) {
    final errors = <String, String>{};
    final team = _snapshot?.teamOf(draft.teamId);
    final department = _snapshot?.departmentOfTeam(draft.teamId);
    if (team == null || department == null) {
      return Future<OrgActionResult>.value(
        _validationFailure(
          const <String, String>{},
          message: OrgValidationMessages.teamNotVisible,
          developerDetail: 'teamId=${draft.teamId}',
        ),
      );
    }
    final name = draft.name.trim();
    if (name.isEmpty) {
      errors[OrgFieldIds.name] = OrgValidationMessages.teamNameRequired;
    }
    final leader = _personOf(draft.leaderUserId);
    if (draft.leaderUserId.isNotEmpty && leader == null) {
      errors[OrgFieldIds.leader] = OrgValidationMessages.personNotInDirectory(
        draft.leaderUserId,
      );
    } else if (leader != null &&
        leader.membershipIn(team.departmentId) == false) {
      errors[OrgFieldIds.leader] = OrgValidationMessages.departmentConsistency(
        leader.name,
        department.name,
      );
    }
    if (errors.isNotEmpty) {
      return Future<OrgActionResult>.value(_validationFailure(errors));
    }
    return _mutate(
      request: () => repository.updateTeam(
        TeamUpdateDraft(
          teamId: team.id,
          name: name,
          leaderUserId: draft.leaderUserId,
        ),
      ),
      successMessage: OrgSuccessMessages.teamUpdated(
        name,
        department.name,
        leader?.name ?? '尚未任命负责人',
      ),
    );
  }

  Future<OrgActionResult> deleteTeam(TeamDeletion deletion) {
    final team = _snapshot?.teamOf(deletion.teamId);
    final department = _snapshot?.departmentOfTeam(deletion.teamId);
    if (team == null || department == null) {
      return Future<OrgActionResult>.value(
        _validationFailure(
          const <String, String>{},
          message: OrgValidationMessages.teamNotVisible,
          developerDetail: 'teamId=${deletion.teamId}',
        ),
      );
    }
    return _mutate(
      request: () => repository.deleteTeam(TeamDeletion(teamId: team.id)),
      successMessage: OrgSuccessMessages.teamDeleted(
        team.name,
        department.name,
      ),
    );
  }

  Future<OrgActionResult> assignTeamLeader(LeaderAssignment assignment) {
    final errors = <String, String>{};
    final team = _snapshot?.teamOf(assignment.teamId);
    final department = _snapshot?.departmentOfTeam(assignment.teamId);
    if (team == null || department == null) {
      return Future<OrgActionResult>.value(
        _validationFailure(
          const <String, String>{},
          message: OrgValidationMessages.teamNotVisible,
          developerDetail: 'teamId=${assignment.teamId}',
        ),
      );
    }
    final leader = _personOf(assignment.leaderUserId);
    if (assignment.leaderUserId.isEmpty) {
      errors[OrgFieldIds.leader] = OrgValidationMessages.teamLeaderRequired;
    } else if (leader == null) {
      errors[OrgFieldIds.leader] = OrgValidationMessages.personNotInDirectory(
        assignment.leaderUserId,
      );
    } else if (leader.membershipIn(team.departmentId) == false) {
      errors[OrgFieldIds.leader] = OrgValidationMessages.departmentConsistency(
        leader.name,
        department.name,
      );
    }
    if (errors.isNotEmpty) {
      return Future<OrgActionResult>.value(_validationFailure(errors));
    }
    return _mutate(
      request: () => repository.assignTeamLeader(
        LeaderAssignment(
          teamId: team.id,
          leaderUserId: assignment.leaderUserId,
        ),
      ),
      successMessage: OrgSuccessMessages.leaderAssigned(
        team.name,
        leader!.name,
      ),
    );
  }

  Future<OrgActionResult> addTeamMember(MemberAddition addition) {
    final errors = <String, String>{};
    final team = _snapshot?.teamOf(addition.teamId);
    final department = _snapshot?.departmentOfTeam(addition.teamId);
    if (team == null || department == null) {
      return Future<OrgActionResult>.value(
        _validationFailure(
          const <String, String>{},
          message: OrgValidationMessages.teamNotVisible,
          developerDetail: 'teamId=${addition.teamId}',
        ),
      );
    }
    final person = _personOf(addition.userId);
    if (addition.userId.isEmpty) {
      errors[OrgFieldIds.member] = OrgValidationMessages.memberRequired;
    } else if (person == null) {
      errors[OrgFieldIds.member] = OrgValidationMessages.personNotInDirectory(
        addition.userId,
      );
    } else if (team.hasMember(addition.userId)) {
      errors[OrgFieldIds.member] = OrgValidationMessages.memberAlreadyInTeam(
        person.name,
        team.name,
      );
    } else if (person.membershipIn(team.departmentId) == false) {
      errors[OrgFieldIds.member] = OrgValidationMessages.departmentConsistency(
        person.name,
        department.name,
      );
    }
    if (errors.isNotEmpty) {
      return Future<OrgActionResult>.value(_validationFailure(errors));
    }
    return _mutate(
      request: () => repository.addTeamMember(
        MemberAddition(teamId: team.id, userId: addition.userId),
      ),
      successMessage: OrgSuccessMessages.memberAdded(team.name, person!.name),
    );
  }

  Future<OrgActionResult> removeTeamMember(MemberRemoval removal) {
    final team = _snapshot?.teamOf(removal.teamId);
    if (team == null) {
      return Future<OrgActionResult>.value(
        _validationFailure(
          const <String, String>{},
          message: OrgValidationMessages.teamNotVisible,
          developerDetail: 'teamId=${removal.teamId}',
        ),
      );
    }
    final member = team.members.firstWhereOrNull(
      (person) => person.id == removal.userId,
    );
    if (member == null) {
      return Future<OrgActionResult>.value(
        _validationFailure(
          const <String, String>{},
          message: OrgValidationMessages.memberNotInTeam(
            _snapshot?.personOf(removal.userId)?.name ?? removal.userId,
            team.name,
          ),
        ),
      );
    }
    return _mutate(
      request: () => repository.removeTeamMember(
        MemberRemoval(teamId: team.id, userId: removal.userId),
      ),
      successMessage: OrgSuccessMessages.memberRemoved(team.name, member.name),
    );
  }

  // ---------------------------------------------------------------- 内部实现

  OrganizationSnapshot? get _snapshot => _overview?.snapshot;

  OrgPerson? _personOf(String userId) {
    if (userId.isEmpty) return null;
    return _snapshot?.personOf(userId);
  }

  /// 应用层校验失败：共享失败类型 + 页面字段错误表（校验不通过时不调用仓库）。
  ///
  /// [message] 是用户可见文案；[developerDetail] 只用于诊断（例如目标标识），不进界面。
  OrgActionResult _validationFailure(
    Map<String, String> fieldErrors, {
    String? message,
    String? developerDetail,
  }) {
    return OrgActionResult.failed(
      AppFailure(
        FailureKind.validation,
        message: message ?? OrgValidationMessages.formHasErrors,
        fieldName: fieldErrors.isEmpty ? null : fieldErrors.keys.first,
        developerDetail: developerDetail,
      ),
      fieldErrors: Map<String, String>.unmodifiable(fieldErrors),
    );
  }

  /// 提交一个维护动作：成功 → 重新读取组织树；失败 → 如实保留失败详情。
  Future<OrgActionResult> _mutate({
    required Future<void> Function() request,
    required String successMessage,
  }) async {
    if (_isSubmitting) {
      return OrgActionResult.failed(
        AppFailure.busy(message: OrgValidationMessages.operationInProgress),
      );
    }
    _isSubmitting = true;
    _actionMessage = null;
    _actionFailure = null;
    _notify();
    OrgActionResult result;
    try {
      await request();
      result = OrgActionResult.ok(successMessage);
    } on AppFailure catch (failure) {
      result = OrgActionResult.failed(
        failure,
        fieldErrors: OrganizationFailures.fieldErrorsOf(failure),
      );
    } catch (error) {
      result = OrgActionResult.failed(AppFailure.unknown(cause: error));
    }
    _isSubmitting = false;
    if (result.isOk) {
      _actionMessage = successMessage;
    } else {
      _actionFailure = result.failure;
    }
    _notify();
    if (result.isOk) {
      // 单一数据源：成功后重新读取。先等在途读取结束，确保本次读取发生在写入之后；
      // 重新读取失败不会把成功改写成失败，也不会把失败改写成成功。
      final pending = _inFlightRead;
      if (pending != null) await pending;
      await _read();
    }
    return result;
  }

  void _notify() {
    if (_disposed) return;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// 维护动作的应用层结果：成功给出如实说明，失败给出共享 [AppFailure]
/// 与字段级错误（供表单就地定位）。
@immutable
class OrgActionResult {
  const OrgActionResult.ok(String this.message)
    : failure = null,
      fieldErrors = const <String, String>{};

  const OrgActionResult.failed(
    AppFailure this.failure, {
    this.fieldErrors = const <String, String>{},
  }) : message = null;

  final String? message;
  final AppFailure? failure;
  final Map<String, String> fieldErrors;

  bool get isOk => failure == null;

  @override
  String toString() => isOk
      ? 'OrgActionResult.ok($message)'
      : 'OrgActionResult.failed(${failure?.diagnostic})';
}
