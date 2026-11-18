import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/admin_app.dart';
import 'package:pandora_actions/admin/pages/admin_personnel_page.dart';
import 'package:pandora_actions/admin/pages/admin_organization_page.dart';
import 'package:pandora_actions/core/auth/auth.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/cheerful_art.dart';
import 'package:pandora_actions/field/style/field_visual_style.dart';

import '../../admin/shell/support/admin_shell_test_support.dart' as admin;
import '../../admin/ui_audit/web_final_audit_fixtures.dart' as fixtures;
import '../../admin/organization/organization_test_support.dart' as org;

void main() {
  testWidgets('员工风格配置不改变管理端主题和布局', (tester) async {
    tester.view.physicalSize = const Size(1366, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final style = FieldVisualStyleController();
    addTearDown(style.dispose);
    final app = AdminApp(session: admin.admittedSession());
    await tester.pumpWidget(
      ValueListenableBuilder(
        valueListenable: style,
        child: app,
        builder: (context, _, child) => child!,
      ),
    );
    await tester.pumpAndSettle();
    final before = tester.widget<MaterialApp>(find.byType(MaterialApp));
    final state = tester.state(find.byType(AdminApp));
    final size = tester.getSize(find.byType(AdminApp));
    style.value = FieldVisualStyle.classic;
    await tester.pumpAndSettle();
    style.value = FieldVisualStyle.cheerful;
    await tester.pumpAndSettle();
    final after = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(
      after.theme!.extension<AppColors>(),
      before.theme!.extension<AppColors>(),
    );
    expect(after.theme!.extension<CheerfulSkin>(), isNull);
    expect(tester.state(find.byType(AdminApp)), same(state));
    expect(tester.getSize(find.byType(AdminApp)), size);
    expect(find.byType(CheerfulArt), findsNothing);
    expect(find.byType(NavigationBar), findsNothing);
    // AdminApp 的构建路径不调用员工风格解析器；即使该解析器拒绝某值，管理端仍可启动。
    expect(() => FieldVisualStyle.parse('invalid'), throwsArgumentError);
    await tester.pump();
    expect(find.byType(AdminApp), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('管理端跨页同类组件保持统一基线', (tester) async {
    tester.view.physicalSize = const Size(1366, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final theme = AppTheme.of(Brightness.light, palette: AppColors.adminLight);
    final pages = <Widget>[
      const SharedLoginPage(variant: LoginVariant.admin),
      AdminPersonnelPage(
        repository: fixtures.auditPersonnelRepository(),
        viewer: fixtures.auditAdminViewer,
      ),
      AdminOrganizationPage(
        repository: org.FakeOrganizationRepository(
          overview: org.overviewFixture(),
        ),
      ),
    ];
    for (final page in pages) {
      await tester.pumpWidget(MaterialApp(theme: theme, home: page));
      await tester.pumpAndSettle();
      final actual = Theme.of(tester.element(find.byWidget(page)));
      expect(actual.extension<CheerfulSkin>(), isNull);
      expect(actual.extension<AppColors>(), AppColors.adminLight);
      expect(actual.filledButtonTheme, theme.filledButtonTheme);
      expect(actual.inputDecorationTheme, theme.inputDecorationTheme);
      expect(actual.chipTheme, theme.chipTheme);
      expect(
        actual.textTheme.bodyMedium!.fontFamily,
        theme.textTheme.bodyMedium!.fontFamily,
      );
      expect(
        actual.textTheme.bodyMedium!.fontSize,
        theme.textTheme.bodyMedium!.fontSize,
      );
      expect(
        actual.textTheme.bodyMedium!.fontWeight,
        theme.textTheme.bodyMedium!.fontWeight,
      );
      expect(actual.cardTheme, theme.cardTheme);
      expect(find.byType(CheerfulArt), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });
}
