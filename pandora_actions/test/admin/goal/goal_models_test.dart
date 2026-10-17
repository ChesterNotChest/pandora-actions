import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/goal/goal_models.dart';
import 'package:pandora_actions/admin/features/goal/goal_repository.dart';

import 'fake_goal_repository.dart';

void main() {
  group('默认未连接后端的端口', () {
    const UnavailableAdminGoalRepository repository =
        UnavailableAdminGoalRepository();

    test('每一个调用都显式失败，不返回空集合或假成功', () async {
      Future<void> expectUnavailable(Future<Object?> Function() action) async {
        await expectLater(
          action(),
          throwsA(
            isA<BackendUnavailableException>().having(
              (BackendUnavailableException e) => e.isUnavailable,
              'isUnavailable',
              isTrue,
            ),
          ),
        );
      }

      await expectUnavailable(repository.loadAccess);
      await expectUnavailable(() => repository.listOngoingGoals());
      await expectUnavailable(() => repository.listArchivedGoals());
      await expectUnavailable(repository.loadDisplayConfig);
      await expectUnavailable(() => repository.createGoal('原文'));
      await expectUnavailable(
        () => repository.updateGoalText(goalId: 'g1', text: '原文'),
      );
      await expectUnavailable(
        () =>
            repository.archiveGoal(goalId: 'g1', displayConfigIds: <String>[]),
      );
      await expectUnavailable(
        () => repository.saveDisplayConfig(<String>['g1']),
      );
    });

    test('对外失败文字为产品口径，可被界面直接展示', () async {
      try {
        await repository.listOngoingGoals();
        fail('必须抛出失败');
      } on BackendUnavailableException catch (error) {
        expect(error.message, BackendUnavailableException.readMessage);
        expect(error.kind, GoalFailureKind.backendUnavailable);
      }
    });

    test('产品提示不暴露实现细节', () {
      const List<String> forbidden = <String>[
        '契约',
        '适配器',
        'OpenAPI',
        'DTO',
        '端口',
        '后端',
        '服务器',
        '路由',
      ];
      for (final String message in <String>[
        BackendUnavailableException.defaultMessage,
        BackendUnavailableException.readMessage,
        BackendUnavailableException.writeMessage,
      ]) {
        for (final String term in forbidden) {
          expect(
            message.contains(term),
            isFalse,
            reason: '「$message」不应包含实现细节「$term」',
          );
        }
      }
    });
  });

  group('目标两态', () {
    test('只有进行中与已归档两个取值，且不是任务状态', () {
      expect(GoalStatus.values, hasLength(2));
      expect(GoalStatus.ongoing.label, '进行中');
      expect(GoalStatus.archived.label, '已归档');
      expect(GoalStatus.ongoing.isOngoing, isTrue);
      expect(GoalStatus.archived.isOngoing, isFalse);
    });
  });

  group('展示配置规则（紧凑前移、不自动补位）', () {
    test('移出后后续条目整体前移且不留空位', () {
      final List<String> ids = <String>['a', 'b', 'c', 'd'];
      expect(GoalDisplayConfigPolicy.without(ids, 'b'), <String>[
        'a',
        'c',
        'd',
      ]);
    });

    test('移出后不会自动补入其它目标', () {
      final List<String> nine = <String>[
        'g1',
        'g2',
        'g3',
        'g4',
        'g5',
        'g6',
        'g7',
        'g8',
        'g9',
        'g10',
      ];
      final List<String> after = GoalDisplayConfigPolicy.without(nine, 'g5');
      expect(after, hasLength(9));
      expect(after, isNot(contains('g5')));
      expect(after.contains('g11'), isFalse);
    });

    test('去重保序并剔除不再可选的目标', () {
      final List<String> sanitized = GoalDisplayConfigPolicy.sanitize(
        <String>['b', 'a', 'b', 'x'],
        selectableIds: <String>{'a', 'b'},
      );
      expect(sanitized, <String>['b', 'a']);
    });

    test('最多十条且不允许重复', () {
      expect(
        GoalDisplayConfigPolicy.isValidSelection(
          List<String>.generate(10, (int i) => 'g$i'),
        ),
        isTrue,
      );
      expect(
        GoalDisplayConfigPolicy.isValidSelection(
          List<String>.generate(11, (int i) => 'g$i'),
        ),
        isFalse,
      );
      expect(
        GoalDisplayConfigPolicy.isValidSelection(<String>['a', 'a']),
        isFalse,
      );
    });

    test('追加新选保持既有顺序且不重复', () {
      expect(
        GoalDisplayConfigPolicy.appendNew(
          <String>['a', 'b'],
          <String>['b', 'c'],
        ),
        <String>['a', 'b', 'c'],
      );
    });

    test('重排把条目移到目标位置，越界返回 null', () {
      expect(
        GoalDisplayConfigPolicy.reorder(<String>['a', 'b', 'c'], 2, 0),
        <String>['c', 'a', 'b'],
      );
      expect(
        GoalDisplayConfigPolicy.reorder(<String>['a', 'b', 'c'], 0, 2),
        <String>['b', 'c', 'a'],
      );
      expect(GoalDisplayConfigPolicy.reorder(<String>['a'], 0, 5), isNull);
      expect(GoalDisplayConfigPolicy.reorder(<String>['a'], -1, 0), isNull);
    });
  });

  group('目标资源权限（展示裁剪，不替代服务端授权）', () {
    test('仅管理员与创始人可增改目标', () {
      expect(GoalPermissionPolicy.roleMayEdit(AdminGoalRole.admin), isTrue);
      expect(GoalPermissionPolicy.roleMayEdit(AdminGoalRole.founder), isTrue);
      expect(
        GoalPermissionPolicy.roleMayEdit(AdminGoalRole.departmentHead),
        isFalse,
      );
      expect(GoalPermissionPolicy.roleMayEdit(AdminGoalRole.teamLead), isFalse);
      expect(GoalPermissionPolicy.roleMayEdit(AdminGoalRole.employee), isFalse);
      expect(GoalPermissionPolicy.roleMayEdit(AdminGoalRole.unknown), isFalse);
    });

    test('五种职位都可查看，未知职位不可查看', () {
      for (final AdminGoalRole role in <AdminGoalRole>[
        AdminGoalRole.admin,
        AdminGoalRole.founder,
        AdminGoalRole.departmentHead,
        AdminGoalRole.teamLead,
        AdminGoalRole.employee,
      ]) {
        expect(GoalPermissionPolicy.roleMayView(role), isTrue, reason: '$role');
      }
      expect(GoalPermissionPolicy.roleMayView(AdminGoalRole.unknown), isFalse);
    });

    test('部门老总即使被上游误报可增改，也不呈现写能力', () {
      const AdminGoalAccess raw = AdminGoalAccess(
        role: AdminGoalRole.departmentHead,
        canView: true,
        canEdit: true,
      );
      final AdminGoalAccess effective = GoalPermissionPolicy.effective(raw);
      expect(effective.canView, isTrue);
      expect(effective.canEdit, isFalse);
    });

    test('身份未确认时不授予任何能力', () {
      final AdminGoalAccess effective = GoalPermissionPolicy.effective(
        const AdminGoalAccess.unknown(),
      );
      expect(effective.canView, isFalse);
      expect(effective.canEdit, isFalse);
      expect(effective.isKnown, isFalse);
    });

    test('查看放行不隐含增改', () {
      const AdminGoalAccess raw = AdminGoalAccess(
        role: AdminGoalRole.employee,
        canView: true,
        canEdit: false,
      );
      final AdminGoalAccess effective = GoalPermissionPolicy.effective(raw);
      expect(effective.canView, isTrue);
      expect(effective.canEdit, isFalse);
    });
  });

  group('原文校验与失败归一化', () {
    test('缺失或全空白的目标原文被拒绝', () {
      expect(GoalTextValidator.validate(null), '请输入目标原文');
      expect(GoalTextValidator.validate('   '), '请输入目标原文');
      expect(GoalTextValidator.validate('有效原文'), isNull);
    });

    test('失败对象原样保留，未知异常不泄漏细节', () {
      const GoalFailure known = GoalFailure(GoalFailureKind.conflict, '提交冲突');
      expect(GoalFailure.from(known), same(known));

      final GoalFailure unknown = GoalFailure.from(StateError('内部细节不应外泄'));
      expect(unknown.kind, GoalFailureKind.unexpected);
      expect(unknown.message.contains('内部细节'), isFalse);
      expect(unknown.message.trim(), isNotEmpty);
    });

    test('视图模型相等性按完整字段比较', () {
      final AdminGoal a = fakeGoal('g1');
      final AdminGoal b = fakeGoal('g1');
      final AdminGoal c = fakeGoal('g1', text: '另一段原文');
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(c));
    });
  });
}
