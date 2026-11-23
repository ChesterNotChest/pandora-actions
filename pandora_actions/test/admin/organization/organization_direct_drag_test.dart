import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/organization/organization_models.dart';
import 'package:pandora_actions/admin/features/organization/organization_placement.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';

import 'organization_test_support.dart';

void main() {
  group('直接拖动组织树', () {
    Future<void> mount(WidgetTester t, BoardPlacementRepository r) =>
        pumpOrganizationPage(t, repository: r, size: const Size(1600, 1800));
    Future<void> move(WidgetTester t, String name, String key) async {
      final source = find.text(name).hitTestable().first;
      final target = find.byKey(ValueKey(key));
      await t.ensureVisible(target);
      await t.pumpAndSettle();
      await t.dragFrom(
        t.getCenter(source),
        t.getCenter(target) - t.getCenter(source),
      );
      await t.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
    }

    testWidgets('请求等待时显示处理中，成功后才更新位置', (t) async {
      final r = _DelayedPlacementRepository();
      await mount(t, r);
      await move(t, personNoDepartment.name, 'org.header.departmentMember.d1');
      expect(find.text('正在处理，请稍候…'), findsOneWidget);
      expect(find.text('人员位置已更新。'), findsNothing);
      expect(
        r.overview!.snapshot.personOf(personNoDepartment.id)!.departmentId,
        isNull,
      );
      r.release.complete();
      await t.pumpAndSettle();
      expect(find.text('人员位置已更新。'), findsOneWidget);
      expect(
        r.overview!.snapshot.personOf(personNoDepartment.id)!.departmentId,
        'd1',
      );
    });

    testWidgets('成功提示位于视口顶部并可关闭，主体位置不变', (t) async {
      final r = BoardPlacementRepository();
      await mount(t, r);
      final tree = find.byKey(const ValueKey('org.drop.departmentMember.d1'));
      final before = t.getTopLeft(tree);
      await move(t, personNoDepartment.name, 'org.header.departmentMember.d1');
      final feedback = find.byKey(const ValueKey('org.feedback'));
      expect(feedback, findsOneWidget);
      expect(t.getTopLeft(feedback).dy, closeTo(25, 1));
      expect(t.getTopLeft(tree), before);
      await t.tap(find.byTooltip('关闭提示'));
      await t.pump();
      expect(find.byKey(const ValueKey('org.feedback')), findsNothing);
    });

    testWidgets('嵌套层级与同人部门团队跨部门回池', (t) async {
      final r = BoardPlacementRepository();
      await mount(t, r);
      expect(find.text('用户池'), findsOneWidget);
      expect(find.text('创始人和管理员'), findsOneWidget);
      expect(
        t.getTopLeft(find.text(teamA.name)).dx,
        greaterThan(t.getTopLeft(find.text(departmentD1.name)).dx),
      );
      for (final key in [
        'departmentLeader.d1',
        'departmentMember.d1',
        'teamLeader.t1',
        'teamMember.t1',
      ]) {
        expect(find.byKey(ValueKey('org.drop.$key')), findsOneWidget);
      }
      for (final name in [personAdmin.name, personFounder.name]) {
        expect(
          t
              .element(find.text(name))
              .findAncestorWidgetOfExactType<Draggable<OrgPerson>>(),
          isNull,
        );
      }
      final leader = r.overview!.snapshot.departmentOf('d1')!.leader!.id;
      await move(t, personNoDepartment.name, 'org.header.departmentMember.d1');
      expect(r.moves, hasLength(1));
      expect(r.moves.last.$2.kind, OrgPlacementKind.departmentMember);
      expect(
        r.overview!.snapshot.personOf(personNoDepartment.id)!.departmentId,
        'd1',
      );
      expect(r.loadCount, 2);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('org.drop.departmentMember.d1')),
          matching: find.text(personNoDepartment.name),
        ),
        findsOneWidget,
      );
      await move(t, personNoDepartment.name, 'org.header.teamMember.t1');
      expect(r.moves, hasLength(2));
      expect(r.moves.last.$2.kind, OrgPlacementKind.teamMember);
      expect(
        r.overview!.snapshot.personOf(personNoDepartment.id)!.departmentId,
        'd1',
      );
      expect(
        r.overview!.snapshot.personOf(personNoDepartment.id)!.teamId,
        't1',
      );
      expect(r.overview!.snapshot.departmentOf('d1')!.leader!.id, leader);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('org.drop.teamMember.t1')),
          matching: find.text(personNoDepartment.name),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('org.drop.departmentLeader.d1')),
          matching: find.text(personDeptHead.name),
        ),
        findsOneWidget,
      );
      await move(t, personNoDepartment.name, 'org.header.departmentMember.d2');
      expect(r.moves, hasLength(3));
      expect(
        r.overview!.snapshot.personOf(personNoDepartment.id)!.departmentId,
        'd2',
      );
      expect(
        r.overview!.snapshot.personOf(personNoDepartment.id)!.teamId,
        isNull,
      );
      await t.tap(find.byKey(const ValueKey('org.toggle.department.d2')));
      await t.pumpAndSettle();
      await move(t, personNoDepartment.name, 'org.drop.pool.pool');
      expect(r.moves, hasLength(4));
      final person = r.overview!.snapshot.personOf(personNoDepartment.id)!;
      expect(person.departmentId, isNull);
      expect(person.teamId, isNull);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('org.drop.pool.pool')),
          matching: find.text(personNoDepartment.name),
        ),
        findsOneWidget,
      );
      expect(r.loadCount, 5);
    });
    testWidgets('任命与拖出负责人及失败保留人数槽位', (t) async {
      final r = BoardPlacementRepository();
      await mount(t, r);
      await move(t, personNoDepartment.name, 'org.drop.departmentLeader.d1');
      expect(r.moves.single.$2.kind, OrgPlacementKind.departmentLeader);
      expect(
        r.overview!.snapshot.departmentOf('d1')!.leader!.id,
        personNoDepartment.id,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('org.drop.departmentLeader.d1')),
          matching: find.text(personNoDepartment.name),
        ),
        findsOneWidget,
      );
      await move(t, personNoDepartment.name, 'org.drop.pool.pool');
      expect(r.moves, hasLength(2));
      expect(r.overview!.snapshot.departmentOf('d1')!.leader, isNull);
      expect(
        r.overview!.snapshot.personOf(personNoDepartment.id)!.departmentId,
        isNull,
      );
      expect(
        r.overview!.snapshot.personOf(personNoDepartment.id)!.teamId,
        isNull,
      );
      final before = r.overview;
      final count = before!.snapshot.departmentOf('d1')!.memberCount;
      r.mutationError = AppFailure.forbidden(message: '人员已变动，请刷新后重试');
      await move(t, personNoDepartment.name, 'org.drop.departmentLeader.d1');
      expect(r.overview, same(before));
      expect(r.overview!.snapshot.departmentOf('d1')!.memberCount, count);
      expect(r.overview!.snapshot.departmentOf('d1')!.leader, isNull);
      expect(find.textContaining('人员已变动'), findsWidgets);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('org.drop.pool.pool')),
          matching: find.text(personNoDepartment.name),
        ),
        findsOneWidget,
      );
    });
    testWidgets('空白取消团队成员移出与源负责人限制', (t) async {
      final r = BoardPlacementRepository()
        ..overview = overviewFixture(viewer: teamLeaderViewer);
      await mount(t, r);
      final source = find.text(personMember1.name).hitTestable().first;
      final before = r.overview;
      await t.dragFrom(
        t.getCenter(source),
        Offset(0, 10 - t.getCenter(source).dy),
      );
      await t.pumpAndSettle();
      expect(r.moves, isEmpty);
      expect(r.overview, same(before));
      await move(t, personLead1.name, 'org.drop.departmentMember.d1');
      expect(r.moves, isEmpty);
      expect(r.overview!.snapshot.teamOf('t1')!.leader!.id, personLead1.id);
      await move(t, personMember1.name, 'org.drop.departmentMember.d1');
      expect(r.moves.single.$2.kind, OrgPlacementKind.teamRemoval);
      expect(
        r.overview!.snapshot.personOf(personMember1.id)!.departmentId,
        'd1',
      );
      expect(r.overview!.snapshot.personOf(personMember1.id)!.teamId, isNull);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('org.drop.departmentMember.d1')),
          matching: find.text(personMember1.name),
        ),
        findsOneWidget,
      );
    });
    testWidgets('无维护资格无投放目标与受限移动拒绝', (t) async {
      final r = BoardPlacementRepository()
        ..overview = overviewFixture(viewer: employeeViewer);
      await mount(t, r);
      expect(find.byType(DragTarget<OrgPerson>), findsNothing);
      await move(t, personMember1.name, 'org.drop.departmentMember.d1');
      await move(t, personLead1.name, 'org.drop.pool.pool');
      expect(r.moves, isEmpty);
      expect(r.overview!.snapshot.personOf(personMember1.id)!.teamId, 't1');
      expect(r.overview!.snapshot.teamOf('t1')!.leader!.id, personLead1.id);
    });
  });
}

class _DelayedPlacementRepository extends BoardPlacementRepository {
  final Completer<void> release = Completer<void>();
  @override
  Future<void> placePerson(String id, OrgPlacement target) async {
    await release.future;
    await super.placePerson(id, target);
  }
}
