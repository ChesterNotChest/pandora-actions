import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/annotations/annotation_repository.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_draft.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_entry.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_repository.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_read_page.dart';
import 'package:pandora_actions/field/pages/field_journal_page.dart';

import 'support/journal_test_support.dart';

class ReadWriteJournalRepository extends FakeJournalRepository
    implements JournalRewriteRepository {
  ReadWriteJournalRepository(this.entry) : super(todayEntry: entry);
  JournalEntry entry;

  @override
  Future<JournalEntry> loadJournal(String id) async => entry;

  @override
  Future<JournalSaveResult> rewriteJournal(
    String id,
    JournalDraft draft,
  ) async {
    entry = JournalEntry(
      id: id,
      businessDate: entry.businessDate,
      createdAt: entry.createdAt,
      body: draft.body,
      references: draft.references,
      isOwn: true,
    );
    return JournalSaveResult(entry: entry);
  }
}

void main() {
  testWidgets('补写的本人日志在创建后24小时内可从全文编辑', (tester) async {
    final repository = ReadWriteJournalRepository(
      JournalEntry(
        id: '104',
        businessDate: journalTestBusinessDate.subtract(const Duration(days: 1)),
        createdAt: journalTestInstant.subtract(const Duration(hours: 1)),
        body: '补写正文',
        isOwn: true,
      ),
    );
    await tester.pumpWidget(
      journalTestHost(
        JournalReadPage(
          journalId: '104',
          repository: repository,
          clock: TestJournalClock(journalTestInstant),
          annotationRepository: FakeAnnotationRepository(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('修改日志'), findsOneWidget);
    expect(find.byTooltip('添加标签'), findsOneWidget);
  });

  testWidgets('historicalReadOnlyStillAllowsComments', (tester) async {
    tester.view.physicalSize = const Size(900, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final JournalEntry history = sampleEntry(
      id: '101',
      businessDate: journalTestBusinessDate.subtract(const Duration(days: 1)),
      body: '历史正文',
    );
    final FakeAnnotationRepository annotations = FakeAnnotationRepository(
      selected: const <TagLabel>[TagLabel(1, '研发', '#AABBCC')],
      editable: true,
    );
    await tester.pumpWidget(
      journalTestHost(
        JournalReadPage(
          journalId: '101',
          repository: FakeJournalRepository(entries: <JournalEntry>[history]),
          clock: TestJournalClock(journalTestInstant),
          annotationRepository: annotations,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('历史正文'), findsOneWidget);
    expect(find.text('修改日志'), findsNothing);
    // feat-find-my-man 新评论界面：输入提示保留，提交按钮文案为「发表」。
    expect(find.text('写评论'), findsOneWidget);
    expect(find.text('发表'), findsOneWidget);
    // 历史日志标签只读：即使旧服务端 editable=true 也不出现增删。
    expect(find.byTooltip('添加标签'), findsNothing);
    expect(find.textContaining('研发'), findsOneWidget);
  });

  testWidgets('unsavedTodayDoesNotSubmitComment', (tester) async {
    await tester.pumpWidget(
      journalTestHost(
        FieldJournalPage(
          repository: FakeJournalRepository(),
          clock: TestJournalClock(journalTestInstant),
          businessDate: journalTestBusinessDate,
          annotationRepository: FakeAnnotationRepository(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('journal-body-field')), findsOneWidget);
    expect(find.text('写评论'), findsNothing);
    expect(find.text('发表'), findsNothing);
  });

  testWidgets('todayTagEditDoesNotChangeBodyReferenceOrReport', (tester) async {
    final FakeAnnotationRepository annotations = FakeAnnotationRepository(
      selected: const <TagLabel>[TagLabel(1, '研发', '#AABBCC')],
    );
    final ReadWriteJournalRepository repository = ReadWriteJournalRepository(
      JournalEntry(
        id: '102',
        businessDate: journalTestBusinessDate,
        createdAt: journalTestInstant,
        body: '正文保持不变',
        isOwn: true,
      ),
    );
    await tester.pumpWidget(
      journalTestHost(
        JournalReadPage(
          journalId: '102',
          repository: repository,
          clock: TestJournalClock(journalTestInstant),
          annotationRepository: annotations,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('正文保持不变'), findsOneWidget);
    // 新标签界面从「添加标签」图标进入标签选择页。
    await tester.tap(find.byTooltip('添加标签'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('运营'));
    await tester.pumpAndSettle();
    expect(repository.saveCount, 0);
    expect(find.text('正文保持不变'), findsOneWidget);
    expect(find.text('修改日志'), findsOneWidget);
  });

  testWidgets('historicalJournalShowsTagsWithoutOrdinaryEditing', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final FakeAnnotationRepository annotations = FakeAnnotationRepository(
      selected: const <TagLabel>[TagLabel(2, '运营', '#CCBBAA')],
    );
    await tester.pumpWidget(
      journalTestHost(
        JournalReadPage(
          journalId: '103',
          repository: FakeJournalRepository(
            entries: <JournalEntry>[
              sampleEntry(
                id: '103',
                businessDate: journalTestBusinessDate.subtract(
                  const Duration(days: 2),
                ),
                body: '前天的日志',
              ),
            ],
          ),
          clock: TestJournalClock(journalTestInstant),
          annotationRepository: annotations,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('运营'), findsOneWidget);
    expect(find.byTooltip('添加标签'), findsNothing);
    expect(find.text('修改日志'), findsNothing);
  });
}
