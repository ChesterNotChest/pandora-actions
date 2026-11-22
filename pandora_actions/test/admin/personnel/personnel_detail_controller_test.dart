import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/personnel/personnel_detail_controller.dart';
import 'package:pandora_actions/admin/features/personnel/personnel_models.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import 'support/fake_personnel_repository.dart';
import '../organization/organization_test_support.dart' as org;

import 'package:pandora_actions/admin/features/personnel/personnel_affiliation_controller.dart';

void main() {
  test('创始人管理员不能办理离职', () async {
    for (final role in [PositionName.admin, PositionName.founder]) {
      final repository = FakePersonnelRepository(
        records: [testPersonnel(position: role)],
      );
      final controller = PersonnelDetailController(
        repository: repository,
        access: PersonnelAccess.forOperator(adminViewer),
      );
      await controller.load('u-1');
      expect(controller.canDisable, isFalse);
      expect(await controller.disable(), isFalse);
      expect(repository.disableCallCount, 0);
      expect(controller.personnel!.status, PersonnelStatus.active);
      controller.dispose();
    }
  });

  test('单值归属与负责人槽', () {
    final member = PersonnelAffiliation.fromOverview(
      userId: 'u-m1',
      overview: org.overviewFixture(),
    );
    expect(member.departments.map((d) => d.id), ['d1']);
    expect(member.teamsJoined.map((t) => t.id), ['t1']);
    expect(member.teamsLed, isEmpty);
    final leader = PersonnelAffiliation.fromOverview(
      userId: 'u-lead1',
      overview: org.overviewFixture(),
    );
    expect(leader.teamsLed.map((t) => t.id), ['t1']);
    expect(leader.person.departmentId, 'd1');
    expect(leader.person.teamId, 't1');
  });

  PersonnelDetailController build(
    FakePersonnelRepository repository, {
    PersonnelAccess? access,
  }) => PersonnelDetailController(
    repository: repository,
    access: access ?? PersonnelAccess.forOperator(adminViewer),
  );

  group('读取', () {
    test('读取成功进入就绪态', () async {
      final FakePersonnelRepository repository = FakePersonnelRepository(
        records: <Personnel>[testPersonnel(id: 'u-1', name: '张三')],
      );
      final PersonnelDetailController controller = build(repository);
      addTearDown(controller.dispose);

      await controller.load('u-1');

      expect(controller.phase, AsyncPhase.ready);
      expect(controller.personnel?.name, '张三');
      expect(controller.errorMessage, isNull);
    });

    test('读取失败如实呈现，不伪造资料', () async {
      final FakePersonnelRepository repository = FakePersonnelRepository()
        ..loadFailure = const PersonnelFailure(
          PersonnelFailureKind.backendUnavailable,
        );
      final PersonnelDetailController controller = build(repository);
      addTearDown(controller.dispose);

      await controller.load('u-1');

      expect(controller.phase, AsyncPhase.failed);
      expect(controller.personnel, isNull);
      expect(controller.errorMessage, contains('暂时无法访问人员数据'));
    });

    test('无权限读取进入权限态且文案统一', () async {
      final FakePersonnelRepository repository = FakePersonnelRepository()
        ..loadFailure = const PersonnelFailure(PersonnelFailureKind.forbidden);
      final PersonnelDetailController controller = build(repository);
      addTearDown(controller.dispose);

      await controller.load('u-1');

      expect(controller.phase, AsyncPhase.denied);
      expect(controller.errorMessage, '没有执行该操作的权限。');
    });

    test('迟到的旧响应不回写当前资料', () async {
      final _GatedLoadRepository repository = _GatedLoadRepository();
      final PersonnelDetailController controller = build(repository);
      addTearDown(controller.dispose);

      final Future<void> stale = controller.load('u-a');
      await controller.load('u-b');
      expect(controller.personnel?.name, '乙');

      repository.gate.complete();
      await stale;

      expect(controller.personnel?.name, '乙', reason: '旧世代响应必须丢弃');
    });

    test('重试重新读取', () async {
      final FakePersonnelRepository repository = FakePersonnelRepository(
        records: <Personnel>[testPersonnel(id: 'u-1')],
      )..loadFailure = const PersonnelFailure(PersonnelFailureKind.timeout);
      final PersonnelDetailController controller = build(repository);
      addTearDown(controller.dispose);

      await controller.load('u-1');
      expect(controller.phase, AsyncPhase.failed);

      repository.loadFailure = null;
      await controller.retry();

      expect(controller.phase, AsyncPhase.ready);
      expect(controller.personnel, isNotNull);
    });
  });

  group('离职（DISABLED，记录保留）', () {
    test('管理员离职成功后记录仍在且状态为已离职', () async {
      final FakePersonnelRepository repository = FakePersonnelRepository(
        records: <Personnel>[testPersonnel(id: 'u-1')],
      );
      final PersonnelDetailController controller = build(repository);
      addTearDown(controller.dispose);
      await controller.load('u-1');

      final bool ok = await controller.disable();

      expect(ok, isTrue);
      expect(controller.personnel?.status, PersonnelStatus.disabled);
      expect(controller.personnel?.isDisabled, isTrue);
      expect(repository.records.length, 1, reason: '离职不得删除记录');
      expect(repository.lastDisabledUserId, 'u-1');
      expect(repository.disableCallCount, 1);
    });

    test('离职失败不改变本地资料，也不假装成功', () async {
      final FakePersonnelRepository repository =
          FakePersonnelRepository(
              records: <Personnel>[testPersonnel(id: 'u-1')],
            )
            ..disableFailure = const PersonnelFailure(
              PersonnelFailureKind.stateConflict,
            );
      final PersonnelDetailController controller = build(repository);
      addTearDown(controller.dispose);
      await controller.load('u-1');

      final bool ok = await controller.disable();

      expect(ok, isFalse);
      expect(controller.personnel?.isDisabled, isFalse);
      expect(controller.errorMessage, contains('刷新后重试'));
    });

    test('非管理员离职被拦截且不调用 repository', () async {
      final FakePersonnelRepository repository = FakePersonnelRepository(
        records: <Personnel>[testPersonnel(id: 'u-1')],
      );
      final PersonnelDetailController controller = build(
        repository,
        access: PersonnelAccess.forOperator(headViewer),
      );
      addTearDown(controller.dispose);
      await controller.load('u-1');

      final bool ok = await controller.disable();

      expect(ok, isFalse);
      expect(repository.disableCallCount, 0);
      expect(controller.failure?.kind, PersonnelFailureKind.forbidden);
    });
  });

  group('重置密码（独立授权动作）', () {
    test('管理员重置成功后返回一次性新密码', () async {
      final FakePersonnelRepository repository = FakePersonnelRepository(
        records: <Personnel>[testPersonnel(id: 'u-1')],
      )..generatedPassword = 'Reset#2026';
      final PersonnelDetailController controller = build(repository);
      addTearDown(controller.dispose);
      await controller.load('u-1');

      final OneTimeCredential? credential = await controller.resetPassword();

      expect(credential, isNotNull);
      expect(credential!.password, 'Reset#2026');
      expect(credential.userId, 'u-1');
      expect(repository.resetCallCount, 1);
      expect(controller.personnel?.id, 'u-1', reason: '重置不改写资料字段');
    });

    test('重置失败不交付任何密码', () async {
      final FakePersonnelRepository repository =
          FakePersonnelRepository(
              records: <Personnel>[testPersonnel(id: 'u-1')],
            )
            ..resetFailure = const PersonnelFailure(
              PersonnelFailureKind.internalError,
            );
      final PersonnelDetailController controller = build(repository);
      addTearDown(controller.dispose);
      await controller.load('u-1');

      expect(await controller.resetPassword(), isNull);
      expect(controller.errorMessage, contains('服务暂时不可用'));
    });

    test('非管理员既不获得入口也不获得凭据', () async {
      final FakePersonnelRepository repository = FakePersonnelRepository(
        records: <Personnel>[testPersonnel(id: 'u-1')],
      );
      final PersonnelDetailController controller = build(
        repository,
        access: PersonnelAccess.forOperator(headViewer),
      );
      addTearDown(controller.dispose);
      await controller.load('u-1');

      expect(controller.canResetOthersPassword, isFalse);
      expect(await controller.resetPassword(), isNull);
      expect(repository.resetCallCount, 0);
      expect(controller.failure?.kind, PersonnelFailureKind.forbidden);
    });
  });

  group('资料同步', () {
    test('编辑结果直接同步详情', () async {
      final FakePersonnelRepository repository = FakePersonnelRepository(
        records: <Personnel>[testPersonnel(id: 'u-1', name: '张三')],
      );
      final PersonnelDetailController controller = build(repository);
      addTearDown(controller.dispose);
      await controller.load('u-1');

      controller.replace(
        testPersonnel(id: 'u-1', name: '张三丰', birthday: DateTime(1982, 6, 6)),
      );

      expect(controller.personnel?.name, '张三丰');
      expect(controller.personnel?.birthday, DateTime(1982, 6, 6));
      expect(controller.phase, AsyncPhase.ready);
    });
  });
}

/// 第一次读取挂起，用于验证旧世代响应被丢弃。
class _GatedLoadRepository extends FakePersonnelRepository {
  _GatedLoadRepository()
    : super(
        records: <Personnel>[
          testPersonnel(id: 'u-a', name: '甲'),
          testPersonnel(id: 'u-b', name: '乙'),
        ],
      );

  final Completer<void> gate = Completer<void>();
  bool _gated = false;

  @override
  Future<Personnel> loadPersonnel(String userId) async {
    if (!_gated) {
      _gated = true;
      await gate.future;
    }
    return super.loadPersonnel(userId);
  }
}
