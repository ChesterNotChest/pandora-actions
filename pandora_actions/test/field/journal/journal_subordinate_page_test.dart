import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:pandora_actions/field/features/journal/domain/journal_failure.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_subordinate.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_page.dart';
import 'package:pandora_actions/field/features/journal/state/journal_subordinate_controller.dart';
import 'package:pandora_actions/field/features/journal/journal_navigator.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_subordinate_page.dart';
import 'package:pandora_actions/field/navigation/field_page_visibility.dart';

import 'support/journal_test_support.dart';

Widget subordinateHost(
  Widget page,
  FieldPageVisibilityController controller,
  bool visible,
) {
  return journalTestHost(
    FieldPageScope(controller: controller, isVisible: visible, child: page),
  );
}

Future<void> pumpSubordinatePage(
  WidgetTester tester, {
  required FakeJournalRepository repository,
  JournalNavigator? navigator,
  bool visible = true,
  Size surface = const Size(400, 900),
}) async {
  tester.view.physicalSize = surface * 3.0;
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
  final FieldPageVisibilityController controller =
      FieldPageVisibilityController(visible: visible);
  addTearDown(controller.dispose);
  await tester.pumpWidget(
    subordinateHost(
      JournalSubordinatePage(repository: repository, navigator: navigator),
      controller,
      visible,
    ),
  );
  await tester.pumpAndSettle();
}

class _DelayedFilterRepository extends FakeJournalRepository {
  final oldPage = Completer<JournalPage<SubordinateJournalSummary>>();
  @override
  Future<JournalPage<SubordinateJournalSummary>> listSubordinateJournals({
    required int offset,
    required int limit,
    String? creatorKeyword,
    DateTime? start,
    DateTime? end,
  }) async {
    if (creatorKeyword == null) return oldPage.future;
    return JournalPage(
      items: journalTestSubordinates(count: 1),
      hasMore: false,
      total: 1,
    );
  }
}

void main() {
  testWidgets('读取失败后筛选控件仍可用', (tester) async {
    final repo = FakeJournalRepository(
      subordinateFailure: const JournalFailure(
        JournalFailureKind.backendUnavailable,
        '网络不通',
      ),
    );
    await pumpSubordinatePage(tester, repository: repo);
    expect(find.text('网络不通'), findsWidgets);
    expect(find.byKey(const Key('subordinate-start-filter')), findsOneWidget);
    expect(find.byKey(const Key('subordinate-end-filter')), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('subordinate-person-filter')),
      '张三',
    );
    repo.subordinateFailure = null;
    await tester.tap(find.text('应用筛选'));
    await tester.pumpAndSettle();
    expect(repo.subordinateFilters.last.creatorKeyword, '张三');
    expect(repo.subordinateOffsets.last, 0);
    expect(find.text('网络不通'), findsNothing);
    expect(tester.takeException(), isNull);
  });
  testWidgets('320宽放大文字时筛选控件可换行且不溢出', (tester) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      journalTestHost(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 800),
            textScaler: TextScaler.linear(1.6),
          ),
          child: JournalSubordinatePage(repository: FakeJournalRepository()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('应用筛选'), findsOneWidget);
    expect(find.byKey(const Key('subordinate-start-filter')), findsOneWidget);
    expect(find.byKey(const Key('subordinate-end-filter')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  test('切换筛选后旧请求不能覆盖新结果', () async {
    final repo = _DelayedFilterRepository();
    final list = JournalSubordinateController(repository: repo);
    addTearDown(list.dispose);
    list.setVisible(true);
    final initial = list.loadInitialIfNeeded();
    await list.setFilters(creatorKeyword: '新条件');
    expect(list.items.length, 1);
    repo.oldPage.complete(
      const JournalPage(items: [], hasMore: false, total: 0),
    );
    await initial;
    expect(list.items.length, 1);
    expect(list.phase, JournalSubordinatePhase.ready);
  });
  testWidgets('空列表仍可按人员筛选并重置，条件从第一页生效', (tester) async {
    final repo = FakeJournalRepository();
    await pumpSubordinatePage(tester, repository: repo);
    expect(find.text('暂无可查看的下级日志'), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('subordinate-person-filter')),
      ' 张三 ',
    );
    await tester.tap(find.text('应用筛选'));
    await tester.pumpAndSettle();
    expect(repo.subordinateFilters.last.creatorKeyword, '张三');
    expect(repo.subordinateOffsets.last, 0);
    await tester.tap(find.text('重置筛选'));
    await tester.pumpAndSettle();
    expect(repo.subordinateFilters.last.creatorKeyword, isNull);
    expect(repo.subordinateFilters.last.start, isNull);
    expect(repo.subordinateFilters.last.end, isNull);
    expect(tester.takeException(), isNull);
  });
  group('上级查看下级日志列表', () {
    testWidgets('进入后才读取，按日期倒序显示姓名、职位与摘要', (WidgetTester tester) async {
      final FakeJournalRepository repository = FakeJournalRepository(
        subordinates: journalTestSubordinates(count: 3),
      );

      await pumpSubordinatePage(tester, repository: repository);

      expect(repository.subordinateCallCount, 1);
      expect(find.text('下级日志'), findsOneWidget);
      // 「姓名 · 职位」，本人不在列表里（替身只给下级数据，页面也不补本人）。
      expect(find.text('张三 · 员工'), findsOneWidget);
      expect(find.text('李四 · 员工'), findsOneWidget);
      expect(find.text('王五 · 团队长'), findsOneWidget);
      expect(find.text('2026.09.01 周二'), findsOneWidget);
      expect(find.text('第 0 条下级日志摘要'), findsOneWidget);

      final Rect newest = tester.getRect(find.text('2026.09.01 周二'));
      final Rect older = tester.getRect(find.text('2026.08.31 周一'));
      expect(newest.top, lessThan(older.top), reason: '按业务日期倒序');
    });

    testWidgets('点条目进入只读全文', (WidgetTester tester) async {
      final RecordingJournalNavigator navigator = RecordingJournalNavigator();
      final FakeJournalRepository repository = FakeJournalRepository(
        subordinates: journalTestSubordinates(count: 2),
      );

      await pumpSubordinatePage(
        tester,
        repository: repository,
        navigator: navigator,
      );
      await tester.tap(find.text('张三 · 员工'));
      await tester.pumpAndSettle();

      expect(navigator.calls, <String>['read:jrn-s0']);
    });

    testWidgets('没有可查看的下级日志时是空态，不是错误', (WidgetTester tester) async {
      final FakeJournalRepository repository = FakeJournalRepository(
        subordinates: const <SubordinateJournalSummary>[],
      );

      await pumpSubordinatePage(tester, repository: repository);

      expect(find.text('暂无可查看的下级日志'), findsOneWidget);
      expect(find.text('加载失败'), findsNothing);
    });

    testWidgets('读取失败可重试，重试后显示列表', (WidgetTester tester) async {
      final FakeJournalRepository repository = FakeJournalRepository(
        subordinates: journalTestSubordinates(count: 2),
        subordinateFailure: const JournalFailure(
          JournalFailureKind.backendUnavailable,
          '网络不通',
        ),
      );

      await pumpSubordinatePage(tester, repository: repository);
      expect(repository.subordinateCallCount, 1);
      expect(find.text('网络不通'), findsWidgets);

      repository.subordinateFailure = null;
      await tester.tap(find.text('重新读取'));
      await tester.pumpAndSettle();

      expect(repository.subordinateCallCount, 2);
      expect(find.text('张三 · 员工'), findsOneWidget);
    });

    testWidgets('不在可见范围时不读取', (WidgetTester tester) async {
      final FakeJournalRepository repository = FakeJournalRepository(
        subordinates: journalTestSubordinates(count: 2),
      );

      await pumpSubordinatePage(tester, repository: repository, visible: false);

      expect(repository.subordinateCallCount, 0);
    });

    testWidgets('滚动到末尾加载下一页', (WidgetTester tester) async {
      final FakeJournalRepository repository = FakeJournalRepository(
        subordinates: journalTestSubordinates(count: 25),
      );

      await pumpSubordinatePage(tester, repository: repository);
      expect(repository.subordinateOffsets, <int>[0]);

      await tester.drag(
        find.byKey(const PageStorageKey<String>('journal-subordinate-list')),
        const Offset(0, -4000),
      );
      await tester.pumpAndSettle();

      expect(repository.subordinateOffsets, <int>[0, 20]);
    });
  });
}
