import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pandora_actions/core/runtime/runtime_scope.dart';
import 'package:pandora_actions/field/field_app.dart';
import 'package:pandora_actions/field/navigation/field_page_slots.dart';
import 'package:pandora_actions/field/navigation/field_shell.dart';
import 'package:pandora_actions/field/pages/field_journal_page.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_editor_card.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_draft_store.dart';
import 'package:pandora_actions/field/style/field_visual_style.dart';

import '../navigation/support/field_auth_harness.dart';
import '../journal/support/journal_test_support.dart' hide pumpFrames;

void main() {
  testWidgets('双向切换保留日志草稿日期会话路由与请求计数', (tester) async {
    final runtime = await FieldAuthHarness.signedInRuntime();
    addTearDown(runtime.dispose);
    final style = FieldVisualStyleController();
    addTearDown(style.dispose);
    final repo = FakeJournalRepository();
    final store = InMemoryJournalDraftStore();
    final editor = JournalEditorPage(
      repository: repo,
      clock: TestJournalClock(DateTime.utc(2026, 11, 13, 1)),
      businessDate: DateTime.utc(2026, 11, 12),
      draftStore: store,
    );
    await tester.pumpWidget(
      RuntimeScope(
        handle: runtime,
        child: FieldApp(
          visualStyle: style,
          slots: FieldPageSlots(
            home: (_) => const SizedBox(),
            journal: (_) => editor,
          ),
        ),
      ),
    );
    await pumpFrames(tester);
    final router = GoRouter.of(tester.element(find.byType(FieldShell)));
    router.go('/journal');
    await pumpFrames(tester);
    await tester.enterText(
      find.byKey(const Key('journal-body-field')),
      '未保存的昨天日志',
    );
    await tester.pump();
    final state = tester.state(find.byType(JournalEditorPage));
    final controller = tester
        .widget<JournalEditorCard>(find.byType(JournalEditorCard))
        .controller;
    final session = runtime.session.state.session;
    final data = controller.draft;
    final date = controller.openBusinessDate;
    final reads = (
      repo.todayLoadCount,
      repo.historyCallCount,
      repo.readCount,
      repo.taskCallCount,
    );
    for (final next in [FieldVisualStyle.classic, FieldVisualStyle.cheerful]) {
      style.value = next;
      await pumpFrames(tester);
      expect(tester.state(find.byType(JournalEditorPage)), same(state));
      expect(
        GoRouter.of(tester.element(find.byType(FieldShell))),
        same(router),
      );
      expect(router.routeInformationProvider.value.uri.path, '/journal');
      expect(runtime.session.state.session, same(session));
      expect(
        tester
            .widget<JournalEditorCard>(find.byType(JournalEditorCard))
            .controller,
        same(controller),
      );
      expect(controller.openBusinessDate, date);
      expect(controller.draft, data);
      expect(controller.draft.body, '未保存的昨天日志');
      expect((
        repo.todayLoadCount,
        repo.historyCallCount,
        repo.readCount,
        repo.taskCallCount,
      ), reads);
      expect(repo.saveCount, 0);
      expect(tester.takeException(), isNull);
    }
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
