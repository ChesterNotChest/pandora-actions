import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/admin_app.dart';
import 'package:pandora_actions/admin/features/personnel/personnel_models.dart';
import 'package:pandora_actions/admin/features/personnel/widgets/personnel_detail_pane.dart';
import 'package:pandora_actions/admin/loading/admin_font_manifest_bootstrap.dart';
import 'package:pandora_actions/admin/loading/admin_web_font_registry.dart';
import 'package:pandora_actions/admin/loading/admin_workspace_preparation_gate.dart';
import 'package:pandora_actions/admin/pages/admin_personnel_page.dart';
import 'package:pandora_actions/admin/shell/admin_login_gate.dart';
import 'package:pandora_actions/admin/shell/admin_page_bindings.dart';
import 'package:pandora_actions/admin/shell/admin_session.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/theme/visual_brightness.dart';

import '../personnel/support/fake_personnel_repository.dart';
import '../shell/support/admin_shell_test_support.dart';

const _families = <String>[
  'NotoSansSC-web-03',
  'NotoSansSC-web-01',
  'NotoSansSC-web-02',
];

AdminWebFontManifest _manifest() => AdminWebFontManifest.fromJson({
  'schemaVersion': 2,
  'sourceSha256': 'source',
  'fallbackBaseUrl': 'assets/fonts/web-test/',
  'primaryPath': 'assets/fonts/web-test/NotoSansSC.woff2',
  'primaryFamily': 'NotoSansSC',
  'shards': {
    'NotoSansSC.woff2': 'primary',
    'shards/full-00.woff2': 'a',
    'shards/full-01.woff2': 'b',
    'shards/full-02.woff2': 'c',
  },
  'shardFamilies': {
    'shards/full-02.woff2': _families[0],
    'shards/full-00.woff2': _families[1],
    'shards/full-01.woff2': _families[2],
  },
  'shardRanges': {
    'NotoSansSC.woff2': [
      [32, 126],
    ],
  },
  'candidateMap': {
    'notosanssc/a.woff2': ['shards/full-00.woff2'],
  },
  'budgets': {'initialIdentityBytes': 1},
}, baseUri: Uri.parse('https://example.test/admins/'));

Future<void> _pumpAdminApp(
  WidgetTester tester, {
  required AdminFontManifestLoader loader,
  AdminSessionPort? session,
  AdminPageBindings? bindings,
  String initialLocation = '/',
}) async {
  await tester.pumpWidget(
    AdminApp(
      session: session ?? admittedSession(),
      bindings: bindings ?? shellTestBindings(),
      fontManifestLoader: loader,
      preparation: FakeAdminWorkspacePreparation(),
      initialLocation: initialLocation,
    ),
  );
  await tester.pumpAndSettle();
}

List<(String, TextStyle?)> _explicitStyles(ThemeData theme) => [
  ('textTheme.displayLarge', theme.textTheme.displayLarge),
  ('textTheme.displayMedium', theme.textTheme.displayMedium),
  ('textTheme.displaySmall', theme.textTheme.displaySmall),
  ('textTheme.headlineLarge', theme.textTheme.headlineLarge),
  ('textTheme.headlineMedium', theme.textTheme.headlineMedium),
  ('textTheme.headlineSmall', theme.textTheme.headlineSmall),
  ('textTheme.titleLarge', theme.textTheme.titleLarge),
  ('textTheme.titleMedium', theme.textTheme.titleMedium),
  ('textTheme.titleSmall', theme.textTheme.titleSmall),
  ('textTheme.bodyLarge', theme.textTheme.bodyLarge),
  ('textTheme.bodyMedium', theme.textTheme.bodyMedium),
  ('textTheme.bodySmall', theme.textTheme.bodySmall),
  ('textTheme.labelLarge', theme.textTheme.labelLarge),
  ('textTheme.labelMedium', theme.textTheme.labelMedium),
  ('textTheme.labelSmall', theme.textTheme.labelSmall),
  ('appBarTheme.titleTextStyle', theme.appBarTheme.titleTextStyle),
  ('tooltipTheme.textStyle', theme.tooltipTheme.textStyle),
  ('dialogTheme.titleTextStyle', theme.dialogTheme.titleTextStyle),
  ('dialogTheme.contentTextStyle', theme.dialogTheme.contentTextStyle),
  ('inputDecorationTheme.labelStyle', theme.inputDecorationTheme.labelStyle),
  ('inputDecorationTheme.hintStyle', theme.inputDecorationTheme.hintStyle),
  ('inputDecorationTheme.helperStyle', theme.inputDecorationTheme.helperStyle),
  ('inputDecorationTheme.errorStyle', theme.inputDecorationTheme.errorStyle),
  ('listTileTheme.titleTextStyle', theme.listTileTheme.titleTextStyle),
  ('listTileTheme.subtitleTextStyle', theme.listTileTheme.subtitleTextStyle),
  ('snackBarTheme.contentTextStyle', theme.snackBarTheme.contentTextStyle),
  ('popupMenuTheme.textStyle', theme.popupMenuTheme.textStyle),
  ('dropdownMenuTheme.textStyle', theme.dropdownMenuTheme.textStyle),
  (
    'textButtonTheme.textStyle',
    theme.textButtonTheme.style?.textStyle?.resolve({}),
  ),
  (
    'filledButtonTheme.textStyle',
    theme.filledButtonTheme.style?.textStyle?.resolve({}),
  ),
  (
    'elevatedButtonTheme.textStyle',
    theme.elevatedButtonTheme.style?.textStyle?.resolve({}),
  ),
  (
    'outlinedButtonTheme.textStyle',
    theme.outlinedButtonTheme.style?.textStyle?.resolve({}),
  ),
  (
    'navigationBarTheme.labelTextStyle',
    theme.navigationBarTheme.labelTextStyle?.resolve({}),
  ),
];

void _expectAdminStyles(ThemeData theme, List<String> families) {
  for (final (name, style) in _explicitStyles(theme)) {
    expect(style, isNotNull, reason: '$name must be an explicit admin style');
    if (style == null) continue;
    expect(
      style.fontFamilyFallback,
      families,
      reason: '$name must carry the manifest fallback order',
    );
  }
}

void _expectNoAdminFallback(ThemeData theme) {
  for (final (name, style) in _explicitStyles(theme)) {
    if (style == null) continue;
    expect(
      style.fontFamilyFallback == null || style.fontFamilyFallback!.isEmpty,
      isTrue,
      reason: '$name must not receive admin shard families',
    );
  }
}

void main() {
  testWidgets('字体加载、登录、准备与工作区使用同一明暗偏好', (tester) async {
    final manifest = Completer<AdminWebFontManifest>();
    final brightness = VisualBrightnessController(VisualBrightness.dark);
    addTearDown(brightness.dispose);
    final session = FakeAdminSessionPort(
      initial: const AdminSessionSnapshot(
        status: AdminAdmissionStatus.unauthenticated,
      ),
    );
    final preparation = FakeAdminWorkspacePreparation(ready: false);
    await tester.pumpWidget(
      AdminApp(
        session: session,
        bindings: shellTestBindings(),
        fontManifestLoader: () => manifest.future,
        preparation: preparation,
        visualBrightness: brightness,
      ),
    );
    await tester.pump();
    expect(
      Theme.of(
        tester.element(find.byKey(AdminFontManifestBootstrap.loadingKey)),
      ).brightness,
      Brightness.dark,
    );
    expect(
      tester.widget<Text>(find.text('请稍候')).style!.fontSize,
      Theme.of(tester.element(find.text('请稍候'))).textTheme.bodyMedium!.fontSize,
    );
    manifest.complete(_manifest());
    await tester.pumpAndSettle();
    expect(
      Theme.of(tester.element(find.byType(AdminLoginGate))).brightness,
      Brightness.dark,
    );
    session.emit(
      const AdminSessionSnapshot(
        status: AdminAdmissionStatus.admitted,
        principal: AdminPrincipal(
          userId: 'admin-1',
          displayName: '管理员',
          position: AdminPosition.administrator,
        ),
      ),
    );
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(
      find.byKey(AdminWorkspacePreparationGate.loadingKey),
      findsOneWidget,
    );
    expect(
      tester.widget<Text>(find.text('正在准备工作区')).style!.fontSize,
      Theme.of(tester.element(find.text('正在准备工作区')))
          .textTheme
          .bodyMedium!
          .fontSize,
    );
    expect(
      Theme.of(
        tester.element(find.byKey(AdminWorkspacePreparationGate.loadingKey)),
      ).brightness,
      Brightness.dark,
    );
    preparation.setReady(true);
    await tester.pumpAndSettle();
    expect(
      Theme.of(tester.element(find.byType(ShellTestPage))).brightness,
      Brightness.dark,
    );
    brightness.value = VisualBrightness.light;
    await tester.pumpAndSettle();
    expect(
      Theme.of(tester.element(find.byType(ShellTestPage))).brightness,
      Brightness.light,
    );
    expect(find.byType(ShellTestPage), findsOneWidget);
  });

  testWidgets('adminThemeAppliesManifestFallbackToEveryTextStyle', (
    tester,
  ) async {
    await _pumpAdminApp(tester, loader: () async => _manifest());
    final context = tester.element(find.byType(ShellTestPage).first);
    final theme = Theme.of(context);
    _expectAdminStyles(theme, _families);
    _expectAdminStyles(AppTheme.dark(fontFamilyFallback: _families), _families);

    final text = AppTextStyles.of(
      AppColors.adminLight,
      fontFamilyFallback: _families,
    );
    for (final style in [
      text.pageTitle,
      text.section,
      text.body,
      text.dense,
      text.nav,
      text.iconLabel,
    ]) {
      expect(style.fontFamilyFallback, _families);
    }
  });

  testWidgets('fourWeightAxisUsesManifestFallback', (tester) async {
    const weights = [
      FontWeight.w100,
      FontWeight.w400,
      FontWeight.w700,
      FontWeight.w900,
    ];
    final bindings = AdminPageBindings(
      goals: (context, state) => Column(
        children: [
          for (final weight in weights)
            Text(
              '中㐀㧀䄼',
              key: ValueKey<int>(weight.value),
              style: Theme.of(context).textTheme.bodyMedium!
                  .copyWith(fontWeight: weight),
            ),
        ],
      ),
    );
    await _pumpAdminApp(
      tester,
      loader: () async => _manifest(),
      bindings: bindings,
    );
    for (final weight in weights) {
      final text = tester.widget<Text>(find.byKey(ValueKey<int>(weight.value)));
      expect(text.style?.fontWeight, weight);
      expect(text.style?.fontFamilyFallback, _families);
    }
  });

  testWidgets('businessWidgetsKeepManifestFallbackThroughAppThemeText', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1600, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final repository = FakePersonnelRepository(
      records: <Personnel>[
        testPersonnel(
          id: 'u-3400',
          username: 'webperf_u3400',
          name: '㐀测试',
          position: PositionName.staff,
        ),
      ],
    );
    final bindings = AdminPageBindings(
      personnel: (context, state) =>
          AdminPersonnelPage(repository: repository, viewer: adminViewer),
    );
    await _pumpAdminApp(
      tester,
      loader: () async => _manifest(),
      bindings: bindings,
      initialLocation: '/personnel',
    );

    final pageContext = tester.element(find.byType(AdminPersonnelPage));
    final AppTextStyles text = AppTheme.text(pageContext);
    for (final (role, style) in <(String, TextStyle)>[
      ('pageTitle', text.pageTitle),
      ('section', text.section),
      ('body', text.body),
      ('dense', text.dense),
      ('nav', text.nav),
      ('iconLabel', text.iconLabel),
    ]) {
      expect(
        style.fontFamilyFallback,
        _families,
        reason: 'AppTheme.text(context).$role must keep the manifest order',
      );
    }

    // Check effective rendered styles, including fields inheriting DefaultTextStyle.
    final pane = find.byType(PersonnelDetailPane);
    expect(pane, findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
    for (final finder in [
      find.text('共 1 条'),
      find.text('姓名').first,
      find.text('㐀测试').first,
      find.descendant(of: pane, matching: find.text('㐀测试')).first,
      for (final label in ['姓名', '身份证号', '编辑资料'])
        find.descendant(of: pane, matching: find.text(label)),
    ]) {
      final rendered = tester.widget<RichText>(
        find.descendant(of: finder, matching: find.byType(RichText)),
      );
      expect(
        rendered.text.style?.fontFamilyFallback,
        _families,
        reason: 'Personnel table/detail must render with the ordered manifest fallback',
      );
    }
  });

  testWidgets('employeeThemeDoesNotInjectAdminFallback', (tester) async {
    final field = AppTheme.fieldLight();
    _expectNoAdminFallback(field);
    final fieldText = AppTextStyles.of(AppColors.fieldLight);
    for (final style in [
      fieldText.pageTitle,
      fieldText.section,
      fieldText.body,
      fieldText.dense,
      fieldText.nav,
      fieldText.iconLabel,
    ]) {
      expect(
        style.fontFamilyFallback == null || style.fontFamilyFallback!.isEmpty,
        isTrue,
      );
    }
    expect(
      field.textTheme.bodyMedium?.fontFamilyFallback == null ||
          field.textTheme.bodyMedium!.fontFamilyFallback!.isEmpty,
      isTrue,
    );

    late AppTextStyles fieldFromContext;
    await tester.pumpWidget(
      MaterialApp(
        theme: field,
        home: Builder(
          builder: (BuildContext context) {
            fieldFromContext = AppTheme.text(context);
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    for (final style in [
      fieldFromContext.pageTitle,
      fieldFromContext.section,
      fieldFromContext.body,
      fieldFromContext.dense,
      fieldFromContext.nav,
      fieldFromContext.iconLabel,
    ]) {
      expect(
        style.fontFamilyFallback == null || style.fontFamilyFallback!.isEmpty,
        isTrue,
      );
    }
  });

  testWidgets('firstLoginFrameWaitsForManifestBeforeAdminRoutes', (
    tester,
  ) async {
    final completer = Completer<AdminWebFontManifest>();
    final session = FakeAdminSessionPort(
      initial: const AdminSessionSnapshot(
        status: AdminAdmissionStatus.unauthenticated,
      ),
    );
    await tester.pumpWidget(
      AdminApp(
        session: session,
        bindings: shellTestBindings(),
        fontManifestLoader: () => completer.future,
        preparation: FakeAdminWorkspacePreparation(),
        initialLocation: '/personnel',
      ),
    );
    await tester.pump();
    expect(find.byKey(AdminFontManifestBootstrap.loadingKey), findsOneWidget);
    expect(find.byType(AdminLoginGate), findsNothing);
    expect(find.byType(ShellTestPage), findsNothing);

    completer.complete(_manifest());
    await tester.pumpAndSettle();
    expect(find.byType(AdminLoginGate), findsOneWidget);
    final context = tester.element(find.byType(AdminLoginGate));
    expect(
      Theme.of(context).textTheme.bodyMedium?.fontFamilyFallback,
      _families,
    );
  });

  testWidgets('manifestFailureShowsRetryAndReloads', (tester) async {
    var attempts = 0;
    Future<AdminWebFontManifest> loader() async {
      attempts += 1;
      if (attempts == 1) throw StateError('manifest unavailable');
      return _manifest();
    }

    final session = FakeAdminSessionPort(
      initial: const AdminSessionSnapshot(
        status: AdminAdmissionStatus.unauthenticated,
      ),
    );
    await tester.pumpWidget(
      AdminApp(
        session: session,
        bindings: shellTestBindings(),
        fontManifestLoader: loader,
        preparation: FakeAdminWorkspacePreparation(),
        initialLocation: '/login',
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(AdminFontManifestBootstrap.errorKey), findsOneWidget);
    expect(find.byKey(AdminFontManifestBootstrap.retryKey), findsOneWidget);
    expect(find.byType(AdminLoginGate), findsNothing);

    await tester.tap(find.byKey(AdminFontManifestBootstrap.retryKey));
    await tester.pumpAndSettle();
    expect(attempts, 2);
    expect(find.byType(AdminLoginGate), findsOneWidget);
  });
}
