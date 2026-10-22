import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_day.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_draft.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_entry.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_failure.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_repository.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_read_page.dart';

import 'support/journal_test_support.dart';

class EditableRepository extends FakeJournalRepository
    implements JournalRewriteRepository {
  EditableRepository(this.entry) : super(todayEntry: entry);
  JournalEntry entry;
  bool fail = false;
  JournalDraft? written;
  @override
  Future<JournalEntry> loadJournal(String id) async => entry;
  @override
  Future<JournalSaveResult> rewriteJournal(
    String id,
    JournalDraft draft,
  ) async {
    if (fail) {
      throw const JournalFailure(JournalFailureKind.dayChanged, '超出修改范围');
    }
    written = draft;
    entry = JournalEntry(
      id: id,
      businessDate: entry.businessDate,
      body: draft.body,
      references: draft.references,
      isOwn: true,
    );
    return JournalSaveResult(
      entry: entry,
      reportState: JournalReportState.failed,
      reportMessage: '报告失败',
    );
  }
}

void main() {
  test('自然日窗口包含今天昨天前天，覆盖月界年界与未来', () {
    final DateTime today = DateTime(2026, 1, 1);
    for (int age = -1; age <= 4; age++) {
      expect(
        JournalBusinessDay.isEditable(
          today.subtract(Duration(days: age)),
          today,
        ),
        age >= 0 && age <= 2,
      );
    }
  });
  for (final scenario in [
    (DateTime(2026, 8, 29), true),
    (DateTime(2026, 9, 2), true),
    (DateTime(2026, 8, 31), false),
  ]) {
    testWidgets('窗口外、未来或他人日志不提供修改 ${scenario.$1} ${scenario.$2}', (
      tester,
    ) async {
      final repo = EditableRepository(
        JournalEntry(
          id: '1',
          businessDate: scenario.$1,
          body: '原文',
          isOwn: scenario.$2,
        ),
      );
      await tester.pumpWidget(
        journalTestHost(
          JournalReadPage(
            journalId: '1',
            repository: repo,
            clock: TestJournalClock(journalTestInstant),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('修改日志'), findsNothing);
    });
  }
  testWidgets('前天编辑跨零点超出窗口时不提交且保留输入', (tester) async {
    final clock = TestJournalClock(journalTestInstant);
    final repo = EditableRepository(
      JournalEntry(
        id: '1',
        businessDate: DateTime(2026, 8, 30),
        body: '原文',
        isOwn: true,
      ),
    );
    await tester.pumpWidget(
      journalTestHost(
        JournalReadPage(journalId: '1', repository: repo, clock: clock),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('修改日志'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '保留草稿');
    clock.instant = clock.instant.add(const Duration(days: 1));
    await tester.tap(find.text('保存修改'));
    await tester.pumpAndSettle();
    expect(repo.written, isNull);
    expect(find.text('保留草稿'), findsOneWidget);
    expect(find.textContaining('超出近三天'), findsOneWidget);
  });
  testWidgets('今天可修改并保存', (tester) async {
    final repo = EditableRepository(
      JournalEntry(
        id: '1',
        businessDate: journalTestBusinessDate,
        body: '今天原文',
        isOwn: true,
      ),
    );
    await tester.pumpWidget(
      journalTestHost(
        JournalReadPage(
          journalId: '1',
          repository: repo,
          clock: TestJournalClock(journalTestInstant),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('修改日志'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '今天修改');
    await tester.tap(find.text('保存修改'));
    await tester.pumpAndSettle();
    expect(repo.written?.body, '今天修改');
    expect(repo.written?.references, isEmpty);
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('昨日可修改，失败保留输入，报告失败仍保存并保留引用', (tester) async {
    final repo = EditableRepository(
      JournalEntry(
        id: '1',
        businessDate: DateTime(2026, 8, 31),
        body: '旧工作',
        isOwn: true,
        references: [sampleTask('t1')],
      ),
    );
    await tester.pumpWidget(
      journalTestHost(
        JournalReadPage(
          journalId: '1',
          repository: repo,
          clock: TestJournalClock(journalTestInstant),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('修改日志'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '修改工作');
    repo.fail = true;
    await tester.tap(find.text('保存修改'));
    await tester.pumpAndSettle();
    expect(find.text('超出修改范围'), findsOneWidget);
    expect(find.text('修改工作'), findsOneWidget);
    repo.fail = false;
    await tester.tap(find.text('保存修改'));
    await tester.pumpAndSettle();
    expect(repo.written?.body, '修改工作');
    expect(repo.written?.references.single.taskId, 't1');
    expect(find.textContaining('报告失败'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
  });
}
