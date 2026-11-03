import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/field/features/home/home_grid.dart';
import 'package:pandora_actions/field/features/home/home_models.dart';
import 'package:pandora_actions/field/pages/field_home_page.dart';

import 'home_audit_support.dart';

void main() {
  test('App 配色保留首标签原色，无标签灰色，管理端不变', () {
    final colors = AppColors.fieldLight;
    expect(colors.tagTint('#C8E9BC'), const Color(0xFFC8E9BC));
    expect(colors.tagTint('#FFDAA1'), const Color(0xFFFFDAA1));
    expect(colors.tagTint(null), const Color(0xFFE5E8E5));
    expect(colors.tagTint('invalid'), colors.tagTint(null));
    expect(AppColors.light.isFieldLight, isFalse);
    expect(AppColors.dark.isFieldLight, isFalse);
    expect(AppTheme.light().scaffoldBackgroundColor, AppPalette.paperLight);
  });

  for (final size in [const Size(390, 844), const Size(320, 568)]) {
    for (final failed in [false, true]) {
      testWidgets('SVG-2 $size failed=$failed 保留四区与右上通知入口', (t) async {
        t.view.physicalSize = size;
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        await loadEmbeddedHomeFont();
        await t.pumpWidget(
          homeAuditApp(
            repository: failed ? failedHomeRepository() : readyHomeRepository(),
            brightness: Brightness.light,
            textScale: 1.3,
            theme: AppTheme.fieldLight(),
          ),
        );
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
        Rect rect(HomeSectionId id) =>
            t.getRect(find.byKey(HomeSectionCard.keyFor(id)));
        final goals = rect(HomeSectionId.companyGoals);
        final tasks = rect(HomeSectionId.companyTasks);
        final personal = rect(HomeSectionId.myRelatedTasks);
        final journal = rect(HomeSectionId.recentJournals);
        expect(
          tasks.height,
          closeTo(goals.height * (size.height < 760 ? 1 : 2), 1),
        );
        expect(
          personal.height,
          closeTo(journal.height * (size.height < 760 ? 1 : 2), 1),
        );
        expect(goals.width, closeTo(tasks.width, 1));
        final bell = t.getRect(find.byKey(FieldHomePage.notificationBellKey));
        expect(bell.bottom, lessThanOrEqualTo(goals.top));
        expect(bell.right, greaterThan(size.width / 2));
        if (failed) {
          expect(find.text('重新读取'), findsNWidgets(4));
          final retry = find.descendant(
            of: find.byKey(
              HomeSectionCard.keyFor(HomeSectionId.recentJournals),
            ),
            matching: find.text('重新读取'),
          );
          expect(t.getRect(retry).overlaps(bell), isFalse);
          await t.tap(retry);
          await t.pumpAndSettle();
          expect(t.takeException(), isNull);
        }
      });
    }
  }
}
