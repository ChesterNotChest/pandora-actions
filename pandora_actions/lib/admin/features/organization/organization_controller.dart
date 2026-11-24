import 'organization_placement.dart';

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
  AdminOrganizationController({
    required this.repository,
    String? initialDepartmentId,
    String? initialTeamId,
    this.focusUserId,
  }) : _initialDepartmentId = _blankToNull(initialDepartmentId),
       _initialTeamId = _blankToNull(initialTeamId);

  /// 应用层端口：读取与维护都经它完成；未连接实现在读取时显式失败。
  final OrganizationRepository repository;

  /// 外部携带的人员上下文（例如从人员详情进入）；只用于定位与提示，不改变资格。
  final String? focusUserId;

  final String? _initialDepartmentId;
  final String? _initialTeamId;

  AsyncPhase _phase = AsyncPhase.loading;
  OrganizationOverview? _overview;
  OrganizationPolicy? _policy;
  AppFailure? _loadFailure;
  AppFailure? _refreshFailure;
  bool _isRefreshing = false;
  bool _isSubmitting = false;
  bool _hasLoadedOnce = false;
  bool _initialTargetApplied = false;
  bool _shouldRevealSelection = false;
  bool _disposed = false;
  String _filter = '';
  OrgSelection? _selection;
  String? _selectionNotice;
  String? _initialContextNotice;
  String? _actionMessage;
  AppFailure? _actionFailure;
  Future<void>? _inFlightRead;
  final Set<String> _expandedDepartments = <String>{};
  final Set<String> _expandedTeams = <String>{};

  static String? _blankToNull(String? value) {
    final text = value?.trim();
    return text == null || text.isEmpty ? null : text;
  }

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

  /// 外部上下文第一次定位后的说明（目标缺失或已定位到人员归属）。
  String? get initialContextNotice => _initialContextNotice;

  /// 外部携带的人员上下文名称（人员不在当前可见目录时退回标识）。
  String? get focusPersonName {
    final userId = focusUserId;
    if (userId == null) {
      return null;
    }
    return _overview?.snapshot.personOf(userId)?.name ?? userId;
  }

  /// 组织树当前呈现的部门（筛选只影响呈现，不改变已读取数据）。
  List<OrgDepartment> get visibleDepartments {
    final snapshot = _overview?.snapshot;
    if (snapshot == null) {
      return const <OrgDepartment>[];
    }
    final needle = _filter.trim().toLowerCase();
    if (needle.isEmpty) {
      return snapshot.departments;
    }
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
            members: department.members,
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

  /// 部门成员候选：真实用户目录减去当前部门成员。
  ///
  /// 管理员/创始人任意部门；部门老总本人负责部门。候选先按职位上限排除
  /// 管理员、创始人与未知职位，再按组织范围过滤；普通成员、团队长与部门老总
  /// 均可作为部门成员候选。候选为空是成功的空结果，不是失败。
  List<OrgPerson> departmentMemberCandidatesFor(OrgDepartment department) {
    final snapshot = _overview?.snapshot;
    final policy = _policy;
    if (snapshot == null || policy == null) {
      return const <OrgPerson>[];
    }
    if (!policy.canManageDepartmentMembers(department)) {
      return const <OrgPerson>[];
    }
    return List.unmodifiable(
      snapshot.sortedDirectory.where(
        (person) =>
            !department.hasMember(person.id) &&
            canPlacePerson(
              person,
              OrgPlacement.departmentMember(department.id),
            ),
      ),
    );
  }

  /// 候选由当前单值事实及源/目标维护资格裁剪，允许合法跨组织调任。
  List<OrgPerson> memberCandidatesFor(OrgTeam team) => List.unmodifiable(
    snapshot?.sortedDirectory.where(
          (person) =>
              !team.hasMember(person.id) &&
              canPlacePerson(person, OrgPlacement.teamMember(team.id)),
        ) ??
        const <OrgPerson>[],
  );

  /// 部门负责人候选：只保留可被纳入部门的职位（管理员/创始人不在其中）。
  List<OrgPerson> get departmentLeaderCandidates => _leaderCandidates(
    (person) => _policy?.canUseDepartmentLeader(person) ?? false,
  );

  /// 团队负责人候选：只保留团队长与员工（部门老总及以上不在其中）。
  List<OrgPerson> get teamLeaderCandidates =>
      _leaderCandidates((person) => _policy?.canUseTeamLeader(person) ?? false);

  List<OrgPerson> _leaderCandidates(bool Function(OrgPerson) allowed) {
    final snapshot = _overview?.snapshot;
    if (snapshot == null) {
      return const <OrgPerson>[];
    }
    return List<OrgPerson>.unmodifiable(
      snapshot.sortedDirectory.where(
        (person) => _hasKnownIdentity(person) && allowed(person),
      ),
    );
  }

  /// 现有部门成员行是否可按范围移出；职位上限不阻止清理既有关系。
  bool canManageDepartmentMember(OrgDepartment department, OrgPerson person) =>
      _policy?.canManageDepartmentMember(department, person) ?? false;

  /// 当前身份是否可维护该部门的成员关系。
  bool canManageDepartmentMembers(OrgDepartment department) =>
      _policy?.canManageDepartmentMembers(department) ?? false;

  /// 用户仍涉及该部门团队时的角色说明，供移除部门关系前的提示与 400 指引使用。
  List<String> teamRelationsOfDepartmentMember(
    String departmentId,
    String userId,
  ) {
    final snapshot = _overview?.snapshot;
    if (snapshot == null) {
      return const <String>[];
    }
    final department = snapshot.departmentOf(departmentId);
    if (department == null) {
      return const <String>[];
    }
    return List<String>.unmodifiable(<String>[
      for (final team in department.teams)
        if (team.leader?.id == userId)
          '「${team.name}」负责人'
        else if (team.hasMember(userId))
          '「${team.name}」成员',
    ]);
  }

  static bool _hasKnownIdentity(OrgPerson person) =>
      person.position != OrgPosition.unknown;

  String? get actionMessage => _actionMessage;

  AppFailure? get actionFailure => _actionFailure;

  // ---------------------------------------------------------------- 读取动作

  /// 首次读取：已加载过就直接复用，不重复请求；在途读取合并为同一 Future。
  Future<void> load() {
    final inFlight = _inFlightRead;
    if (inFlight != null) {
      return inFlight;
    }
    if (_overview != null) {
      return Future<void>.value();
    }
    return _read();
  }

  /// 显式刷新/重试：失败时保留已加载内容并给出失败提示。
  Future<void> refresh() => _read();

  Future<void> retry() => _read();

  Future<void> _read() {
    final inFlight = _inFlightRead;
    if (inFlight != null) {
      return inFlight;
    }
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
      if (_disposed) {
        return;
      }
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
      if (_disposed) {
        return;
      }
      _applyReadFailure(failure, hadContent: hadContent);
    } catch (error) {
      if (_disposed) {
        return;
      }
      _applyReadFailure(
        AppFailure.unknown(cause: error),
        hadContent: hadContent,
      );
    } finally {
      if (!_disposed) {
        _isRefreshing = false;
        _notify();
      }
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
    if (!_shouldRevealSelection) {
      return;
    }
    _shouldRevealSelection = false;
    final selection = _selection;
    if (selection == null) {
      return;
    }
    if (selection.kind == OrgNodeKind.department) {
      _expandedDepartments.add(selection.id);
      return;
    }
    final team = snapshot.teamOf(selection.id);
    if (team != null) {
      _expandedDepartments.add(team.departmentId);
      _expandedTeams.add(team.id);
    }
  }

  void _reconcileSelection(OrganizationSnapshot snapshot) {
    final current = _selection;
    if (current != null && _selectionExists(snapshot, current)) {
      return;
    }

    final requested = _requestedInitialSelection();
    if (!_initialTargetApplied) {
      _initialTargetApplied = true;
      if (requested != null && _selectionExists(snapshot, requested)) {
        _selection = requested;
        _selectionNotice = null;
        _initialContextNotice = _contextNotice(snapshot, requested);
        _shouldRevealSelection = true;
        return;
      }
      if (requested != null) {
        _initialContextNotice = _missingRequestedContextNotice(snapshot);
      } else {
        final focus = _selectionForFocusUser(snapshot);
        if (focus != null) {
          _selection = focus;
          _selectionNotice = null;
          _initialContextNotice = _contextNotice(snapshot, focus);
          _shouldRevealSelection = true;
          return;
        }
        if (focusUserId != null) {
          _initialContextNotice =
              '未能定位到「${focusPersonName ?? focusUserId}」可维护的部门，请重新选择。';
        }
      }
    }

    if (current != null && _selectionExists(snapshot, current)) {
      return;
    }
    final fallback = snapshot.departments.isEmpty
        ? null
        : OrgSelection.department(snapshot.departments.first.id);
    _selection = fallback;
    if (fallback != null) _shouldRevealSelection = true;
    if (current != null && fallback != null) {
      final name = snapshot.departmentOf(fallback.id)?.name ?? fallback.id;
      _selectionNotice = '原所选节点已不可用，已切换到「$name」。';
    } else if (current != null) {
      _selectionNotice = '原所选节点已不可用，当前没有可展示的节点。';
    }
  }

  OrgSelection? _requestedInitialSelection() {
    final teamId = _initialTeamId;
    if (teamId != null) {
      return OrgSelection.team(teamId);
    }
    final departmentId = _initialDepartmentId;
    if (departmentId != null) {
      return OrgSelection.department(departmentId);
    }
    return null;
  }

  String _missingRequestedContextNotice(OrganizationSnapshot snapshot) {
    final requested = _requestedInitialSelection();
    if (requested != null) {
      final label = requested.kind == OrgNodeKind.team ? '团队' : '部门';
      return '请求查看的$label已不可用，已回到可用节点；请刷新后重试。';
    }
    return '请求查看的节点已不可用，已回到可用节点。';
  }

  /// 人员上下文没有携带节点时，落到其职位可合法纳入且当前身份可维护的节点。
  ///
  /// 部门老总目标只落到部门，不落到团队；管理员/创始人与未知职位没有
  /// 可分配目标，不猜测一个可维护节点。
  OrgSelection? _selectionForFocusUser(OrganizationSnapshot snapshot) {
    final userId = focusUserId;
    if (userId == null) {
      return null;
    }
    final position = snapshot.personOf(userId)?.position ?? OrgPosition.unknown;
    final canUseDepartment = position.canBeDepartmentParticipant;
    final canUseTeam = position.canBeTeamParticipant;

    if (canUseDepartment) {
      for (final department in snapshot.departments) {
        if (department.hasMember(userId)) {
          return OrgSelection.department(department.id);
        }
      }
    }
    if (canUseTeam) {
      final ledTeam = snapshot.teamsLedBy(userId).firstOrNull;
      if (ledTeam != null) {
        return OrgSelection.team(ledTeam.id);
      }
    }
    final policy = _policy;
    if (policy != null) {
      if (canUseDepartment) {
        for (final department in snapshot.departments) {
          if (policy.canManageDepartmentMembers(department)) {
            return OrgSelection.department(department.id);
          }
        }
      }
      if (canUseTeam) {
        for (final department in snapshot.departments) {
          for (final team in department.teams) {
            if (policy.canManageMembers(team)) {
              return OrgSelection.team(team.id);
            }
          }
        }
      }
    }
    return null;
  }

  String? _contextNotice(
    OrganizationSnapshot snapshot,
    OrgSelection selection,
  ) {
    final userId = focusUserId;
    if (userId == null) {
      return null;
    }
    final name = focusPersonName ?? userId;
    if (selection.kind == OrgNodeKind.team) {
      final team = snapshot.teamOf(selection.id);
      if (team == null) {
        return null;
      }
      return '从人员详情进入：正在查看「$name」与团队「${team.name}」的归属。';
    }
    final department = snapshot.departmentOf(selection.id);
    if (department == null) {
      return null;
    }
    final member = department.hasMember(userId);
    return member
        ? '从人员详情进入：正在查看「$name」在部门「${department.name}」的归属。'
        : '从人员详情进入：正在查看部门「${department.name}」；「$name」尚未加入本部门，可可将该人员拖入目标组织进行合法分配。';
  }

  bool _selectionExists(OrganizationSnapshot snapshot, OrgSelection selection) {
    return switch (selection.kind) {
      OrgNodeKind.department => snapshot.departmentOf(selection.id) != null,
      OrgNodeKind.team => snapshot.teamOf(selection.id) != null,
    };
  }

  // ---------------------------------------------------------------- 浏览动作

  void select(OrgSelection? selection) {
    if (_selection == selection) {
      return;
    }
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
    if (_filter == value) {
      return;
    }
    _filter = value;
    _notify();
  }

  void clearFilter() => setFilter('');

  void clearActionFeedback() {
    if (_actionMessage == null && _actionFailure == null) {
      return;
    }
    _actionMessage = null;
    _actionFailure = null;
    _notify();
  }

  // ---------------------------------------------------------------- 维护动作

  /// Both ends must be maintainable; roots never enter organizational slots.
  bool canPlacePerson(OrgPerson person, OrgPlacement destination) {
    final snapshot = this.snapshot;
    final policy = this.policy;
    if (snapshot == null ||
        policy == null ||
        isBusy ||
        snapshot.personOf(person.id) != person ||
        (person.departmentId != null &&
            snapshot.departmentOf(person.departmentId!) == null) ||
        (person.teamId != null && snapshot.teamOf(person.teamId!) == null) ||
        (!person.isEnabled || !person.position.canBeDepartmentParticipant)) {
      return false;
    }
    for (final department in snapshot.departments) {
      if (department.leader?.id == person.id &&
          !policy.canEditDepartment(department)) {
        return false;
      }
      for (final team in department.teams) {
        if (team.leader?.id == person.id && !policy.canAssignTeamLeader(team)) {
          return false;
        }
        if (team.hasMember(person.id) && !policy.canManageMembers(team)) {
          return false;
        }
      }
      if (department.hasMember(person.id) &&
          person.teamId == null &&
          !policy.canManageDepartmentMembers(department)) {
        return false;
      }
    }
    switch (destination.kind) {
      case OrgPlacementKind.pool:
        return policy.viewer.position.isAdminLevel ||
            snapshot.departments.any(
              (d) =>
                  d.hasMember(person.id) &&
                  policy.canManageDepartmentMembers(d),
            );
      case OrgPlacementKind.departmentMember:
      case OrgPlacementKind.departmentLeader:
        final department = snapshot.departmentOf(destination.organizationId!);
        return department != null &&
            policy.canManageDepartmentMembers(department);
      case OrgPlacementKind.teamRemoval:
        final team = snapshot.teamOf(destination.organizationId!);
        return team != null &&
            person.teamId == team.id &&
            policy.canManageMembers(team);
      case OrgPlacementKind.teamMember:
      case OrgPlacementKind.teamLeader:
        final team = snapshot.teamOf(destination.organizationId!);
        return team != null &&
            (destination.kind == OrgPlacementKind.teamLeader
                ? policy.canAssignTeamLeader(team)
                : policy.canManageMembers(team));
    }
  }

  Future<OrgActionResult> clearOrganizationLeader(OrgSelection selection) {
    final commands = repository;
    final organization = selection.kind == OrgNodeKind.department
        ? snapshot?.departmentOf(selection.id)
        : snapshot?.teamOf(selection.id);
    final allowed = organization is OrgDepartment
        ? policy?.canEditDepartment(organization)
        : organization is OrgTeam
        ? policy?.canAssignTeamLeader(organization)
        : false;
    if (allowed != true) {
      return Future.value(_forbidden('没有清空该岗位的权限。'));
    }
    if (commands is! OrganizationPlacementRepository) {
      return Future.value(
        OrgActionResult.failed(OrganizationFailures.backendUnavailable),
      );
    }
    return _mutate(
      request: () =>
          (commands as OrganizationPlacementRepository).clearLeader(selection),
      successMessage: '负责人岗位已清空。',
    );
  }

  Future<OrgActionResult> placePerson(
    OrgPerson person,
    OrgPlacement destination,
  ) {
    if (!canPlacePerson(person, destination)) {
      return Future.value(_forbidden('没有移动该人员的权限。'));
    }
    final commands = repository;
    if (commands is! OrganizationPlacementRepository) {
      return Future.value(
        OrgActionResult.failed(OrganizationFailures.backendUnavailable),
      );
    }
    return _mutate(
      request: () => (commands as OrganizationPlacementRepository).placePerson(
        person.id,
        destination,
      ),
      successMessage: '人员位置已更新。',
    );
  }

  Future<OrgActionResult> createDepartment(NewDepartmentDraft draft) {
    if (draft.leaderUserId.isNotEmpty) {
      return Future.value(
        _validationFailure({OrgFieldIds.leader: '负责人请通过组织槽位任命。'}),
      );
    }

    if (_policy?.canCreateDepartment != true) {
      return Future.value(_forbidden('没有创建部门的权限。'));
    }
    if (draft.name.trim().isEmpty) {
      return Future.value(_validationFailure({OrgFieldIds.name: '请填写部门名称。'}));
    }
    return _mutate(
      request: () => repository.createDepartment(
        NewDepartmentDraft(name: draft.name.trim()),
      ),
      successMessage: '部门已创建。',
    );
  }

  Future<OrgActionResult> updateDepartment(DepartmentUpdateDraft draft) {
    if (draft.leaderUserId.isNotEmpty) {
      return Future.value(
        _validationFailure({OrgFieldIds.leader: '负责人请通过组织槽位任命。'}),
      );
    }

    final department = snapshot?.departmentOf(draft.departmentId);
    if (department == null || _policy?.canEditDepartment(department) != true) {
      return Future.value(_forbidden('没有修改部门的权限。'));
    }
    if (draft.name.trim().isEmpty) {
      return Future.value(_validationFailure({OrgFieldIds.name: '请填写部门名称。'}));
    }
    return _mutate(
      request: () => repository.updateDepartment(
        DepartmentUpdateDraft(
          departmentId: draft.departmentId,
          name: draft.name.trim(),
        ),
      ),
      successMessage: '部门名称已更新。',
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
    final policy = _policy;
    if (policy == null || !policy.canDeleteDepartment) {
      return Future<OrgActionResult>.value(_forbidden('你没有删除该部门的权限。'));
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
    if (draft.leaderUserId.isNotEmpty) {
      return Future.value(
        _validationFailure({OrgFieldIds.leader: '负责人请通过组织槽位任命。'}),
      );
    }

    final department = snapshot?.departmentOf(draft.departmentId);
    if (department == null || _policy?.canCreateTeamIn(department) != true) {
      return Future.value(_forbidden('没有创建团队的权限。'));
    }
    if (draft.name.trim().isEmpty) {
      return Future.value(_validationFailure({OrgFieldIds.name: '请填写团队名称。'}));
    }
    return _mutate(
      request: () => repository.createTeam(
        NewTeamDraft(departmentId: draft.departmentId, name: draft.name.trim()),
      ),
      successMessage: '团队「${draft.name.trim()}」已创建。',
    );
  }

  Future<OrgActionResult> updateTeam(TeamUpdateDraft draft) {
    if (draft.leaderUserId.isNotEmpty) {
      return Future.value(
        _validationFailure({OrgFieldIds.leader: '负责人请通过组织槽位任命。'}),
      );
    }

    final team = snapshot?.teamOf(draft.teamId);
    if (team == null || _policy?.canRenameTeam(team) != true) {
      return Future.value(_forbidden('没有修改团队的权限。'));
    }
    if (draft.name.trim().isEmpty) {
      return Future.value(_validationFailure({OrgFieldIds.name: '请填写团队名称。'}));
    }
    return _mutate(
      request: () => repository.updateTeam(
        TeamUpdateDraft(teamId: draft.teamId, name: draft.name.trim()),
      ),
      successMessage: '团队名称已更新。',
    );
  }

  Future<OrgActionResult> renameTeam(TeamRenameDraft draft) {
    final team = _snapshot?.teamOf(draft.teamId);
    if (team == null) {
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
      return Future<OrgActionResult>.value(
        _validationFailure(const <String, String>{
          OrgFieldIds.name: OrgValidationMessages.teamNameRequired,
        }),
      );
    }
    final policy = _policy;
    if (policy == null || !policy.canRenameTeam(team)) {
      return Future<OrgActionResult>.value(_forbidden('你没有修改该团队名称的权限。'));
    }
    return _mutate(
      request: () => repository.updateTeam(
        TeamUpdateDraft(
          teamId: team.id,
          name: name,
          // 只改名称：沿用当前负责人，不携带任命意图。
          leaderUserId: team.leader?.id ?? '',
        ),
      ),
      successMessage: OrgSuccessMessages.teamRenamed(name),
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
    final policy = _policy;
    if (policy == null || !policy.canAssignTeamLeader(team)) {
      return Future<OrgActionResult>.value(_forbidden('你没有维护该团队的权限。'));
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
    if (assignment.leaderUserId.isEmpty) {
      return clearOrganizationLeader(OrgSelection.team(assignment.teamId));
    }
    final person = snapshot?.personOf(assignment.leaderUserId);
    if (person == null) {
      return Future.value(
        _validationFailure({OrgFieldIds.leader: '请选择当前有效人员。'}),
      );
    }
    return placePerson(person, OrgPlacement.teamLeader(assignment.teamId));
  }

  Future<OrgActionResult> addTeamMember(MemberAddition addition) {
    final person = snapshot?.personOf(addition.userId);
    if (person == null) {
      return Future.value(
        _validationFailure({OrgFieldIds.member: '请选择当前有效人员。'}),
      );
    }
    return placePerson(person, OrgPlacement.teamMember(addition.teamId));
  }

  Future<OrgActionResult> removeTeamMember(MemberRemoval removal) {
    final person = snapshot?.personOf(removal.userId);
    final team = snapshot?.teamOf(removal.teamId);
    if (person == null || team == null) {
      return Future.value(
        _validationFailure({OrgFieldIds.member: '请刷新人员和组织信息。'}),
      );
    }
    return placePerson(person, OrgPlacement.teamRemoval(team.id));
  }

  Future<OrgActionResult> addDepartmentMember(
    DepartmentMemberAddition addition,
  ) {
    final person = snapshot?.personOf(addition.userId);
    if (person == null) {
      return Future.value(
        _validationFailure({OrgFieldIds.member: '请选择当前有效人员。'}),
      );
    }
    return placePerson(
      person,
      OrgPlacement.departmentMember(addition.departmentId),
    );
  }

  Future<OrgActionResult> removeDepartmentMember(
    DepartmentMemberRemoval removal,
  ) {
    final person = snapshot?.personOf(removal.userId);
    if (person == null) {
      return Future.value(
        _validationFailure({OrgFieldIds.member: '请选择当前有效人员。'}),
      );
    }
    return placePerson(person, const OrgPlacement.pool());
  }

  OrganizationSnapshot? get _snapshot => _overview?.snapshot;

  OrgActionResult _forbidden(String message) => OrgActionResult.failed(
    AppFailure(FailureKind.forbidden, message: message),
  );

  OrgActionResult _validationFailure(
    Map<String, String> fieldErrors, {
    String? message,
    String? developerDetail,
    List<OrgDepartmentJoinProposal> departmentJoins =
        const <OrgDepartmentJoinProposal>[],
  }) {
    return OrgActionResult.failed(
      AppFailure(
        FailureKind.validation,
        message: message ?? OrgValidationMessages.formHasErrors,
        fieldName: fieldErrors.isEmpty ? null : fieldErrors.keys.first,
        developerDetail: developerDetail,
      ),
      fieldErrors: Map<String, String>.unmodifiable(fieldErrors),
      departmentJoins: List<OrgDepartmentJoinProposal>.unmodifiable(
        departmentJoins,
      ),
    );
  }

  /// 提交一个维护动作：成功 → 重新读取组织树；失败 → 如实保留失败详情。
  Future<OrgActionResult> _mutate({
    required Future<void> Function() request,
    required String successMessage,
    AppFailure Function(AppFailure failure)? mapFailure,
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
      final mapped = mapFailure?.call(failure) ?? failure;
      result = OrgActionResult.failed(
        mapped,
        fieldErrors: OrganizationFailures.fieldErrorsOf(mapped),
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
      if (pending != null) {
        await pending;
      }
      await _read();
    }
    return result;
  }

  void _notify() {
    if (_disposed) {
      return;
    }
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
      fieldErrors = const <String, String>{},
      departmentJoins = const <OrgDepartmentJoinProposal>[];

  const OrgActionResult.failed(
    AppFailure this.failure, {
    this.fieldErrors = const <String, String>{},
    this.departmentJoins = const <OrgDepartmentJoinProposal>[],
  }) : message = null;

  final String? message;
  final AppFailure? failure;
  final Map<String, String> fieldErrors;

  /// 只有具备明确人员/部门/缺归属事实与维护资格时才有值；未知失败一律为空。
  final List<OrgDepartmentJoinProposal> departmentJoins;

  bool get isOk => failure == null;

  @override
  String toString() => isOk
      ? 'OrgActionResult.ok($message)'
      : 'OrgActionResult.failed(${failure?.diagnostic})';
}
