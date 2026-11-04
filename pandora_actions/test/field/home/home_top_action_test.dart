import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/navigation/field_page_actions.dart';
import 'package:pandora_actions/field/pages/field_home_page.dart';

import 'home_audit_support.dart';

void main() {
  testWidgets('顶部留白点击不触发新建任务', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    int created = 0;
    await tester.pumpWidget(
      homeAuditApp(
        repository: readyHomeRepository(),
        brightness: Brightness.light,
        actions: FieldPageActions(
          openTaskDetail: (_) {},
          openJournalDetail: (_) {},
          setJournalFace: (_) {},
          goToBranch: (_) {},
          openTaskCreate: () => created++,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final Finder topAction = find.byKey(FieldHomePage.topActionKey);
    expect(topAction, findsOneWidget);
    expect(find.byTooltip('新建任务'), findsNothing);
    await tester.tapAt(tester.getCenter(topAction));
    await tester.pumpAndSettle();

    expect(created, 0);
    expect(find.byTooltip('新建任务'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
