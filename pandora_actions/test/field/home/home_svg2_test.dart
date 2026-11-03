import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/field/features/daily_plans/daily_plan_models.dart';
import 'package:pandora_actions/field/features/home/home_grid.dart';

import 'home_test_support.dart';

void main() {
  test('App 配色保留首标签原色，无标签灰色，管理端不变', () {
    final AppColors colors = AppColors.fieldLight;
    expect(colors.tagTint('#C8E9BC'), const Color(0xFFC8E9BC));
    expect(colors.tagTint('#FFDAA1'), const Color(0xFFFFDAA1));
    expect(colors.tagTint(null), const Color(0xFFE5E8E5));
    expect(colors.tagTint('invalid'), colors.tagTint(null));
    expect(AppColors.light.isFieldLight, isFalse);
    expect(AppColors.dark.isFieldLight, isFalse);
    expect(AppTheme.light().scaffoldBackgroundColor, AppPalette.paperLight);
  });

  testWidgets('新首页不再渲染旧四区，保留两区摘要和每日事项', (WidgetTester tester) async {
    await pumpHome(
      tester,
      viewport: const Size(800, 1200),
      withDownloads: true,
    );

    expect(find.byType(HomeSummaryStrip), findsOneWidget);
    expect(find.text('公司十大目标'), findsOneWidget);
    expect(find.text('公司十大重要事项'), findsOneWidget);
    expect(find.text('每日事项'), findsOneWidget);
    expect(find.byKey(DailyPlansKeys.calendar), findsOneWidget);
    expect(find.text('个人十大任务'), findsNothing);
    expect(find.text('今天的日志'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
