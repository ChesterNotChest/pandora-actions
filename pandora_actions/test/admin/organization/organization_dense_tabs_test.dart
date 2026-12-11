import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/admin/features/organization/organization_models.dart';
import 'package:pandora_actions/admin/features/organization/organization_placement.dart';
import 'package:pandora_actions/admin/features/organization/widgets/organization_common.dart';

import 'organization_dense_fixture.dart';
import 'organization_test_support.dart';

void main() {
  group('组织目录树局部搜索与密集布局', () {
    Finder search(String scope) => find.byKey(ValueKey('org.search.$scope'));
    Finder stack(String kind, String id) =>
        find.byKey(ValueKey('org.drop.$kind.$id'));
    Finder inStack(String kind, String id, String text) => find.descendant(
      of: stack(kind, id),
      matching: find.byWidgetPredicate((w) => w is Text && w.data == text),
    );
    Future<void> reveal(
      WidgetTester t,
      Finder target, {
      bool up = false,
    }) async {
      for (var i = 0; i < 100 && target.hitTestable().evaluate().isEmpty; i++) {
        await t.sendEventToBinding(
          PointerScrollEvent(
            position: t.getCenter(find.byKey(OrganizationKeys.tree)),
            scrollDelta: Offset(0, up ? -250 : 250),
          ),
        );
        await t.pumpAndSettle();
      }
      expect(target.hitTestable(), findsWidgets);
    }

    Future<void> type(WidgetTester t, String scope, String value) async {
      await reveal(t, search(scope));
      await t.ensureVisible(search(scope));
      await t.enterText(search(scope), value);
      await t.pumpAndSettle();
    }

    Future<void> toggle(
      WidgetTester t,
      String kind,
      String id, {
      bool up = true,
    }) async {
      final item = find.byKey(ValueKey('org.toggle.$kind.$id'));
      await reveal(t, item, up: up);
      await t.tap(item);
      await t.pumpAndSettle();
    }

    testWidgets('默认目录层级树线箭头独立展开及删除回退', (t) async {
      final r = denseOrganizationRepository();
      await pumpOrganizationPage(
        t,
        repository: r,
        size: const Size(1600, 1800),
        adminDensity: true,
      );
      expect(r.overview!.snapshot.directory, hasLength(207));
      for (final id in ['dense-d1', 'dense-d2', 'dense-d3']) {
        final row = find.byKey(ValueKey('org.row.department.$id'));
        await reveal(t, row);
        expect(row, findsOneWidget);
      }
      await reveal(
        t,
        find.byKey(const ValueKey('org.row.department.dense-d1')),
        up: true,
      );
      final department = find.byKey(
        const ValueKey('org.row.department.dense-d1'),
      );
      final team = find.byKey(const ValueKey('org.row.team.dense-d1-t1'));
      final teamSlots = stack('teamMember', 'dense-d1-t1');
      expect(t.getTopLeft(team).dx, greaterThan(t.getTopLeft(department).dx));
      expect(t.getTopLeft(teamSlots).dx, greaterThan(t.getTopLeft(team).dx));
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('org.branch.department.dense-d1')),
          matching: team,
        ),
        findsOneWidget,
      );
      for (final id in ['department.dense-d1', 'team.dense-d1-t1']) {
        final branch = t.widget<Container>(
          find.byKey(ValueKey('org.branch.$id')),
        );
        final border = (branch.decoration! as BoxDecoration).border! as Border;
        expect(border.left.width, greaterThan(0));
        expect(border.left.color.a, greaterThan(0));
      }
      for (final id in [
        'department.slots.dense-d1',
        'team.dense-d1-t1',
        'team.slots.dense-d1-t1',
      ]) {
        final line = find.byKey(ValueKey('org.connector.$id'));
        expect(t.getSize(line).height, 1);
        expect(t.getSize(line).width, greaterThan(0));
        expect(t.widget<ColoredBox>(line).color.a, greaterThan(0));
      }
      PaperGlyph arrow(String kind, String id) => t
          .widget<PaperIconButton>(find.byKey(ValueKey('org.toggle.$kind.$id')))
          .glyph;
      expect(arrow('department', 'dense-d1'), PaperGlyph.chevronDown);
      expect(arrow('team', 'dense-d1-t1'), PaperGlyph.chevronDown);
      final toggleControl = find.byKey(
        const ValueKey('org.toggle.team.dense-d1-t1'),
      );
      expect(t.getSize(toggleControl).height, greaterThanOrEqualTo(44));
      expect(
        t
            .getSize(
              find
                  .descendant(
                    of: toggleControl,
                    matching: find.byType(Container),
                  )
                  .first,
            )
            .height,
        lessThanOrEqualTo(28),
      );
      expect(
        t.widget<PaperIconButton>(toggleControl).semanticLabel,
        contains('收起'),
      );
      expect(stack('teamMember', 'dense-d1-t2'), findsNothing);
      expect(stack('departmentMember', 'dense-d2'), findsNothing);
      await toggle(t, 'team', 'dense-d1-t1');
      expect(teamSlots, findsNothing);
      expect(arrow('team', 'dense-d1-t1'), PaperGlyph.chevronRight);
      expect(stack('departmentMember', 'dense-d1'), findsOneWidget);
      await toggle(t, 'team', 'dense-d1-t2', up: false);
      expect(stack('teamMember', 'dense-d1-t2'), findsOneWidget);
      expect(teamSlots, findsNothing);
      await toggle(t, 'department', 'dense-d1');
      expect(
        find.byKey(const ValueKey('org.row.team.dense-d1-t1')),
        findsNothing,
      );
      expect(arrow('department', 'dense-d1'), PaperGlyph.chevronRight);
      expect(r.moves, isEmpty);
      await toggle(t, 'department', 'dense-d1');
      final old = r.overview!;
      r.overview = OrganizationOverview(
        viewer: old.viewer,
        snapshot: OrganizationSnapshot(
          directory: old.snapshot.directory,
          departments: old.snapshot.departments
              .where((d) => d.id != 'dense-d1')
              .toList(),
        ),
      );
      await t.tap(find.byKey(OrganizationKeys.refresh));
      await t.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('org.row.department.dense-d1')),
        findsNothing,
      );
      expect(stack('departmentMember', 'dense-d2'), findsOneWidget);
      expect(stack('teamMember', 'dense-d2-t1'), findsOneWidget);
      expect(r.moves, isEmpty);
      await t.pumpWidget(const SizedBox());
      await pumpOrganizationPage(
        t,
        repository: denseOrganizationRepository(),
        initialTeamId: 'dense-d3-t2',
        size: const Size(1600, 1800),
      );
      expect(stack('departmentMember', 'dense-d3'), findsOneWidget);
      expect(stack('teamMember', 'dense-d3-t2'), findsOneWidget);
      expect(stack('departmentMember', 'dense-d1'), findsNothing);
      expect(stack('teamMember', 'dense-d3-t1'), findsNothing);
    });

    testWidgets('姓名账号搜索各自独立保留无结果清除与真实负责人', (t) async {
      final r = denseOrganizationRepository();
      final snapshot = r.overview!.snapshot;
      String name(String id) => snapshot.personOf(id)!.name;
      await pumpOrganizationPage(
        t,
        repository: r,
        size: const Size(1600, 1600),
      );
      await toggle(t, 'team', 'dense-d1-t2', up: false);
      await type(t, 'department.dense-d1', 'dense-d1-direct-01');
      expect(
        inStack('departmentMember', 'dense-d1', name('dense-d1-direct-01')),
        findsOneWidget,
      );
      expect(
        inStack('departmentMember', 'dense-d1', name('dense-d1-direct-02')),
        findsNothing,
      );
      expect(find.text('1 / 12'), findsOneWidget);
      expect(
        inStack('teamMember', 'dense-d1-t1', name('dense-d1-t1-02')),
        findsOneWidget,
      );
      expect(
        inStack('departmentLeader', 'dense-d1', name('dense-d1-head')),
        findsOneWidget,
      );
      await type(t, 'team.dense-d1-t1', name('dense-d1-t1-01'));
      expect(
        inStack('teamMember', 'dense-d1-t1', name('dense-d1-t1-01')),
        findsOneWidget,
      );
      expect(
        inStack('teamMember', 'dense-d1-t1', name('dense-d1-t1-02')),
        findsNothing,
      );
      expect(
        inStack('teamMember', 'dense-d1-t2', name('dense-d1-t2-02')),
        findsOneWidget,
      );
      expect(
        inStack('teamLeader', 'dense-d1-t1', name('dense-d1-t1-head')),
        findsOneWidget,
      );
      expect(find.text('1 / 20'), findsOneWidget);
      await type(t, 'pool', 'dense-pool-01');
      expect(
        find.descendant(of: search('pool'), matching: find.text('姓名或账号')),
        findsOneWidget,
      );
      expect(inStack('pool', 'pool', name('dense-pool-01')), findsOneWidget);
      expect(inStack('pool', 'pool', name('dense-pool-02')), findsNothing);
      expect(find.text('1 / 40'), findsOneWidget);
      await toggle(t, 'team', 'dense-d1-t1');
      expect(search('team.dense-d1-t1'), findsNothing);
      await toggle(t, 'team', 'dense-d1-t1');
      expect(
        t.widget<PaperTextField>(search('team.dense-d1-t1')).controller!.text,
        name('dense-d1-t1-01'),
      );
      await toggle(t, 'department', 'dense-d1');
      await toggle(t, 'department', 'dense-d2', up: false);
      expect(
        t
            .widget<PaperTextField>(search('department.dense-d2'))
            .controller!
            .text,
        isEmpty,
      );
      await toggle(t, 'department', 'dense-d2');
      await toggle(t, 'department', 'dense-d1');
      expect(
        t
            .widget<PaperTextField>(search('department.dense-d1'))
            .controller!
            .text,
        'dense-d1-direct-01',
      );
      expect(
        t.widget<PaperTextField>(search('team.dense-d1-t1')).controller!.text,
        name('dense-d1-t1-01'),
      );
      expect(
        t.widget<PaperTextField>(search('pool')).controller!.text,
        'dense-pool-01',
      );
      await type(t, 'team.dense-d1-t1', '没有这个人');
      expect(inStack('teamMember', 'dense-d1-t1', '没有匹配的成员'), findsOneWidget);
      expect(find.text('0 / 20'), findsOneWidget);
      expect(
        inStack('teamLeader', 'dense-d1-t1', name('dense-d1-t1-head')),
        findsOneWidget,
      );
      await t.tap(
        find.byKey(const ValueKey('org.search.clear.team.dense-d1-t1')),
      );
      await t.pumpAndSettle();
      expect(
        inStack('teamMember', 'dense-d1-t1', name('dense-d1-t1-02')),
        findsOneWidget,
      );
      await t.ensureVisible(search('department.dense-d1'));
      await t.tap(
        find.byKey(const ValueKey('org.search.clear.department.dense-d1')),
      );
      await t.pumpAndSettle();
      expect(
        inStack('departmentMember', 'dense-d1', name('dense-d1-direct-02')),
        findsOneWidget,
      );
      await t.ensureVisible(search('pool'));
      await t.tap(find.byKey(const ValueKey('org.search.clear.pool')));
      await t.pumpAndSettle();
      expect(inStack('pool', 'pool', name('dense-pool-02')), findsOneWidget);
      expect(r.moves, isEmpty);
    });

    testWidgets('每层分别支持姓名账号和无结果提示', (t) async {
      final r = denseOrganizationRepository();
      await pumpOrganizationPage(
        t,
        repository: r,
        size: const Size(1600, 1800),
      );
      for (final scope in [
        (
          'department.dense-d1',
          'departmentMember',
          'dense-d1',
          'dense-d1-direct-01',
        ),
        ('team.dense-d1-t1', 'teamMember', 'dense-d1-t1', 'dense-d1-t1-01'),
        ('pool', 'pool', 'pool', 'dense-pool-01'),
      ]) {
        final person = r.overview!.snapshot.personOf(scope.$4)!;
        for (final query in [person.name, person.username]) {
          await type(t, scope.$1, query);
          expect(inStack(scope.$2, scope.$3, person.name), findsOneWidget);
          final cards = find.descendant(
            of: stack(scope.$2, scope.$3),
            matching: find.byType(Draggable<OrgPerson>),
          );
          expect(cards, findsOneWidget);
        }
        await type(t, scope.$1, '不存在的姓名或账号');
        expect(inStack(scope.$2, scope.$3, '没有匹配的成员'), findsOneWidget);
        expect(
          find.descendant(
            of: stack(scope.$2, scope.$3),
            matching: find.byType(Draggable<OrgPerson>),
          ),
          findsNothing,
        );
        await t.tap(find.byKey(ValueKey('org.search.clear.${scope.$1}')));
        await t.pumpAndSettle();
        expect(
          find.descendant(
            of: stack(scope.$2, scope.$3),
            matching: find.byType(Draggable<OrgPerson>),
          ),
          findsWidgets,
        );
      }
      expect(r.moves, isEmpty);
    });

    testWidgets('收起的部门目录接收普通成员并刷新真实快照', (t) async {
      final r = denseOrganizationRepository();
      final person = r.overview!.snapshot.personOf('dense-pool-01')!;
      final leader = r.overview!.snapshot.departmentOf('dense-d2')!.leader!.id;
      await pumpOrganizationPage(
        t,
        repository: r,
        size: const Size(1600, 1600),
      );
      await type(t, 'pool', person.username);
      final source = find.text(person.name).hitTestable();
      final target = find.byKey(
        const ValueKey('org.header.departmentMember.dense-d2'),
      );
      await reveal(t, target);
      await t.dragFrom(
        t.getCenter(source),
        t.getCenter(target) - t.getCenter(source),
      );
      await t.pumpAndSettle();
      expect(r.moves, hasLength(1));
      expect(r.moves.single.$2.kind, OrgPlacementKind.departmentMember);
      expect(r.moves.single.$2.organizationId, 'dense-d2');
      expect(
        r.overview!.snapshot.personOf(person.id)!.departmentId,
        'dense-d2',
      );
      expect(r.overview!.snapshot.departmentOf('dense-d2')!.leader!.id, leader);
      expect(r.loadCount, 2);
      await toggle(t, 'department', 'dense-d2');
      expect(
        inStack('departmentMember', 'dense-d2', person.name),
        findsOneWidget,
      );
      expect(find.byType(AlertDialog), findsNothing);
    });

    for (final setting in [
      (const Size(1600, 1100), 1.0),
      (const Size(1024, 768), 1.0),
      (const Size(800, 600), 1.5),
      (const Size(390, 780), 2.0),
    ]) {
      testWidgets('207人员紧凑换行 ${setting.$1} scale=${setting.$2}', (t) async {
        final r = denseOrganizationRepository();
        await pumpOrganizationPage(
          t,
          repository: r,
          size: setting.$1,
          textScale: setting.$2,
        );
        expect(t.takeException(), isNull);
        final people = r.overview!.snapshot
            .teamOf('dense-d1-t1')!
            .members
            .where((p) => p.position == OrgPosition.employee)
            .toList();
        final card = find.ancestor(
          of: find.text(people.first.name),
          matching: find.byType(Draggable<OrgPerson>),
        );
        await reveal(t, find.text(people.first.name));
        expect(t.takeException(), isNull);
        expect(t.getSize(card).width, lessThanOrEqualTo(140));
        if (setting.$1.width >= 1000) {
          expect(
            t.getTopLeft(find.text(people[0].name)).dy,
            closeTo(t.getTopLeft(find.text(people[1].name)).dy, 1),
          );
          expect(
            t.getTopLeft(find.text(people[1].name)).dx,
            greaterThan(t.getTopLeft(find.text(people[0].name)).dx),
          );
          expect(
            t.getTopLeft(find.text(people.last.name)).dy,
            greaterThan(t.getTopLeft(find.text(people.first.name)).dy),
          );
        }
        expect(r.overview!.snapshot.directory, hasLength(207));
        expect(r.moves, isEmpty);
      });
    }
  });
}
