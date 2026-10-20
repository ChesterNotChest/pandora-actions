import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/field/pages/field_task_create_page.dart';

import 'fakes.dart';

void main() {
  testWidgets('新建任务名称/详情显式显示 UTF-16 计数，超限阻止提交', (WidgetTester tester) async {
    final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
      view: buildView(),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: FieldTaskCreatePage(
          repository: repository,
          assigneeDirectory: FakeAssigneeDirectory(),
          onBack: () {},
          onCreated: (_) {},
          initialDate: DateTime.utc(2026, 9, 10),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('0/200'), findsOneWidget);
    expect(find.text('0/20,000'), findsOneWidget);

    final Finder name = find.byKey(const Key('task-create-name'));
    await tester.enterText(name, '😀' * 100);
    await tester.pump();
    expect(find.text('200/200'), findsOneWidget);
    expect(find.textContaining('任务名称最多 200'), findsNothing);

    await tester.enterText(name, '😀' * 100 + 'a');
    await tester.pump();
    expect(find.text('201/200'), findsOneWidget);
    expect(find.textContaining('任务名称最多 200'), findsOneWidget);

    final Finder detail = find.byKey(const Key('task-create-detail'));
    await tester.enterText(detail, 'a' * 20001);
    await tester.pump();
    expect(find.text('20,001/20,000'), findsOneWidget);
    expect(find.textContaining('任务详情最多'), findsOneWidget);

    final Finder submit = find.byKey(const Key('task-create-submit'));
    await tester.ensureVisible(submit);
    await tester.pump();
    await tester.tap(submit);
    await tester.pump();

    expect(repository.calls, isNot(contains('create')));
  });
}
