import 'dart:async';

import 'package:pandora_actions/admin/features/personnel/personnel_models.dart';
import 'package:pandora_actions/admin/features/personnel/personnel_repository.dart';

/// 显式测试替身 —— **只存在于 `test/`**，不构成生产回退路径。
///
/// 生产默认实现是 [UnavailableAdminPersonnelRepository]（显式未连接失败）。
class FakePersonnelRepository
    implements
        AdminPersonnelRepository,
        PersonnelReinstatementRepository,
        PersonnelRootDirectoryRepository {
  FakePersonnelRepository({List<Personnel>? records})
    : records = List<Personnel>.from(records ?? const <Personnel>[]);

  final List<Personnel> records;
  @override
  Future<List<Personnel>> loadRootPersonnel() async =>
      records.where((p) => p.isRoot && !p.isDisabled).toList();

  /// 调用轨迹，便于断言「没有发出请求」。
  final List<String> calls = <String>[];
  final List<PersonnelQuery> listQueries = <PersonnelQuery>[];
  PersonnelDraft? lastCreateDraft;
  PersonnelDraft? lastUpdateDraft;
  String? lastUpdateUserId;
  String? lastDisabledUserId;
  String? lastResetUserId;

  int listCallCount = 0;
  int createCallCount = 0;
  int updateCallCount = 0;
  int disableCallCount = 0;
  int resetCallCount = 0;

  PersonnelFailure? listFailure;
  PersonnelFailure? loadFailure;
  PersonnelFailure? createFailure;
  PersonnelFailure? updateFailure;
  PersonnelFailure? disableFailure;
  PersonnelFailure? resetFailure;

  /// 系统生成的密码（测试固定值，真实实现由服务端生成）。
  String generatedPassword = 'Init#2026';

  /// 挂起列表读取，用于过期响应 / 并发用例。
  Completer<void>? listGate;
  int gateCallNumber = 1;

  /// 挂起新增，用于「同一动作不重复提交」用例。
  Completer<void>? createGate;

  /// 可单独延迟某个人员的详情读取，用于验证切人后的迟到响应。
  final Map<String, Completer<void>> detailGates = {};

  int _idSeed = 0;

  @override
  Future<PersonnelSlice> listPersonnel({
    required PersonnelQuery query,
    required int offset,
    required int limit,
  }) async {
    listCallCount += 1;
    calls.add('list($offset,$limit)');
    listQueries.add(query);
    final Completer<void>? gate = listGate;
    if (gate != null && listCallCount == gateCallNumber) {
      await gate.future;
    }
    if (listFailure != null) throw listFailure!;

    final List<Personnel> filtered = records
        .where((Personnel person) => _matches(person, query))
        .toList(growable: false);
    if (query.sortBy != null) {
      String sortValue(Personnel p) => switch (query.sortBy!) {
        PersonnelSortColumn.realName => p.name.toLowerCase(),
        PersonnelSortColumn.position => switch (p.position) {
          PositionName.admin => 'ADMIN',
          PositionName.founder => 'FOUNDER',
          PositionName.departmentHead => 'DEPT_HEAD',
          PositionName.teamLead => 'TEAM_LEAD',
          PositionName.staff => 'STAFF',
        },
        PersonnelSortColumn.username => p.username.toLowerCase(),
        PersonnelSortColumn.phone => p.phone.toLowerCase(),
        PersonnelSortColumn.status => p.isDisabled ? 'DISABLED' : 'ENABLED',
      };
      filtered.sort((a, b) {
        final primary = sortValue(a).compareTo(sortValue(b));
        if (primary == 0) return a.id.compareTo(b.id);
        return query.sortDirection == PersonnelSortDirection.desc
            ? -primary
            : primary;
      });
    }
    final int start = offset < 0
        ? 0
        : (offset > filtered.length ? filtered.length : offset);
    final int rawEnd = start + limit;
    final int end = rawEnd > filtered.length ? filtered.length : rawEnd;
    return PersonnelSlice(
      items: filtered.sublist(start, end),
      hasMore: end < filtered.length,
      total: filtered.length,
    );
  }

  @override
  Future<Personnel> loadPersonnel(String userId) async {
    calls.add('load($userId)');
    final gate = detailGates[userId];
    if (gate != null) await gate.future;
    if (loadFailure != null) throw loadFailure!;
    final Personnel? found = _find(userId);
    if (found == null) {
      throw const PersonnelFailure(PersonnelFailureKind.notFound);
    }
    return found;
  }

  int reinstateCallCount = 0;
  @override
  Future<Personnel> reinstatePersonnel(String userId) async {
    reinstateCallCount++;
    calls.add('reinstate($userId)');
    final index = records.indexWhere((p) => p.id == userId);
    if (index < 0) throw const PersonnelFailure(PersonnelFailureKind.notFound);
    final updated = records[index].copyWith(
      status: PersonnelStatus.active,
      position: PositionName.staff,
    );
    records[index] = updated;
    return updated;
  }

  @override
  Future<PersonnelCreation> createPersonnel(PersonnelDraft draft) async {
    createCallCount += 1;
    calls.add('create');
    lastCreateDraft = draft;
    final Completer<void>? gate = createGate;
    if (gate != null) await gate.future;
    if (createFailure != null) throw createFailure!;

    _idSeed += 1;
    final Personnel created = Personnel(
      id: 'u-new-$_idSeed',
      username: draft.username,
      name: draft.name,
      idCard: draft.idCard,
      email: draft.email,
      position: PositionName.staff,
      phone: draft.phone,
      mbti: draft.mbti,
    );
    records.add(created);
    return PersonnelCreation(
      personnel: created,
      credential: OneTimeCredential(
        userId: created.id,
        password: generatedPassword,
      ),
    );
  }

  @override
  Future<Personnel> updatePersonnel({
    required String userId,
    required PersonnelDraft draft,
  }) async {
    updateCallCount += 1;
    calls.add('update($userId)');
    lastUpdateUserId = userId;
    lastUpdateDraft = draft;
    if (updateFailure != null) throw updateFailure!;

    final int index = records.indexWhere(
      (Personnel person) => person.id == userId,
    );
    if (index < 0) {
      throw const PersonnelFailure(PersonnelFailureKind.notFound);
    }
    // 按真实后端语义模拟：电话/邮箱/MBTI 与身份证号留空清除；生日不在写入形状，
    // 服务端保留原值，展示时只从身份证号推导。
    final Personnel updated = records[index].copyWith(
      name: draft.name,
      idCard: draft.idCard,
      email: draft.email,
      phone: draft.phone,
      mbti: draft.mbti,
      clearMbti: draft.mbti == null,
    );
    records[index] = updated;
    return updated;
  }

  @override
  Future<Personnel> disablePersonnel(String userId) async {
    disableCallCount += 1;
    calls.add('disable($userId)');
    lastDisabledUserId = userId;
    if (disableFailure != null) throw disableFailure!;

    final int index = records.indexWhere(
      (Personnel person) => person.id == userId,
    );
    if (index < 0) {
      throw const PersonnelFailure(PersonnelFailureKind.notFound);
    }
    // 离职 = DISABLED + 记录保留，不做物理删除。
    final Personnel updated = records[index].copyWith(
      status: PersonnelStatus.disabled,
    );
    records[index] = updated;
    return updated;
  }

  @override
  Future<OneTimeCredential> resetPersonnelPassword(String userId) async {
    resetCallCount += 1;
    calls.add('reset($userId)');
    lastResetUserId = userId;
    if (resetFailure != null) throw resetFailure!;
    return OneTimeCredential(userId: userId, password: generatedPassword);
  }

  Personnel? _find(String userId) {
    for (final Personnel person in records) {
      if (person.id == userId) return person;
    }
    return null;
  }

  bool _matches(Personnel person, PersonnelQuery query) {
    if (query.statuses.isNotEmpty) {
      if (!query.statuses.contains(person.status)) return false;
    } else if (!query.status.accepts(person.status)) {
      return false;
    }
    if (query.positions.isNotEmpty &&
        !query.positions.contains(person.position)) {
      return false;
    }
    if (!person.name.toLowerCase().contains(
          query.nameContains.trim().toLowerCase(),
        ) ||
        !person.username.toLowerCase().contains(
          query.usernameContains.trim().toLowerCase(),
        ) ||
        !person.phone.toLowerCase().contains(
          query.phoneContains.trim().toLowerCase(),
        )) {
      return false;
    }
    final String keyword = query.normalizedKeyword.toLowerCase();
    if (keyword.isEmpty) return true;
    return person.name.toLowerCase().contains(keyword) ||
        person.username.toLowerCase().contains(keyword) ||
        person.phone.toLowerCase().contains(keyword);
  }
}

/// 管理端操作者（管理员）—— 唯一可以增删改与重置他人密码的职位。
const PersonnelOperator adminViewer = PersonnelOperator(
  id: 'u-admin',
  name: '管理员',
  position: PositionName.admin,
);

/// 已获管理端准入但不是管理员（部门老总）：人员资料只读。
const PersonnelOperator headViewer = PersonnelOperator(
  id: 'u-head',
  name: '部门老总',
  position: PositionName.departmentHead,
);

/// 身份未知（尚未接入会话）。
const PersonnelOperator unknownViewer = PersonnelOperator.unknown();

/// 构造测试人员记录。
Personnel testPersonnel({
  String id = 'u-1',
  String username = '',
  String name = '张三',
  String idCard = '110101199001011237',
  String email = 'zhangsan@example.com',
  DateTime? birthday,
  PositionName position = PositionName.staff,
  String phone = '010-1234 5678',
  MbtiType? mbti,
  PersonnelStatus status = PersonnelStatus.active,
}) {
  return Personnel(
    id: id,
    username: username,
    name: name,
    idCard: idCard,
    email: email,
    birthday: birthday,
    position: position,
    phone: phone,
    mbti: mbti,
    status: status,
  );
}
