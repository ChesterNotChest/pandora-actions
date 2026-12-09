import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/personnel/personnel_list_controller.dart';
import 'package:pandora_actions/admin/features/personnel/personnel_models.dart';
import 'package:pandora_actions/admin/features/personnel/widgets/personnel_list_view.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/core/ui/paper_density.dart';

import 'support/fake_personnel_repository.dart';

void main() {
  testWidgets('顶层人员读取失败可重试恢复', (tester) async {
    final repository = FakePersonnelRepository();
    final controller = PersonnelListController(
      repository: repository,
      access: PersonnelAccess.forOperator(adminViewer),
    )..rootFailure = const PersonnelFailure(PersonnelFailureKind.timeout);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AnimatedBuilder(
            animation: controller,
            builder: (context, _) => PersonnelRootSection(
              controller: controller,
              onOpenDetail: (_) async {},
            ),
          ),
        ),
      ),
    );
    final retry = find.widgetWithText(PaperButton, '顶层人员读取失败，重试');
    expect(retry, findsOneWidget);
    await tester.tap(retry);
    await tester.pumpAndSettle();
    expect(controller.rootFailure, isNull);
    expect(retry, findsNothing);
  });

  testWidgets('五列表头排序三态切换，其他条件驻留并回到首批', (tester) async {
    final repository = FakePersonnelRepository(
      records: [
        testPersonnel(
          id: '1',
          name: '张三',
          username: 'alice',
          phone: '13800138000',
        ),
        testPersonnel(
          id: '2',
          name: '张四',
          username: 'alice2',
          phone: '13800138001',
        ),
      ],
    );
    final controller = PersonnelListController(
      repository: repository,
      access: PersonnelAccess.forOperator(adminViewer),
      pageSize: 1,
      query: const PersonnelQuery(
        keyword: '张',
        positions: {PositionName.staff},
      ),
    )..setVisible(true);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topCenter,
            child: SizedBox(
              width: 800,
              child: AnimatedBuilder(
                animation: controller,
                builder: (context, _) =>
                    PersonnelTableHeader(controller: controller),
              ),
            ),
          ),
        ),
      ),
    );
    await controller.loadInitialIfNeeded();
    await tester.pumpAndSettle();
    for (final column in PersonnelSortColumn.values) {
      final button = find.byKey(Key('personnel-sort-${column.name}'));
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(controller.query.sortBy, column);
      expect(controller.query.sortDirection, PersonnelSortDirection.asc);
      expect(controller.query.keyword, '张');
      expect(controller.query.positions, {PositionName.staff});
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(controller.query.sortDirection, PersonnelSortDirection.desc);
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(controller.query.sortBy, isNull);
    }
    expect(
      repository.calls.where((call) => call.startsWith('list(')),
      everyElement('list(0,1)'),
    );
  });

  testWidgets('多列筛选组合保留，超限输入不请求', (tester) async {
    final repository = FakePersonnelRepository(
      records: [
        testPersonnel(
          id: '1',
          name: '张三',
          username: 'alpha',
          phone: '13800138000',
        ),
      ],
    );
    final controller = PersonnelListController(
      repository: repository,
      access: PersonnelAccess.forOperator(adminViewer),
    )..setVisible(true);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topCenter,
            child: SizedBox(
              width: 800,
              child: AnimatedBuilder(
                animation: controller,
                builder: (context, _) =>
                    PersonnelTableHeader(controller: controller),
              ),
            ),
          ),
        ),
      ),
    );
    await controller.loadInitialIfNeeded();
    await tester.pumpAndSettle();
    for (final entry in [
      ('realName', '张'),
      ('username', 'alpha'),
      ('phone', '138'),
    ]) {
      await tester.tap(find.byKey(Key('personnel-filter-${entry.$1}')));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(PaperTextField),
        ),
        findsOneWidget,
      );
      expect(
        tester.widget<TextField>(find.byType(TextField)).autofocus,
        isTrue,
      );
      await tester.enterText(find.byType(TextField), entry.$2);
      await tester.tap(find.text('应用'));
      await tester.pumpAndSettle();
    }
    expect(controller.query.nameContains, '张');
    expect(controller.query.usernameContains, 'alpha');
    expect(controller.query.phoneContains, '138');
    await tester.tap(find.byKey(const Key('personnel-filter-position')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('员工'));
    await tester.tap(find.text('团队长'));
    await tester.tap(find.text('应用'));
    await tester.pumpAndSettle();
    expect(controller.query.positions, {
      PositionName.staff,
      PositionName.teamLead,
    });
    await tester.tap(find.byKey(const Key('personnel-filter-status')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('在职'));
    await tester.tap(find.text('已离职'));
    await tester.tap(find.text('应用'));
    await tester.pumpAndSettle();
    expect(controller.query.statuses, {
      PersonnelStatus.active,
      PersonnelStatus.disabled,
    });
    expect(controller.total, 1);
    for (final column in PersonnelSortColumn.values) {
      final PaperIconButton filter = tester.widget<PaperIconButton>(
        find.byKey(Key('personnel-filter-${column.name}')),
      );
      expect(filter.glyph, PaperGlyph.filter);
      expect(
        filter.color,
        isNotNull,
        reason: '已生效筛选的图标使用强调色',
      );
    }
    for (final column in PersonnelSortColumn.values) {
      final button = find.byKey(Key('personnel-sort-${column.name}'));
      for (final direction in [
        PersonnelSortDirection.asc,
        PersonnelSortDirection.desc,
      ]) {
        await tester.tap(button);
        await tester.pumpAndSettle();
        expect(controller.query.sortBy, column);
        expect(controller.query.sortDirection, direction);
        expect(controller.query.nameContains, '张');
        expect(controller.query.usernameContains, 'alpha');
        expect(controller.query.phoneContains, '138');
        expect(controller.query.positions, {
          PositionName.staff,
          PositionName.teamLead,
        });
        expect(controller.query.statuses, {
          PersonnelStatus.active,
          PersonnelStatus.disabled,
        });
        expect(controller.total, 1);
      }
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(controller.query.sortBy, isNull);
    }
    final calls = repository.listCallCount;
    await tester.tap(find.byKey(const Key('personnel-filter-realName')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '字' * 33);
    await tester.tap(find.text('应用'));
    await tester.pumpAndSettle();
    expect(find.text('最多 32 个字符'), findsOneWidget);
    expect(repository.listCallCount, calls);
    expect(controller.query.nameContains, '张');
    await tester.tap(find.text('清除此列'));
    await tester.pumpAndSettle();
    expect(controller.query.nameContains, isEmpty);
    expect(controller.query.usernameContains, 'alpha');
    expect(controller.query.positions, {
      PositionName.staff,
      PositionName.teamLead,
    });
    expect(controller.query.statuses, {
      PersonnelStatus.active,
      PersonnelStatus.disabled,
    });
    for (final entry in [('username', 65), ('phone', 33)]) {
      final before = repository.listCallCount;
      await tester.tap(find.byKey(Key('personnel-filter-${entry.$1}')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'x' * entry.$2);
      await tester.tap(find.text('应用'));
      await tester.pumpAndSettle();
      expect(find.text('最多 ${entry.$2 - 1} 个字符'), findsOneWidget);
      expect(repository.listCallCount, before);
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
    }
  });

  test('字面筛选空结果与失败分开，重试保留条件', () async {
    final repository = FakePersonnelRepository(
      records: [
        testPersonnel(id: '1', name: '张三', username: 'a%_b'),
        testPersonnel(id: '2', name: '李四', username: 'aXYb'),
      ],
    );
    final controller = PersonnelListController(
      repository: repository,
      access: PersonnelAccess.forOperator(adminViewer),
    )..setVisible(true);
    addTearDown(controller.dispose);
    await controller.applyQuery(const PersonnelQuery(usernameContains: '%_'));
    expect(controller.items.map((p) => p.id), ['1']);
    expect(controller.total, 1);
    await controller.applyQuery(
      const PersonnelQuery(usernameContains: 'missing'),
    );
    expect(controller.phase, AsyncPhase.empty);
    repository.listFailure = const PersonnelFailure(
      PersonnelFailureKind.backendUnavailable,
    );
    await controller.applyQuery(const PersonnelQuery(usernameContains: '%_'));
    expect(controller.phase, AsyncPhase.failed);
    expect(controller.query.usernameContains, '%_');
    repository.listFailure = null;
    await controller.retry();
    expect(controller.items.map((p) => p.id), ['1']);
    expect(controller.query.usernameContains, '%_');
  });

  test('组合条件指纹保留其它列，集合顺序不影响相等性', () {
    const query = PersonnelQuery(
      keyword: '  张  ',
      nameContains: ' 张 ',
      positions: {PositionName.staff, PositionName.teamLead},
      statuses: {PersonnelStatus.active, PersonnelStatus.disabled},
      sortBy: PersonnelSortColumn.realName,
      sortDirection: PersonnelSortDirection.asc,
    );
    final same = query.copyWith(
      keyword: '张',
      nameContains: '张',
      positions: {PositionName.teamLead, PositionName.staff},
      statuses: {PersonnelStatus.disabled, PersonnelStatus.active},
    );
    expect(query, same);
    expect(query.hashCode, same.hashCode);
    final changed = query.copyWith(phoneContains: '138');
    expect(changed.positions, query.positions);
    expect(changed.statuses, query.statuses);
    expect(changed.sortBy, query.sortBy);
    expect(changed, isNot(query));
    expect(changed.copyWith(clearSort: true).sortBy, isNull);
  });

  test('输入限制按去空白后的 Unicode 码点计算', () {
    expect(PersonnelQuery(nameContains: '😀' * 32).isValid, isTrue);
    expect(PersonnelQuery(nameContains: '😀' * 33).isValid, isFalse);
    expect(PersonnelQuery(keyword: 'x' * 129).isValid, isFalse);
    expect(
      const PersonnelQuery(sortBy: PersonnelSortColumn.phone).isValid,
      isFalse,
    );
  });

  testWidgets('表头筛选图标使用共享密度且命中足够', (tester) async {
    final controller = PersonnelListController(
      repository: FakePersonnelRepository(),
      access: PersonnelAccess.forOperator(adminViewer),
    )..setVisible(true);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      PaperDensityScope(
        density: const PaperDensity(),
        child: MaterialApp(
          home: Scaffold(
            body: Align(
              alignment: Alignment.topCenter,
              child: SizedBox(
                width: 800,
                child: AnimatedBuilder(
                  animation: controller,
                  builder: (context, _) =>
                      PersonnelTableHeader(controller: controller),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (final column in PersonnelSortColumn.values) {
      final Finder filter = find.byKey(
        Key('personnel-filter-${column.name}'),
      );
      expect(filter, findsOneWidget);
      expect(tester.getSize(filter).height, greaterThanOrEqualTo(44));
      expect(
        tester
            .getSize(
              find
                  .descendant(of: filter, matching: find.byType(Container))
                  .first,
            )
            .height,
        lessThanOrEqualTo(28),
      );
      expect(
        tester.widget<PaperIconButton>(filter).glyph,
        PaperGlyph.filter,
      );
    }
  });
}
