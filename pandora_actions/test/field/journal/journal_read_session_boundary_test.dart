import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/runtime/runtime_scope.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_read_page.dart';
import 'package:pandora_actions/field/navigation/field_page_dependencies.dart';
import 'package:pandora_actions/field/navigation/session_bound_route.dart';
import 'package:pandora_actions/field/pages/field_journal_page.dart';

import '../navigation/support/field_auth_harness.dart';
import 'support/journal_test_support.dart';

void main() {
  testWidgets('rootEditorRouteClosesAndClearsOnSessionSwitch', (tester) async {
    final runtime = await FieldAuthHarness.signedInRuntime();
    addTearDown(runtime.dispose);
    final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
    final FakeJournalRepository repository = FakeJournalRepository(
      todayEntry: sampleEntry(
        id: '1',
        businessDate: journalTestBusinessDate,
        body: '今天原文',
        isOwn: true,
      ),
    );
    await tester.pumpWidget(
      RuntimeScope(
        handle: runtime,
        child: MaterialApp(
          navigatorKey: navigatorKey,
          home: Builder(
            builder: (BuildContext context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () {
                    navigatorKey.currentState!.push<void>(
                      MaterialPageRoute(
                        builder: (_) => FieldPageDependenciesScope(
                          dependencies: FieldPageDependencies.fromRuntime(
                            sessionController: runtime.session,
                          ),
                          child: SessionBoundRoute(
                            controller: runtime.session,
                            child: JournalReadPage(
                              journalId: '1',
                              repository: repository,
                              clock: TestJournalClock(journalTestInstant),
                              annotationRepository: FakeAnnotationRepository(),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                  child: const Text('打开日志'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('打开日志'));
    await tester.pumpAndSettle();
    expect(find.byType(JournalReadPage), findsOneWidget);
    await tester.tap(find.byKey(const Key('journal-read-edit-button')));
    await tester.pumpAndSettle();
    expect(find.byType(JournalEditorPage), findsOneWidget);

    await runtime.session.logout();
    await tester.pumpAndSettle();
    expect(runtime.session.state.session, isNull);
    expect(find.byType(JournalEditorPage), findsNothing);
    expect(find.text('打开日志'), findsOneWidget);
  });
}
