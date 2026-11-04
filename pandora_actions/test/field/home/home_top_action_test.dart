import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/navigation/field_page_actions.dart';

import 'home_audit_support.dart';

void main() {
  testWidgets('顶部留白点击不触发新建任务', (tester) async {
    int created = 0;
    await pumpHomeAudit(
      tester,
      repository: readyHomeRepository(),
      viewport: const Size(800, 1200),
      brightness: Brightness.light,
      textScale: 1.0,
      actions: FieldPageActions(
        openTaskDetail: (_) {},
        openJournalDetail: (_) {},
        setJournalFace: (_) {},
        goToBranch: (_) {},
        openTaskCreate: () => created++,
      ),
    );

    expect(find.byTooltip('新建任务'), findsNothing);
    await tester.tapAt(const Offset(8, 40));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));

    expect(created, 0);
    expect(find.byTooltip('新建任务'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
