import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pandora_actions/admin/admin_app.dart';
import 'package:pandora_actions/core/auth/auth.dart';
import 'package:pandora_actions/core/runtime/runtime_scope.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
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
import 'package:pandora_actions/field/style/field_visual_style_store.dart';

import '../../admin/shell/support/admin_shell_test_support.dart' as admin;
import '../../core/auth/fakes.dart' as auth;
import '../journal/support/journal_test_support.dart' hide pumpFrames;
import '../navigation/support/field_auth_harness.dart';
import 'style_app_support.dart';
import 'style_preview_support.dart';

class PreferenceStore implements FieldVisualStyleStore {
  String? raw;
  bool readFails = false;
  bool writeFails = false;
  int writes = 0;
  Completer<void>? writeGate;
  @override
  Future<String?> read() async {
    if (readFails) throw StateError('read');
    return raw;
  }

  @override
  Future<void> write(String style) async {
    writes++;
    await writeGate?.future;
    if (writeFails) throw StateError('write');
    raw = style;
  }
}

Future<void> mountProfile(
  WidgetTester tester,
  PreviewFixture f,
  FieldVisualStyleController style, {
  String mode = 'light',
}) async {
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
        child: FieldApp(visualStyle: style, dataSources: f.sources),
      ),
    ),
  );
  await pumpFrames(tester);
  GoRouter.of(tester.element(find.byType(FieldShell))).go('/profile');
  await pumpFrames(tester);
}

Future<void> showSwitch(WidgetTester tester) async {
  await Scrollable.ensureVisible(
    tester.element(find.byKey(ProfileThemeSwitch.rowKey)),
    alignment: .65,
  );
  await pumpFrames(tester);
}

Switch themeSwitch(WidgetTester tester) =>
    tester.widget<Switch>(find.byKey(ProfileThemeSwitch.switchKey));

void main() {
  test('本机主题优先级恢复与无效存储回退', () async {
    for (final initial in FieldVisualStyle.values) {
      for (final raw in [null, 'classic', 'cheerful', '', 'invalid']) {
        final store = PreferenceStore()..raw = raw;
        final c = FieldVisualStyleController(initial, store);
        await c.restore();
        final valid = raw == 'classic' || raw == 'cheerful';
        expect(c.value, valid ? FieldVisualStyle.parse(raw!) : initial);
        expect(c.storageWarning, raw != null && !valid ? isNotNull : isNull);
        c.dispose();
      }
    }
    final store = PreferenceStore()..readFails = true;
    final c = FieldVisualStyleController(FieldVisualStyle.classic, store);
    await c.restore();
    expect(c.value, FieldVisualStyle.classic);
    expect(c.storageWarning, contains('无法读取'));
    await c.select(FieldVisualStyle.cheerful);
    expect(store.raw, 'cheerful');
    expect(c.storageWarning, isNull);
    store.readFails = false;
    final restarted = FieldVisualStyleController(
      FieldVisualStyle.classic,
      store,
    );
    await restarted.restore();
    expect(restarted.value, FieldVisualStyle.cheerful);
    c.dispose();
    restarted.dispose();
  });

  testWidgets('我的主题行双向原地切换并保留业务状态', (tester) async {
    final f = PreviewFixture();
    addTearDown(f.dispose);
    final store = PreferenceStore();
    final style = FieldVisualStyleController(FieldVisualStyle.cheerful, store);
    addTearDown(style.dispose);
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
          dataSources: f.sources,
          slots: FieldPageSlots(journal: (_) => editor),
        ),
      ),
    );
    await pumpFrames(tester);
    final router = GoRouter.of(tester.element(find.byType(FieldShell)));
    router.go('/journal');
    await pumpFrames(tester);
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
    router.go('/profile');
    await pumpFrames(tester);
    final profile = tester.state(find.byType(FieldProfilePage));
    final session = f.runtime.session.state.session;
    final reads = (
      repo.todayLoadCount,
      repo.historyCallCount,
      repo.readCount,
      repo.taskCallCount,
      f.profileRepo.readProfileCalls,
      f.profileRepo.readStatsCalls,
      f.notifications.loads,
    );
    await showSwitch(tester);
    final password = find.byKey(ProfileOverviewSection.passwordEntryKey);
    final row = find.byKey(ProfileThemeSwitch.rowKey);
    expect(
      tester.getTopLeft(row).dy - tester.getBottomLeft(password).dy,
      AppSpace.xs,
    );
    PaperCard card(Finder finder) => tester.widget<PaperCard>(
      find.descendant(of: finder, matching: find.byType(PaperCard)).first,
    );
    expect(card(row).padding, card(password).padding);
    expect(card(row).hairline, card(password).hairline);
    expect(
      find.descendant(
        of: row,
        matching: find.byWidgetPredicate(
          (w) => w is PaperIcon && w.glyph == PaperGlyph.chevronRight,
        ),
      ),
      findsNothing,
    );
    expect(themeSwitch(tester).value, isTrue);
    await tester.tap(find.text('卡通主题'));
    await pumpFrames(tester);
    expect(themeSwitch(tester).value, isFalse);
    expect(find.text('办公主题'), findsOneWidget);
    expect(store.writes, 1);
    await tester.tap(find.byKey(ProfileThemeSwitch.switchKey));
    await pumpFrames(tester);
    expect(themeSwitch(tester).value, isTrue);
    expect(store.writes, 2);
    expect(store.raw, 'cheerful');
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
    router.go('/journal');
    await pumpFrames(tester);
    expect(tester.state(find.byType(JournalEditorPage)), same(editorState));
    expect(
      tester
          .widget<JournalEditorCard>(find.byType(JournalEditorCard))
          .controller,
      same(journal),
    );
    expect(journal.draft, draft);
    expect(journal.draft.body, '切换后必须保留的草稿');
    expect(journal.openBusinessDate, date);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('主题行浅深窄屏大字可操作并生成截图', (tester) async {
    addTearDown(() => resetPreviewView(tester));
    for (final mode in ['light', 'dark', 'narrow']) {
      final f = PreviewFixture();
      addTearDown(f.dispose);
      final style = FieldVisualStyleController(
        FieldVisualStyle.cheerful,
        PreferenceStore(),
      );
      addTearDown(style.dispose);
      await mountProfile(tester, f, style, mode: mode);
      await showSwitch(tester);
      expect(themeSwitch(tester).value, isTrue);
      expect(
        find.byKey(ProfileThemeSwitch.switchKey).hitTestable(),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await savePreview(tester, 'cartoon-$mode', folder: 'theme-switch');
      await tester.tap(find.byKey(ProfileThemeSwitch.switchKey));
      await pumpFrames(tester);
      expect(style.value, FieldVisualStyle.classic);
      expect(themeSwitch(tester).value, isFalse);
      expect(find.text('办公主题'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await savePreview(tester, 'office-$mode', folder: 'theme-switch');
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets('保存期间禁止重复切换且失败可重试', (tester) async {
    addTearDown(() => resetPreviewView(tester));
    final f = PreviewFixture();
    addTearDown(f.dispose);
    final store = PreferenceStore()
      ..writeGate = Completer<void>()
      ..writeFails = true;
    final style = FieldVisualStyleController(FieldVisualStyle.cheerful, store);
    addTearDown(style.dispose);
    await mountProfile(tester, f, style);
    await showSwitch(tester);
    final session = f.runtime.session.state.session;
    final calls = (
      f.profileRepo.readProfileCalls,
      f.profileRepo.readStatsCalls,
      f.profileRepo.updateCalls,
      f.profileRepo.passwordCalls,
      f.notifications.writes,
    );
    await tester.tap(find.text('卡通主题'));
    await tester.pump();
    expect(style.isSaving, isTrue);
    expect(themeSwitch(tester).onChanged, isNull);
    await tester.tap(find.text('办公主题'));
    await tester.pump();
    await style.select(FieldVisualStyle.cheerful);
    expect(store.writes, 1);
    expect(style.value, FieldVisualStyle.classic);
    store.writeGate!.complete();
    await pumpFrames(tester);
    expect(style.isSaving, isFalse);
    expect(find.textContaining('主题仅本次生效'), findsOneWidget);
    expect(style.value, FieldVisualStyle.classic);
    store.writeFails = false;
    store.writeGate = null;
    await tester.ensureVisible(find.byKey(ProfileThemeSwitch.retryKey));
    await tester.tap(find.byKey(ProfileThemeSwitch.retryKey));
    await pumpFrames(tester);
    expect(store.writes, 2);
    expect(store.raw, 'classic');
    expect(find.textContaining('主题仅本次生效'), findsNothing);
    expect(style.storageWarning, isNull);
    expect(f.runtime.session.state.session, same(session));
    expect((
      f.profileRepo.readProfileCalls,
      f.profileRepo.readStatsCalls,
      f.profileRepo.updateCalls,
      f.profileRepo.passwordCalls,
      f.notifications.writes,
    ), calls);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('生产默认根等待恢复并沿用保存的主题', (tester) async {
    const channel = MethodChannel(
      'plugins.it_nomads.com/flutter_secure_storage',
    );
    final readGate = Completer<String?>();
    final calls = <MethodCall>[];
    String? stored = 'classic';
    var firstRead = true;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      expect((call.arguments as Map)['key'], SecureFieldVisualStyleStore.key);
      if (call.method == 'read') {
        if (firstRead) {
          firstRead = false;
          return readGate.future;
        }
        return stored;
      }
      if (call.method == 'write') {
        stored = (call.arguments as Map)['value'] as String;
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
    await pumpFrames(tester);
    expect(find.byType(SharedLoginPage), findsOneWidget);
    expect(
      tester
          .widget<MaterialApp>(find.byType(MaterialApp))
          .theme!
          .extension<CheerfulSkin>(),
      isNull,
    );
    await runtime.session.login(username: 'a', password: 'a');
    await pumpFrames(tester);
    var router = GoRouter.of(tester.element(find.byType(FieldShell)));
    router.go('/profile');
    await pumpFrames(tester);
    await tester.ensureVisible(find.byKey(ProfileThemeSwitch.rowKey));
    expect(themeSwitch(tester).value, isFalse);
    await tester.tap(find.byKey(ProfileThemeSwitch.switchKey));
    await pumpFrames(tester);
    expect(stored, 'cheerful');
    await runtime.session.logout();
    await pumpFrames(tester);
    expect(find.byType(SharedLoginPage), findsOneWidget);
    expect(
      tester
          .widget<MaterialApp>(find.byType(MaterialApp))
          .theme!
          .extension<CheerfulSkin>(),
      isNotNull,
    );
    repository.session = auth.fakeSession(
      user: auth.fakeUser(id: 'another', displayName: '另一位员工'),
    );
    await runtime.session.login(username: 'b', password: 'b');
    await pumpFrames(tester);
    router = GoRouter.of(tester.element(find.byType(FieldShell)));
    router.go('/profile');
    await pumpFrames(tester);
    expect(themeSwitch(tester).value, isTrue);
    expect(calls.where((c) => c.method == 'write').length, 1);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(root());
    await pumpFrames(tester);
    expect(
      tester
          .widget<MaterialApp>(find.byType(MaterialApp))
          .theme!
          .extension<CheerfulSkin>(),
      isNotNull,
    );
    expect(calls.where((c) => c.method == 'read').length, 2);
    final count = calls.length;
    await tester.pumpWidget(AdminApp(session: admin.admittedSession()));
    await pumpFrames(tester);
    expect(calls.length, count);
    expect(find.byType(ProfileThemeSwitch), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
