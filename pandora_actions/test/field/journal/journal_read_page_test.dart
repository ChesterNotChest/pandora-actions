import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_entry.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_failure.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_repository.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_task_ref.dart';
import 'package:pandora_actions/field/features/journal/journal_navigator.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_read_page.dart';

import 'support/journal_test_support.dart';

Future<void> pumpReadPage(
  WidgetTester tester, {
  JournalRepository? repository,
  String journalId = 'jrn-1',
  JournalNavigator? navigator,
  Size surface = const Size(400, 900),
}) async {
  tester.view.physicalSize = surface * 3.0;
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    journalTestHost(
      JournalReadPage(
        journalId: journalId,
        repository: repository,
        navigator: navigator,
        clock: TestJournalClock(journalTestInstant),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('窗口外全文只读', () {
    testWidgets('窗口外展示单一正文与引用任务，不提供修改入口', (WidgetTester tester) async {
      final FakeJournalRepository repository = FakeJournalRepository(
        todayEntry: sampleEntry(
          id: 'jrn-old',
          businessDate: DateTime(2026, 8, 20),
          body: '历史原文\n\n历史计划',
          references: <JournalTaskRef>[sampleTask('t1', title: '关联任务')],
        ),
      );

      await pumpReadPage(tester, repository: repository, journalId: 'jrn-old');

      expect(find.textContaining('历史原文'), findsOneWidget);
      expect(find.textContaining('历史计划'), findsOneWidget);
      expect(find.text('正文'), findsOneWidget);
      expect(find.text('引用任务'), findsOneWidget);

      // 窗口外不可修改：没有保存、修改或重写入口，也没有可编辑输入框。
      expect(find.text('修改日志'), findsNothing);
      expect(find.text('保存修改'), findsNothing);
      expect(find.text('保存日志'), findsNothing);
      expect(find.text('整篇重写'), findsNothing);
      expect(find.byType(PaperTextField), findsNothing);
      expect(repository.saveCount, 0);
    });

    testWidgets('页眉以具体日期作为阅读对象上下文并接上「返回来源」', (WidgetTester tester) async {
      final RecordingJournalNavigator navigator = RecordingJournalNavigator();
      final FakeJournalRepository repository = FakeJournalRepository(
        todayEntry: sampleEntry(
          id: 'jrn-old',
          businessDate: DateTime(2026, 8, 20),
        ),
      );

      await pumpReadPage(
        tester,
        repository: repository,
        journalId: 'jrn-old',
        navigator: navigator,
      );

      final PageHeader header = tester.widget<PageHeader>(
        find.byType(PageHeader),
      );
      expect(header.contextLabel, '2026.08.20 周四');
      expect(header.showBack, isTrue);
      expect(header.onBack, isNotNull);

      header.onBack!();
      expect(navigator.calls, contains('back'));
    });

    testWidgets('未接入改写端口时不显示修改入口，不覆盖日志页编辑草稿', (WidgetTester tester) async {
      final RecordingJournalNavigator navigator = RecordingJournalNavigator();
      final FakeJournalRepository repository = FakeJournalRepository(
        todayEntry: sampleEntry(id: 'jrn-today', body: '今天的原文'),
      );

      await pumpReadPage(
        tester,
        repository: repository,
        journalId: 'jrn-today',
        navigator: navigator,
      );

      expect(find.textContaining('这是今天的日志'), findsNothing);
      expect(find.text('今天的原文'), findsOneWidget);
      expect(find.text('修改日志'), findsNothing);
      expect(find.text('保存修改'), findsNothing);
      expect(find.text('整篇重写'), findsNothing);
      // 未接入改写端口时不写任何内容。
      expect(repository.saveCount, 0);

      final PageHeader header = tester.widget<PageHeader>(
        find.byType(PageHeader),
      );
      header.onBack!();
      expect(navigator.calls, contains('back'));
    });

    testWidgets('报告失败仍可读原文，失败与原文分别呈现', (WidgetTester tester) async {
      final FakeJournalRepository repository = FakeJournalRepository(
        todayEntry: sampleEntry(
          id: 'jrn-old',
          businessDate: DateTime(2026, 8, 20),
          body: '原文仍在\n\n计划仍在',
          reportState: JournalReportState.failed,
          reportMessage: '模型输出不合格',
        ),
      );

      await pumpReadPage(tester, repository: repository, journalId: 'jrn-old');

      expect(find.textContaining('AI 报告暂时无法生成'), findsOneWidget);
      expect(find.textContaining('模型输出不合格'), findsWidgets);
      expect(find.textContaining('原文仍在'), findsOneWidget);
      expect(find.textContaining('计划仍在'), findsOneWidget);
    });

    testWidgets('超长原文完整呈现，不用省略号截断', (WidgetTester tester) async {
      final String longText = '这是一段很长的日志原文。' * 40;
      final FakeJournalRepository repository = FakeJournalRepository(
        todayEntry: sampleEntry(
          id: 'jrn-old',
          businessDate: DateTime(2026, 8, 20),
          body: longText,
        ),
      );

      await pumpReadPage(tester, repository: repository, journalId: 'jrn-old');

      expect(find.text(longText), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('只读全文：失败与权限', () {
    testWidgets('日志不存在时如实说明，不显示空白内容', (WidgetTester tester) async {
      await pumpReadPage(
        tester,
        repository: FakeJournalRepository(),
        journalId: 'missing',
      );

      expect(find.text('日志不存在'), findsOneWidget);
      expect(find.textContaining('missing'), findsWidgets);
      expect(find.byType(PaperButton), findsWidgets);
    });

    testWidgets('无查看权限时呈现权限态', (WidgetTester tester) async {
      final FakeJournalRepository repository = FakeJournalRepository(
        todayEntry: sampleEntry(id: 'jrn-1'),
      );
      repository.readFailure = const JournalFailure(
        JournalFailureKind.permissionDenied,
        '当前账号无权查看该日志',
      );

      await pumpReadPage(tester, repository: repository);

      expect(find.text('当前账号无权查看该日志'), findsOneWidget);
      expect(find.text('保存修改'), findsNothing);
      expect(find.byType(TextField), findsNothing);
    });

    testWidgets('未连接默认实现时真实失败，不显示为空日志', (WidgetTester tester) async {
      await pumpReadPage(
        tester,
        repository: const UnavailableJournalRepository(),
      );

      expect(find.textContaining('暂时无法读取'), findsWidgets);
      expect(find.byType(PaperTextField), findsNothing);
    });
  });

  group('导航接入签名', () {
    testWidgets('JournalDetailPage({required String id}) 渲染同一只读视图', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1200, 2700);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);

      final FakeJournalRepository repository = FakeJournalRepository(
        todayEntry: sampleEntry(id: 'jrn-nav', body: '导航进入的原文'),
      );
      await tester.pumpWidget(
        journalTestHost(
          JournalDetailPage(id: 'jrn-nav', repository: repository),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('导航进入的原文'), findsOneWidget);
      expect(repository.readCount, 1);
    });
  });
}
