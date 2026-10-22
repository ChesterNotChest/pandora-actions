import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:pandora_actions/field/features/journal/domain/journal_failure.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_subordinate.dart';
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

void main() {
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
