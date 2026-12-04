import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pandora_actions/admin/admin_app.dart';
import 'package:pandora_actions/core/auth/auth.dart';
import 'package:pandora_actions/core/runtime/runtime_scope.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/theme/field_visual_style_store.dart';
import 'package:pandora_actions/core/theme/visual_brightness.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/field_app.dart';
import 'package:pandora_actions/main_field.dart' show fieldAppRoot;
import 'package:pandora_actions/field/splash/field_splash_screen.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_draft_store.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_editor_card.dart';
import 'package:pandora_actions/field/features/profile/profile_overview.dart';
import 'package:pandora_actions/field/features/profile/profile_theme_switch.dart';
import 'package:pandora_actions/field/navigation/field_page_slots.dart';
import 'package:pandora_actions/field/navigation/field_shell.dart';
import 'package:pandora_actions/field/pages/field_journal_page.dart';
import 'package:pandora_actions/field/pages/field_profile_page.dart';
import 'package:pandora_actions/field/style/field_visual_style.dart';

import '../../admin/shell/support/admin_shell_test_support.dart' as admin;
import '../../core/auth/fakes.dart' as auth;
import '../journal/support/journal_test_support.dart' hide pumpFrames;
import '../navigation/support/field_auth_harness.dart';
import 'style_preview_support.dart';

class PreferenceStore implements FieldVisualStyleStore {
  String? style;
  String? brightness;
  bool failStyleRead = false;
  bool failBrightnessRead = false;
  bool failStyleWrite = false;
  bool failBrightnessWrite = false;
  Completer<void>? styleWriteGate;
  Completer<void>? brightnessWriteGate;
  int styleWrites = 0;
  int brightnessWrites = 0;

  @override
  Future<String?> read() async {
    if (failStyleRead) throw StateError('read style');
    return style;
  }

  @override
  Future<void> write(String value) async {
    styleWrites++;
    await styleWriteGate?.future;
    if (failStyleWrite) throw StateError('write style');
    style = value;
  }

  @override
  Future<String?> readBrightness() async {
    if (failBrightnessRead) throw StateError('read brightness');
    return brightness;
  }

  @override
  Future<void> writeBrightness(String value) async {
    brightnessWrites++;
    await brightnessWriteGate?.future;
    if (failBrightnessWrite) throw StateError('write brightness');
    brightness = value;
  }
}

Future<void> _pumpFrames(WidgetTester tester, {int frames = 12}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void _setViewport(WidgetTester tester, {String mode = 'light'}) {
  tester.view.physicalSize = mode == 'narrow'
      ? const Size(320, 844)
      : const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  tester.view.padding = const FakeViewPadding(top: 24, bottom: 16);
  tester.platformDispatcher.platformBrightnessTestValue = mode == 'dark'
      ? Brightness.dark
      : Brightness.light;
  tester.platformDispatcher.textScaleFactorTestValue = mode == 'narrow'
      ? 1.5
      : 1;
  addTearDown(() {
    tester.view.reset();
    tester.platformDispatcher.clearPlatformBrightnessTestValue();
    tester.platformDispatcher.clearTextScaleFactorTestValue();
  });
}

Future<void> mountProfile(
  WidgetTester tester,
  PreviewFixture f, {
  required FieldVisualStyleController style,
  required VisualBrightnessController brightness,
  String mode = 'light',
}) async {
  _setViewport(tester, mode: mode);
  await tester.runAsync(() async {
    final font = FontLoader(AppTheme.fontFamily)
      ..addFont(rootBundle.load('assets/fonts/NotoSansSC-VF.ttf'));
    await font.load();
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
  });
  await f.runtime.session.login(username: 'preview', password: 'preview');
  await tester.pumpWidget(
    RepaintBoundary(
      key: previewBoundary,
      child: RuntimeScope(
        handle: f.runtime,
        child: FieldApp(
          visualStyle: style,
          visualBrightness: brightness,
          dataSources: f.sources,
        ),
      ),
    ),
  );
  await _pumpFrames(tester);
  GoRouter.of(tester.element(find.byType(FieldShell))).go('/profile');
  await _pumpFrames(tester);
}

Future<void> showSwitch(WidgetTester tester) async {
  await Scrollable.ensureVisible(
    tester.element(find.byKey(ProfileThemeSwitch.rowKey)),
    alignment: .65,
  );
  await _pumpFrames(tester);
}

Finder get _styleButton => find.byKey(ProfileThemeSwitch.styleKey);
Finder get _brightnessButton => find.byKey(ProfileThemeSwitch.brightnessKey);

PaperButton _paperButton(WidgetTester tester, Finder finder) =>
    tester.widget<PaperButton>(finder);

Future<void> _tapStyle(WidgetTester tester) async {
  await tester.tap(_styleButton);
  await _pumpFrames(tester);
}

Future<void> _tapBrightness(WidgetTester tester) async {
  await tester.tap(_brightnessButton);
  await _pumpFrames(tester);
}

/// 在日志草稿、路由和会话都存在时切换主题，验证只重绘视觉。
Future<void> _switchPreservesJournal(
  WidgetTester tester, {
  required bool switchStyle,
  required bool switchBrightness,
  String mode = 'light',
}) async {
  _setViewport(tester, mode: mode);
  final f = PreviewFixture();
  addTearDown(f.dispose);
  final store = PreferenceStore();
  final style = FieldVisualStyleController(FieldVisualStyle.cheerful, store);
  final brightness = VisualBrightnessController(VisualBrightness.system, store);
  addTearDown(style.dispose);
  addTearDown(brightness.dispose);
  final repo = FakeJournalRepository();
  final editor = JournalEditorPage(
    repository: repo,
    clock: TestJournalClock(DateTime.utc(2026, 11, 13, 1)),
    businessDate: DateTime.utc(2026, 11, 12),
    draftStore: InMemoryJournalDraftStore(),
  );
  await f.runtime.session.login(username: 'preview', password: 'preview');
  await tester.pumpWidget(
    RuntimeScope(
      handle: f.runtime,
      child: FieldApp(
        visualStyle: style,
        visualBrightness: brightness,
        dataSources: f.sources,
        slots: FieldPageSlots(journal: (_) => editor),
      ),
    ),
  );
  await _pumpFrames(tester);
  final router = GoRouter.of(tester.element(find.byType(FieldShell)));
  router.go('/journal');
  await _pumpFrames(tester);
  await tester.enterText(
    find.byKey(const Key('journal-body-field')),
    '切换后必须保留的草稿',
  );
  await tester.pump();
  final editorState = tester.state(find.byType(JournalEditorPage));
  final journal = tester
      .widget<JournalEditorCard>(find.byType(JournalEditorCard))
      .controller;
  final draft = journal.draft, date = journal.openBusinessDate;
  final session = f.runtime.session.state.session;

  router.go('/profile');
  await _pumpFrames(tester);
  await showSwitch(tester);
  final profile = tester.state(find.byType(FieldProfilePage));
  final reads = (
    repo.todayLoadCount,
    repo.historyCallCount,
    repo.readCount,
    repo.taskCallCount,
    f.profileRepo.readProfileCalls,
    f.profileRepo.readStatsCalls,
    f.notifications.loads,
  );
  // 仅明暗切换不改变布局；记录滚动到主题按钮后的真实偏移并保持。
  final brightnessOnly = switchBrightness && !switchStyle;
  final ScrollPosition? profileScroll = brightnessOnly
      ? tester
            .state<ScrollableState>(
              find
                  .descendant(
                    of: find.byKey(ProfileOverviewSection.scrollKey),
                    matching: find.byType(Scrollable),
                  )
                  .first,
            )
            .position
      : null;
  final double? scrollPixels = profileScroll?.pixels;
  if (switchStyle) await _tapStyle(tester);
  if (switchBrightness) await _tapBrightness(tester);
  if (brightnessOnly) {
    expect(profileScroll!.pixels, scrollPixels);
  }
  expect(router.routeInformationProvider.value.uri.path, '/profile');
  expect(GoRouter.of(tester.element(find.byType(FieldShell))), same(router));
  expect(tester.state(find.byType(FieldProfilePage)), same(profile));
  expect(f.runtime.session.state.session, same(session));
  expect((
    repo.todayLoadCount,
    repo.historyCallCount,
    repo.readCount,
    repo.taskCallCount,
    f.profileRepo.readProfileCalls,
    f.profileRepo.readStatsCalls,
    f.notifications.loads,
  ), reads);
  expect(
    (
      f.profileRepo.updateCalls,
      f.profileRepo.passwordCalls,
      f.notifications.writes,
      repo.saveCount,
    ),
    (0, 0, 0, 0),
  );
  expect(store.styleWrites, switchStyle ? 1 : 0);
  expect(store.brightnessWrites, switchBrightness ? 1 : 0);
  if (mode == 'narrow') {
    expect(_styleButton.hitTestable(), findsOneWidget);
    expect(_brightnessButton.hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  }

  router.go('/journal');
  await _pumpFrames(tester);
  expect(tester.state(find.byType(JournalEditorPage)), same(editorState));
  expect(
    tester.widget<JournalEditorCard>(find.byType(JournalEditorCard)).controller,
    same(journal),
  );
  expect(journal.draft, draft);
  expect(journal.draft.body, '切换后必须保留的草稿');
  expect(journal.openBusinessDate, date);
  expect(tester.takeException(), isNull);
  await tester.pumpWidget(const SizedBox.shrink());
}

void main() {
  testWidgets('两个并排主题按钮显示当前状态', (tester) async {
    final f = PreviewFixture();
    addTearDown(f.dispose);
    final style = FieldVisualStyleController(FieldVisualStyle.cheerful);
    final brightness = VisualBrightnessController(VisualBrightness.system);
    addTearDown(style.dispose);
    addTearDown(brightness.dispose);
    await mountProfile(tester, f, style: style, brightness: brightness);
    await showSwitch(tester);

    expect(find.byType(Switch), findsNothing);
    expect(find.byType(Expanded), findsWidgets);
    expect(
      find.ancestor(of: _styleButton, matching: find.byType(Expanded)),
      findsWidgets,
    );
    expect(
      find.ancestor(of: _brightnessButton, matching: find.byType(Expanded)),
      findsWidgets,
    );
    expect(find.text('卡通主题'), findsOneWidget);
    expect(find.text('白天'), findsOneWidget);
    expect(_paperButton(tester, _styleButton).cartoon, isTrue);
    expect(_paperButton(tester, _brightnessButton).cartoon, isTrue);
    expect(_paperButton(tester, _styleButton).semanticHint, '切换到办公主题');
    expect(_paperButton(tester, _brightnessButton).semanticHint, '切换到夜间模式');
    expect(
      tester.getTopLeft(_styleButton).dy,
      tester.getTopLeft(_brightnessButton).dy,
    );

    await _tapStyle(tester);
    expect(find.text('办公主题'), findsOneWidget);
    expect(_paperButton(tester, _styleButton).cartoon, isFalse);
    expect(_paperButton(tester, _styleButton).semanticHint, '切换到卡通主题');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('风格与明暗分别保存且互不覆盖', (tester) async {
    final f = PreviewFixture();
    addTearDown(f.dispose);
    final store = PreferenceStore();
    final style = FieldVisualStyleController(FieldVisualStyle.cheerful, store);
    final brightness = VisualBrightnessController(
      VisualBrightness.system,
      store,
    );
    addTearDown(style.dispose);
    addTearDown(brightness.dispose);
    await mountProfile(tester, f, style: style, brightness: brightness);
    await showSwitch(tester);

    await _tapStyle(tester);
    expect(style.value, FieldVisualStyle.classic);
    expect(store.style, 'classic');
    expect(store.brightness, isNull);
    await _tapBrightness(tester);
    expect(brightness.value, VisualBrightness.dark);
    expect(store.style, 'classic');
    expect(store.brightness, 'dark');
    expect(store.styleWrites, 1);
    expect(store.brightnessWrites, 1);
    expect(find.text('办公主题'), findsOneWidget);
    expect(find.text('夜间'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('主题保存失败按偏好提示与重试', (tester) async {
    final f = PreviewFixture();
    addTearDown(f.dispose);
    final store = PreferenceStore()..failStyleWrite = true;
    final style = FieldVisualStyleController(FieldVisualStyle.cheerful, store);
    final brightness = VisualBrightnessController(
      VisualBrightness.system,
      store,
    );
    addTearDown(style.dispose);
    addTearDown(brightness.dispose);
    await mountProfile(tester, f, style: style, brightness: brightness);
    await showSwitch(tester);

    await _tapStyle(tester);
    expect(find.text('风格设置未保存'), findsOneWidget);
    expect(find.textContaining('主题仅本次生效'), findsOneWidget);
    expect(find.text('明暗设置未保存'), findsNothing);
    store.failStyleWrite = false;
    await tester.tap(find.byKey(ProfileThemeSwitch.styleRetryKey));
    await _pumpFrames(tester);
    expect(find.text('风格设置未保存'), findsNothing);
    expect(store.style, 'classic');

    store.failBrightnessWrite = true;
    await _tapBrightness(tester);
    expect(find.text('明暗设置未保存'), findsOneWidget);
    expect(find.textContaining('明暗设置仅本次生效'), findsOneWidget);
    expect(find.text('风格设置未保存'), findsNothing);
    final styleWrites = store.styleWrites;
    store.failBrightnessWrite = false;
    await tester.tap(find.byKey(ProfileThemeSwitch.brightnessRetryKey));
    await _pumpFrames(tester);
    expect(find.text('明暗设置未保存'), findsNothing);
    expect(store.brightness, 'dark');
    expect(store.styleWrites, styleWrites);
    expect(style.value, FieldVisualStyle.classic);
    expect(brightness.value, VisualBrightness.dark);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('320宽大字两个主题按钮可达且保留草稿', (tester) async {
    await _switchPreservesJournal(
      tester,
      switchStyle: true,
      switchBrightness: true,
      mode: 'narrow',
    );
  });

  testWidgets('保存期间只锁对应主题按钮', (tester) async {
    final f = PreviewFixture();
    addTearDown(f.dispose);
    final store = PreferenceStore()
      ..styleWriteGate = Completer<void>()
      ..brightnessWriteGate = Completer<void>();
    final style = FieldVisualStyleController(FieldVisualStyle.cheerful, store);
    final brightness = VisualBrightnessController(
      VisualBrightness.system,
      store,
    );
    addTearDown(style.dispose);
    addTearDown(brightness.dispose);
    await mountProfile(tester, f, style: style, brightness: brightness);
    await showSwitch(tester);

    await tester.tap(_styleButton);
    await tester.pump();
    expect(style.isSaving, isTrue);
    expect(_paperButton(tester, _styleButton).onPressed, isNull);
    expect(_paperButton(tester, _brightnessButton).onPressed, isNotNull);
    await tester.tap(_styleButton, warnIfMissed: false);
    await tester.pump();
    expect(store.styleWrites, 1);

    await tester.tap(_brightnessButton);
    await tester.pump();
    expect(brightness.isSaving, isTrue);
    expect(_paperButton(tester, _brightnessButton).onPressed, isNull);
    expect(store.brightnessWrites, 1);
    store.styleWriteGate!.complete();
    await _pumpFrames(tester);
    expect(style.isSaving, isFalse);
    expect(store.styleWrites, 1);
    store.brightnessWriteGate!.complete();
    await _pumpFrames(tester);
    expect(brightness.isSaving, isFalse);
    expect(store.brightnessWrites, 1);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('缺省classic与cheerful启动使用同一主题源', (tester) async {
    for (final style in <FieldVisualStyle>[
      FieldVisualStyle.configured(),
      FieldVisualStyle.classic,
      FieldVisualStyle.cheerful,
    ]) {
      final f = PreviewFixture();
      addTearDown(f.dispose);
      final styleController = FieldVisualStyleController(style);
      final brightness = VisualBrightnessController(VisualBrightness.light);
      addTearDown(styleController.dispose);
      addTearDown(brightness.dispose);
      await f.runtime.session.login(username: 'preview', password: 'preview');
      await tester.pumpWidget(
        RuntimeScope(
          handle: f.runtime,
          child: FieldApp(
            visualStyle: styleController,
            visualBrightness: brightness,
            dataSources: f.sources,
          ),
        ),
      );
      await _pumpFrames(tester);
      final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
      final skin = app.theme?.extension<CheerfulSkin>();
      if (style == FieldVisualStyle.classic) {
        expect(skin, isNull);
      } else {
        expect(skin, isNotNull);
      }
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    }
  });

  testWidgets('两个并排主题按钮切换保留日志草稿与路由', (tester) async {
    await _switchPreservesJournal(
      tester,
      switchStyle: true,
      switchBrightness: true,
    );
  });

  test('非法PANDORA_FIELD_STYLE启动明确失败', () {
    const configured = String.fromEnvironment(
      'PANDORA_FIELD_STYLE',
      defaultValue: 'cheerful',
    );
    if (configured == 'invalid') {
      expect(() => FieldVisualStyleController(), throwsA(isA<ArgumentError>()));
    } else {
      expect(
        () => FieldVisualStyle.configured(rawValue: 'not-a-style'),
        throwsA(isA<ArgumentError>()),
      );
    }
    expect(FieldVisualStyle.parse('classic'), FieldVisualStyle.classic);
    expect(FieldVisualStyle.parse('cheerful'), FieldVisualStyle.cheerful);
  });

  testWidgets('我的页风格按钮原地切换并保留业务状态', (tester) async {
    final f = PreviewFixture();
    addTearDown(f.dispose);
    final store = PreferenceStore();
    final style = FieldVisualStyleController(FieldVisualStyle.cheerful, store);
    final brightness = VisualBrightnessController(
      VisualBrightness.system,
      store,
    );
    addTearDown(style.dispose);
    addTearDown(brightness.dispose);
    await mountProfile(tester, f, style: style, brightness: brightness);
    await showSwitch(tester);
    final router = GoRouter.of(tester.element(find.byType(FieldShell)));
    final profile = tester.state(find.byType(FieldProfilePage));
    final session = f.runtime.session.state.session;
    final calls = (
      f.profileRepo.readProfileCalls,
      f.profileRepo.readStatsCalls,
      f.profileRepo.updateCalls,
      f.notifications.writes,
    );

    await _tapStyle(tester);
    expect(find.text('办公主题'), findsOneWidget);
    expect(router.routeInformationProvider.value.uri.path, '/profile');
    expect(GoRouter.of(tester.element(find.byType(FieldShell))), same(router));
    expect(tester.state(find.byType(FieldProfilePage)), same(profile));
    expect(f.runtime.session.state.session, same(session));
    expect((
      f.profileRepo.readProfileCalls,
      f.profileRepo.readStatsCalls,
      f.profileRepo.updateCalls,
      f.notifications.writes,
    ), calls);
    expect(store.style, 'classic');
    expect(store.brightness, isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('生产默认根等待恢复并沿用保存的风格', (tester) async {
    const channel = MethodChannel(
      'plugins.it_nomads.com/flutter_secure_storage',
    );
    final readGate = Completer<String?>();
    final calls = <MethodCall>[];
    String? storedStyle = 'classic';
    String? storedBrightness = 'dark';
    var firstStyleRead = true;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      final key = (call.arguments as Map)['key'];
      if (call.method == 'read' && key == SecureFieldVisualStyleStore.key) {
        if (firstStyleRead) {
          firstStyleRead = false;
          return readGate.future;
        }
        return storedStyle;
      }
      if (call.method == 'read' &&
          key == SecureFieldVisualStyleStore.brightnessKey) {
        return storedBrightness;
      }
      if (call.method == 'write') {
        final value = (call.arguments as Map)['value'] as String;
        if (key == SecureFieldVisualStyleStore.key) {
          storedStyle = value;
        } else if (key == SecureFieldVisualStyleStore.brightnessKey) {
          storedBrightness = value;
        }
        return null;
      }
      throw StateError('unexpected storage action');
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final repository = auth.FakeAuthRepository();
    final runtime = await FieldAuthHarness.signedOutRuntime(
      repository: repository,
    );
    addTearDown(runtime.dispose);

    Widget root() => fieldAppRoot(runtime, splashMinimum: Duration.zero);
    await tester.pumpWidget(root());
    await tester.pump();
    expect(find.byType(FieldSplashScreen), findsOneWidget);
    expect(find.byType(SharedLoginPage), findsNothing);
    readGate.complete('classic');
    await _pumpFrames(tester);
    expect(find.byType(SharedLoginPage), findsOneWidget);
    final loginApp = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(loginApp.themeMode, ThemeMode.dark);
    expect(loginApp.theme?.extension<CheerfulSkin>(), isNull);

    await runtime.session.login(username: 'a', password: 'a');
    await _pumpFrames(tester);
    var router = GoRouter.of(tester.element(find.byType(FieldShell)));
    router.go('/profile');
    await _pumpFrames(tester);
    await tester.ensureVisible(find.byKey(ProfileThemeSwitch.rowKey));
    expect(find.text('办公主题'), findsOneWidget);
    await tester.tap(_styleButton);
    await _pumpFrames(tester);
    expect(storedStyle, 'cheerful');
    await runtime.session.logout();
    await _pumpFrames(tester);
    expect(find.byType(SharedLoginPage), findsOneWidget);

    repository.session = auth.fakeSession(
      user: auth.fakeUser(id: 'another', displayName: '另一位员工'),
    );
    await runtime.session.login(username: 'b', password: 'b');
    await _pumpFrames(tester);
    router = GoRouter.of(tester.element(find.byType(FieldShell)));
    router.go('/profile');
    await _pumpFrames(tester);
    expect(find.text('卡通主题'), findsOneWidget);
    expect(find.text('夜间'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(root());
    await _pumpFrames(tester);
    final restored = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(restored.themeMode, ThemeMode.dark);
    expect(restored.theme?.extension<CheerfulSkin>(), isNotNull);
    final count = calls.length;
    await tester.pumpWidget(AdminApp(session: admin.admittedSession()));
    await _pumpFrames(tester);
    expect(calls.length, count);
    expect(find.byType(ProfileThemeSwitch), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('保存期间禁止重复切换风格且失败可重试', (tester) async {
    final f = PreviewFixture();
    addTearDown(f.dispose);
    final store = PreferenceStore()
      ..styleWriteGate = Completer<void>()
      ..failStyleWrite = true;
    final style = FieldVisualStyleController(FieldVisualStyle.cheerful, store);
    final brightness = VisualBrightnessController(
      VisualBrightness.system,
      store,
    );
    addTearDown(style.dispose);
    addTearDown(brightness.dispose);
    await mountProfile(tester, f, style: style, brightness: brightness);
    await showSwitch(tester);
    final session = f.runtime.session.state.session;

    await tester.tap(_styleButton);
    await tester.pump();
    expect(style.isSaving, isTrue);
    expect(_paperButton(tester, _styleButton).onPressed, isNull);
    await tester.tap(_styleButton, warnIfMissed: false);
    await tester.pump();
    expect(store.styleWrites, 1);
    store.styleWriteGate!.complete();
    await _pumpFrames(tester);
    expect(style.isSaving, isFalse);
    expect(find.textContaining('主题仅本次生效'), findsOneWidget);
    expect(style.value, FieldVisualStyle.classic);

    store
      ..failStyleWrite = false
      ..styleWriteGate = null;
    await tester.ensureVisible(find.byKey(ProfileThemeSwitch.styleRetryKey));
    await tester.tap(find.byKey(ProfileThemeSwitch.styleRetryKey));
    await _pumpFrames(tester);
    expect(store.styleWrites, 2);
    expect(store.style, 'classic');
    expect(find.textContaining('主题仅本次生效'), findsNothing);
    expect(f.runtime.session.state.session, same(session));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('系统明暗变化保留员工端路由与草稿', (tester) async {
    _setViewport(tester);
    final f = PreviewFixture();
    addTearDown(f.dispose);
    final store = PreferenceStore();
    final style = FieldVisualStyleController(FieldVisualStyle.cheerful, store);
    final brightness = VisualBrightnessController(
      VisualBrightness.system,
      store,
    );
    addTearDown(style.dispose);
    addTearDown(brightness.dispose);
    final repo = FakeJournalRepository();
    final editor = JournalEditorPage(
      repository: repo,
      clock: TestJournalClock(DateTime.utc(2026, 11, 13, 1)),
      businessDate: DateTime.utc(2026, 11, 12),
      draftStore: InMemoryJournalDraftStore(),
    );
    await f.runtime.session.login(username: 'preview', password: 'preview');
    await tester.pumpWidget(
      RuntimeScope(
        handle: f.runtime,
        child: FieldApp(
          visualStyle: style,
          visualBrightness: brightness,
          dataSources: f.sources,
          slots: FieldPageSlots(journal: (_) => editor),
        ),
      ),
    );
    await _pumpFrames(tester);
    final router = GoRouter.of(tester.element(find.byType(FieldShell)));
    router.go('/journal');
    await _pumpFrames(tester);
    await tester.enterText(
      find.byKey(const Key('journal-body-field')),
      '系统切换时保留草稿',
    );
    await tester.pump();
    final editorState = tester.state(find.byType(JournalEditorPage));
    final journal = tester
        .widget<JournalEditorCard>(find.byType(JournalEditorCard))
        .controller;
    final draft = journal.draft;

    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await _pumpFrames(tester);
    expect(
      Theme.of(tester.element(find.byType(FieldShell))).brightness,
      Brightness.dark,
    );
    expect(router.routeInformationProvider.value.uri.path, '/journal');
    expect(tester.state(find.byType(JournalEditorPage)), same(editorState));
    expect(
      tester
          .widget<JournalEditorCard>(find.byType(JournalEditorCard))
          .controller,
      same(journal),
    );
    expect(journal.draft, draft);
    expect(store.brightnessWrites, 0);
    expect(store.styleWrites, 0);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('明暗切换保留日志草稿与路由', (tester) async {
    await _switchPreservesJournal(
      tester,
      switchStyle: false,
      switchBrightness: true,
    );
  });
}
