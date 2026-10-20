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
    if (userId == null) return null;
    return _overview?.snapshot.personOf(userId)?.name ?? userId;
  }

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
    if (snapshot == null || policy == null) return const <OrgPerson>[];
    if (!policy.canManageDepartmentMembers(department)) {
      return const <OrgPerson>[];
    }
    return List<OrgPerson>.unmodifiable(
      snapshot.sortedDirectory.where((person) {
        if (!_hasKnownIdentity(person)) return false;
        if (department.hasMember(person.id)) return false;
        return policy.canAddDepartmentMember(department, person);
      }),
    );
  }

  /// 团队详情里可选择的候选人员：**真实部门成员**减去当前成员。
  ///
  /// 先按团队职位上限排除管理员、创始人、部门老总与未知职位，再按姓名稳定排序。
  /// 不退回全量用户目录：缺少部门归属时页面给出先维护部门成员的路径，
  /// 而不是让用户提交后才收到一致性失败。空结果不视为读取失败。
  List<OrgPerson> memberCandidatesFor(OrgTeam team) {
    final snapshot = _overview?.snapshot;
    final policy = _policy;
    if (snapshot == null || policy == null) return const <OrgPerson>[];
    if (!policy.canManageMembers(team)) return const <OrgPerson>[];
    final department = snapshot.departmentOfTeam(team.id);
    if (department == null) return const <OrgPerson>[];
    final directoryIds = snapshot.directory.map((person) => person.id).toSet();
    final result =
        department.members
            .where(
              (person) =>
                  _hasKnownIdentity(person) &&
                  directoryIds.contains(person.id) &&
                  !team.hasMember(person.id) &&
                  policy.canAddTeamMember(team, person),
            )
            .toList(growable: false)
          ..sort((a, b) {
            final byName = a.name.compareTo(b.name);
            return byName != 0 ? byName : a.id.compareTo(b.id);
          });
    return List<OrgPerson>.unmodifiable(result);
  }

  /// 部门负责人候选：只保留可被纳入部门的职位（管理员/创始人不在其中）。
  List<OrgPerson> get departmentLeaderCandidates => _leaderCandidates(
    (person) => _policy?.canUseDepartmentLeader(person) ?? false,
  );

  /// 团队负责人候选：只保留团队长与员工（部门老总及以上不在其中）。
  List<OrgPerson> get teamLeaderCandidates =>
      _leaderCandidates((person) => _policy?.canUseTeamLeader(person) ?? false);

  List<OrgPerson> _leaderCandidates(bool Function(OrgPerson) allowed) {
    final snapshot = _overview?.snapshot;
    if (snapshot == null) return const <OrgPerson>[];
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
    if (snapshot == null) return const <String>[];
    final department = snapshot.departmentOf(departmentId);
    if (department == null) return const <String>[];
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
      if (_disposed) return;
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
      if (_disposed) return;
      _applyReadFailure(failure, hadContent: hadContent);
    } catch (error) {
      if (_disposed) return;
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
    if (!_shouldRevealSelection) return;
    _shouldRevealSelection = false;
    final selection = _selection;
    if (selection == null) return;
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
    if (current != null && _selectionExists(snapshot, current)) return;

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

    if (current != null && _selectionExists(snapshot, current)) return;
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
    if (teamId != null) return OrgSelection.team(teamId);
    final departmentId = _initialDepartmentId;
    if (departmentId != null) return OrgSelection.department(departmentId);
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
    if (userId == null) return null;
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
      if (ledTeam != null) return OrgSelection.team(ledTeam.id);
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
    if (userId == null) return null;
    final name = focusPersonName ?? userId;
    if (selection.kind == OrgNodeKind.team) {
      final team = snapshot.teamOf(selection.id);
      if (team == null) return null;
      return '从人员详情进入：正在查看「$name」与团队「${team.name}」的归属。';
    }
    final department = snapshot.departmentOf(selection.id);
    if (department == null) return null;
    final member = department.hasMember(userId);
    return member
        ? '从人员详情进入：正在查看「$name」在部门「${department.name}」的归属。'
        : '从人员详情进入：正在查看部门「${department.name}」；「$name」尚未加入本部门，可先添加部门成员。';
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
    final leader = draft.leaderUserId.isEmpty
        ? null
        : _personOf(draft.leaderUserId);
    if (draft.leaderUserId.isNotEmpty) {
      if (leader == null) {
        errors[OrgFieldIds.leader] = OrgValidationMessages.personNotInDirectory(
          draft.leaderUserId,
        );
      } else if (!_hasKnownIdentity(leader)) {
        errors[OrgFieldIds.leader] =
            OrgValidationMessages.personIdentityUnknown(leader.name);
      } else if (leader.position != OrgPosition.departmentHead) {
        errors[OrgFieldIds.leader] = OrgValidationMessages.positionNotAllowed(
          leader.name,
          '担任部门负责人',
        );
      }
    }
    if (errors.isNotEmpty) {
      return Future<OrgActionResult>.value(_validationFailure(errors));
    }
    final policy = _policy;
    if (policy == null || !policy.canCreateDepartment) {
      return Future<OrgActionResult>.value(_forbidden('你没有创建部门的权限。'));
    }
    return _mutate(
      request: () => repository.createDepartment(
        NewDepartmentDraft(name: name, leaderUserId: draft.leaderUserId),
      ),
      successMessage: OrgSuccessMessages.departmentCreated(name, leader?.name),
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
    final leader = draft.leaderUserId.isEmpty
        ? null
        : _personOf(draft.leaderUserId);
    if (draft.leaderUserId.isNotEmpty) {
      if (leader == null) {
        errors[OrgFieldIds.leader] = OrgValidationMessages.personNotInDirectory(
          draft.leaderUserId,
        );
      } else if (!_hasKnownIdentity(leader)) {
        errors[OrgFieldIds.leader] =
            OrgValidationMessages.personIdentityUnknown(leader.name);
      } else if (leader.position != OrgPosition.departmentHead) {
        errors[OrgFieldIds.leader] = OrgValidationMessages.positionNotAllowed(
          leader.name,
          '担任部门负责人',
        );
      }
    }
    if (errors.isNotEmpty) {
      return Future<OrgActionResult>.value(_validationFailure(errors));
    }
    final policy = _policy;
    if (policy == null || !policy.canEditDepartment(department)) {
      return Future<OrgActionResult>.value(_forbidden('你没有修改该部门的权限。'));
    }
    return _mutate(
      request: () => repository.updateDepartment(
        DepartmentUpdateDraft(
          departmentId: draft.departmentId,
          name: name,
          leaderUserId: draft.leaderUserId,
        ),
      ),
      successMessage: OrgSuccessMessages.departmentUpdated(name, leader?.name),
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
    final errors = <String, String>{};
    final joins = <OrgDepartmentJoinProposal>[];
    final department = _snapshot?.departmentOf(draft.departmentId);
    if (department == null) {
      errors[OrgFieldIds.department] =
          OrgValidationMessages.departmentNotVisible;
    }
    final name = draft.name.trim();
    if (name.isEmpty) {
      errors[OrgFieldIds.name] = OrgValidationMessages.teamNameRequired;
    }
    final leader = draft.leaderUserId.isEmpty
        ? null
        : _personOf(draft.leaderUserId);
    if (draft.leaderUserId.isNotEmpty) {
      if (leader == null) {
        errors[OrgFieldIds.leader] = OrgValidationMessages.personNotInDirectory(
          draft.leaderUserId,
        );
      } else if (!_hasKnownIdentity(leader)) {
        errors[OrgFieldIds.leader] =
            OrgValidationMessages.personIdentityUnknown(leader.name);
      } else if (leader.position != OrgPosition.teamLeader) {
        errors[OrgFieldIds.leader] = OrgValidationMessages.positionNotAllowed(
          leader.name,
          '担任团队负责人',
        );
      } else if (department != null &&
          leader.membershipIn(department.id) == false) {
        errors[OrgFieldIds.leader] =
            OrgValidationMessages.departmentConsistency(
              leader.name,
              department.name,
            );
        final join = _departmentJoinProposal(department, leader);
        if (join != null) joins.add(join);
      }
    }
    if (errors.isNotEmpty) {
      return Future<OrgActionResult>.value(
        _validationFailure(errors, departmentJoins: joins),
      );
    }
    final policy = _policy;
    if (policy == null || !policy.canCreateTeamIn(department!)) {
      return Future<OrgActionResult>.value(_forbidden('你没有在该部门下新建团队的权限。'));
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
        department.name,
        leader?.name,
      ),
    );
  }

  Future<OrgActionResult> updateTeam(TeamUpdateDraft draft) {
    final errors = <String, String>{};
    final joins = <OrgDepartmentJoinProposal>[];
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
    } else if (leader != null && !_hasKnownIdentity(leader)) {
      errors[OrgFieldIds.leader] = OrgValidationMessages.personIdentityUnknown(
        leader.name,
      );
    } else if (leader != null && leader.position != OrgPosition.teamLeader) {
      errors[OrgFieldIds.leader] = OrgValidationMessages.positionNotAllowed(
        leader.name,
        '担任团队负责人',
      );
    } else if (leader != null &&
        leader.membershipIn(team.departmentId) == false) {
      errors[OrgFieldIds.leader] = OrgValidationMessages.departmentConsistency(
        leader.name,
        department.name,
      );
      final join = _departmentJoinProposal(department, leader);
      if (join != null) joins.add(join);
    }
    if (errors.isNotEmpty) {
      return Future<OrgActionResult>.value(
        _validationFailure(errors, departmentJoins: joins),
      );
    }
    final policy = _policy;
    if (policy == null || !policy.canAssignTeamLeader(team)) {
      return Future<OrgActionResult>.value(_forbidden('你没有修改该团队负责人的权限。'));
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
    final errors = <String, String>{};
    final joins = <OrgDepartmentJoinProposal>[];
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
    } else if (!_hasKnownIdentity(leader)) {
      errors[OrgFieldIds.leader] = OrgValidationMessages.personIdentityUnknown(
        leader.name,
      );
    } else if (leader.position != OrgPosition.teamLeader) {
      errors[OrgFieldIds.leader] = OrgValidationMessages.positionNotAllowed(
        leader.name,
        '担任团队负责人',
      );
    } else if (leader.membershipIn(team.departmentId) == false) {
      errors[OrgFieldIds.leader] = OrgValidationMessages.departmentConsistency(
        leader.name,
        department.name,
      );
      final join = _departmentJoinProposal(department, leader);
      if (join != null) joins.add(join);
    }
    if (errors.isNotEmpty) {
      return Future<OrgActionResult>.value(
        _validationFailure(errors, departmentJoins: joins),
      );
    }
    final policy = _policy;
    if (policy == null || !policy.canAssignTeamLeader(team)) {
      return Future<OrgActionResult>.value(_forbidden('你没有任命该团队负责人的权限。'));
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
    } else if (!_hasKnownIdentity(person)) {
      errors[OrgFieldIds.member] = OrgValidationMessages.personIdentityUnknown(
        person.name,
      );
    } else if (!person.position.canBeTeamParticipant) {
      errors[OrgFieldIds.member] = OrgValidationMessages.positionNotAllowed(
        person.name,
        '加入团队',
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
    final policy = _policy;
    if (policy == null || !policy.canManageMembers(team)) {
      return Future<OrgActionResult>.value(_forbidden('你没有维护该团队成员的权限。'));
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
    final policy = _policy;
    if (policy == null || !policy.canManageMembers(team)) {
      return Future<OrgActionResult>.value(_forbidden('你没有维护该团队成员的权限。'));
    }
    return _mutate(
      request: () => repository.removeTeamMember(
        MemberRemoval(teamId: team.id, userId: removal.userId),
      ),
      successMessage: OrgSuccessMessages.memberRemoved(team.name, member.name),
    );
  }

  Future<OrgActionResult> addDepartmentMember(
    DepartmentMemberAddition addition, {
    bool allowExisting = false,
  }) {
    final errors = <String, String>{};
    final snapshot = _snapshot;
    final policy = _policy;
    final department = snapshot?.departmentOf(addition.departmentId);
    if (department == null) {
      return Future<OrgActionResult>.value(
        _validationFailure(
          const <String, String>{},
          message: OrgValidationMessages.departmentNotVisible,
          developerDetail: 'departmentId=${addition.departmentId}',
        ),
      );
    }
    if (policy == null || !policy.canManageDepartmentMembers(department)) {
      return Future<OrgActionResult>.value(
        OrgActionResult.failed(
          AppFailure(FailureKind.forbidden, message: '你没有该部门成员的维护权限。'),
        ),
      );
    }
    final person = snapshot!.personOf(addition.userId);
    final wasMember = department.hasMember(addition.userId);
    if (addition.userId.isEmpty) {
      errors[OrgFieldIds.member] =
          OrgValidationMessages.departmentMemberRequired;
    } else if (person == null) {
      errors[OrgFieldIds.member] = OrgValidationMessages.personNotInDirectory(
        addition.userId,
      );
    } else if (!_hasKnownIdentity(person)) {
      errors[OrgFieldIds.member] = OrgValidationMessages.personIdentityUnknown(
        person.name,
      );
    } else if (!person.position.canBeDepartmentParticipant) {
      errors[OrgFieldIds.member] = OrgValidationMessages.positionNotAllowed(
        person.name,
        '加入部门',
      );
    } else if (!allowExisting && wasMember) {
      errors[OrgFieldIds.member] =
          OrgValidationMessages.departmentMemberAlready(
            person.name,
            department.name,
          );
    }
    if (errors.isNotEmpty) {
      return Future<OrgActionResult>.value(_validationFailure(errors));
    }
    return _mutate(
      request: () => repository.addDepartmentMember(
        DepartmentMemberAddition(
          departmentId: department.id,
          userId: addition.userId,
        ),
      ),
      successMessage: wasMember
          ? OrgSuccessMessages.departmentMemberAlready(
              department.name,
              person!.name,
            )
          : OrgSuccessMessages.departmentMemberAdded(
              department.name,
              person!.name,
            ),
    );
  }

  Future<OrgActionResult> removeDepartmentMember(
    DepartmentMemberRemoval removal,
  ) {
    final snapshot = _snapshot;
    final policy = _policy;
    final department = snapshot?.departmentOf(removal.departmentId);
    if (department == null) {
      return Future<OrgActionResult>.value(
        _validationFailure(
          const <String, String>{},
          message: OrgValidationMessages.departmentNotVisible,
          developerDetail: 'departmentId=${removal.departmentId}',
        ),
      );
    }
    if (policy == null || !policy.canManageDepartmentMembers(department)) {
      return Future<OrgActionResult>.value(
        OrgActionResult.failed(
          AppFailure(FailureKind.forbidden, message: '你没有该部门成员的维护权限。'),
        ),
      );
    }
    final member = department.members.firstWhereOrNull(
      (person) => person.id == removal.userId,
    );
    if (member == null) {
      return Future<OrgActionResult>.value(
        _validationFailure(
          const <String, String>{},
          message: OrgValidationMessages.departmentMemberNotInDepartment(
            snapshot?.personOf(removal.userId)?.name ?? removal.userId,
            department.name,
          ),
        ),
      );
    }
    if (!policy.canManageDepartmentMember(department, member)) {
      return Future<OrgActionResult>.value(
        _validationFailure(
          const <String, String>{},
          message: OrgValidationMessages.departmentMemberOutsideDirectScope(
            member.name,
            department.name,
          ),
        ),
      );
    }
    final teamRelations = teamRelationsOfDepartmentMember(
      department.id,
      member.id,
    );
    return _mutate(
      request: () => repository.removeDepartmentMember(
        DepartmentMemberRemoval(departmentId: department.id, userId: member.id),
      ),
      successMessage: OrgSuccessMessages.departmentMemberRemoved(
        department.name,
        member.name,
      ),
      mapFailure: (failure) {
        if (failure.kind != FailureKind.validation || teamRelations.isEmpty) {
          return failure;
        }
        return AppFailure(
          failure.kind,
          code: failure.code,
          statusCode: failure.statusCode,
          fieldName: failure.fieldName,
          fields: failure.fields,
          cause: failure.cause,
          stackTrace: failure.stackTrace,
          developerDetail: failure.developerDetail,
          message: OrgValidationMessages.departmentRemovalBlocked(
            member.name,
            department.name,
            teamRelations,
          ),
        );
      },
    );
  }

  // ---------------------------------------------------------------- 内部实现

  OrganizationSnapshot? get _snapshot => _overview?.snapshot;

  OrgPerson? _personOf(String userId) {
    if (userId.isEmpty) return null;
    return _snapshot?.personOf(userId);
  }

  /// 仅在「目标人员 + 目标部门 + 已加载的缺归属事实 + policy 允许」都成立时，
  /// 生成可显式确认的加入部门恢复项。未知归属事实不生成。
  OrgDepartmentJoinProposal? _departmentJoinProposal(
    OrgDepartment department,
    OrgPerson person,
  ) {
    if (person.membershipIn(department.id) != false) return null;
    final policy = _policy;
    if (policy == null || !policy.canAddDepartmentMember(department, person)) {
      return null;
    }
    return OrgDepartmentJoinProposal(
      personId: person.id,
      personName: person.name,
      departmentId: department.id,
      departmentName: department.name,
    );
  }

  /// 应用层校验失败：共享失败类型 + 页面字段错误表（校验不通过时不调用仓库）。
  ///
  /// [message] 是用户可见文案；[developerDetail] 只用于诊断（例如目标标识），不进界面。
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
