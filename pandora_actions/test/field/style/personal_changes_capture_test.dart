import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/style/field_visual_style.dart';
import 'package:pandora_actions/field/features/profile/profile_overview.dart';
import 'package:pandora_actions/field/features/profile/profile_edit_section.dart';
import 'package:pandora_actions/field/features/task_overview/task_overview_repository.dart';

import '../task_overview/task_overview_page_test.dart' as samples;
import 'style_preview_support.dart';

void main() {
  for (final style in FieldVisualStyle.values) {
    testWidgets('personal preferences screenshots ${style.name}', (
      tester,
    ) async {
      final fixture = PreviewFixture();
      addTearDown(fixture.dispose);
      addTearDown(tester.view.reset);
      final sample = samples.item('1');
      fixture.tasks.read = (_) async => OverviewPage(
        items: [
          OverviewTask(
            id: sample.id,
            name: sample.name,
            status: sample.status,
            deadline: sample.deadline,
            tags: sample.tags,
            detail: sample.detail,
            pinned: true,
          ),
          samples.item('2'),
          samples.item('3'),
        ],
        total: 3,
        last: true,
      );
      await pumpPreview(
        tester,
        fixture,
        'tasks',
        theme: style.theme(Brightness.light),
      );
      await tester.pumpAndSettle();
      await savePreview(
        tester,
        'tasks-${style.name}',
        folder: 'personal-changes',
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await pumpPreview(
        tester,
        fixture,
        'profile',
        theme: style.theme(Brightness.light),
      );
      await tester.pumpAndSettle();
      await savePreview(
        tester,
        'profile-${style.name}',
        folder: 'personal-changes',
      );
      await tester.ensureVisible(
        find.byKey(ProfileOverviewSection.editEntryKey),
      );
      await tester.tap(find.byKey(ProfileOverviewSection.editEntryKey));
      await tester.pumpAndSettle();
      await savePreview(
        tester,
        'phone-${style.name}',
        folder: 'personal-changes',
      );
      expect(find.byKey(ProfileEditSection.phoneFieldKey), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}
