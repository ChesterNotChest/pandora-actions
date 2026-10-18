import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_draft_store.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_entry.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_task_ref.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_layout.dart';
import 'package:pandora_actions/field/navigation/field_page_actions.dart';
import 'package:pandora_actions/field/navigation/field_page_visibility.dart';
import 'package:pandora_actions/field/navigation/field_tab.dart';
import 'package:pandora_actions/field/navigation/field_tabs.dart';
import 'package:pandora_actions/field/pages/field_journal_page.dart';

import 'support/journal_test_support.dart';

/// 真实页面 + 真实外壳约束 + 内嵌 NotoSansSC 的 golden 截图。
///
/// 页面是生产 `FieldJournalPage`，外壳补齐与 `FieldShell` 等价的首屏占用：
/// 顶部状态栏安全区 24、页面页眉自身占用、底部五入口 `NavigationBar` 64。
/// 这样 70% 与「历史日志」首屏可见性都按真实可用内容高度判断，而不是按无壳
/// 的整块画布误测。
///
/// 这里用 golden 采集管线，但比较器只把 PNG 落到 `.cache/ui-audit/fixes/journal/`
/// 作为可目视检查的审计证据；像素基线不作为仓库长期门禁，布局与可达性由下面
/// 的真实组件断言守住。原生 golden 使用逻辑像素尺寸（360×800 / 390×844）。
Future<void> _loadFonts() async {
  final ByteData noto = await rootBundle.load('assets/fonts/NotoSansSC-VF.ttf');
  final FontLoader notoLoader = FontLoader('NotoSansSC');
  notoLoader.addFont(Future<ByteData>.value(noto));
  await notoLoader.load();

  // flutter_test 的测试资源里带有 SDK 的 MaterialIcons 字体；
  // 明确加载它，避免截图里的 Material 图标回退成方框。
  final ByteData materialIcons = await rootBundle.load(
    'fonts/MaterialIcons-Regular.otf',
  );
  final FontLoader iconLoader = FontLoader('MaterialIcons');
  iconLoader.addFont(Future<ByteData>.value(materialIcons));
  await iconLoader.load();
}

Directory _repositoryRoot() {
  Directory dir = Directory.current.absolute;
  while (true) {
    if (Directory('${dir.path}/.cache/ui-audit').existsSync() ||
        Directory('${dir.path}/.git').existsSync()) {
      return dir;
    }
    final Directory parent = dir.parent;
    if (parent.path == dir.path) return Directory.current.absolute;
    dir = parent;
  }
}

class _JournalGoldenComparator extends GoldenFileComparator {
  _JournalGoldenComparator(this.outputDirectory);

  final Directory outputDirectory;

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
    // PNG 签名与最小体积：采集失败时不要静默写出空文件。
    const List<int> signature = <int>[137, 80, 78, 71, 13, 10, 26, 10];
    if (imageBytes.length < 128 ||
        !Iterable<int>.generate(signature.length)
            .every((int i) => imageBytes[i] == signature[i])) {
      throw TestFailure('golden capture did not produce a valid PNG: $golden');
    }
    final File output = File('${outputDirectory.path}/${golden.path}');
    await output.parent.create(recursive: true);
    await output.writeAsBytes(imageBytes, flush: true);
    return true;
  }

  @override
  Future<void> update(Uri golden, Uint8List imageBytes) =>
      compare(imageBytes, golden);

  @override
  Uri getTestUri(Uri key, int? version) => key;
}

String _longTaskTitle =
    '跨部门联调与验收：检查日志编辑卡片在窄屏、放大字号与软键盘弹出时，'
    '引用任务、保存和重写是否仍然完整可到达';

JournalEntry _longReferenceEntry() {
  return sampleEntry(
    worked: '完成日志页的版面整理，补齐窄屏、放大字号和键盘场景的回归验证。',
    plan: '明天继续核对历史入口和引用任务的返回位置，并整理审计截图。',
    references: <JournalTaskRef>[
      sampleTask(
        'long-reference',
        title: _longTaskTitle,
        status: TaskStatus.ongoing,
      ),
      sampleTask(
        'short-reference',
        title: '整理需求清单',
        status: TaskStatus.pendingReview,
      ),
    ],
  );
}

Future<GlobalKey> _pumpJournal(
  WidgetTester tester, {
  required Size size,
  required Brightness brightness,
  required JournalDraftStore draftStore,
  double textScale = 1.0,
  double keyboardInset = 0,
  JournalEntry? entry,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.view.viewInsets = FakeViewPadding(bottom: keyboardInset);
  addTearDown(tester.view.reset);

  final FieldPageVisibilityController visibility =
      FieldPageVisibilityController(visible: true);
  addTearDown(visibility.dispose);
  final FieldPageActions actions = FieldPageActions(
    openTaskDetail: (_) {},
    openJournalDetail: (_) {},
    setJournalFace: (_) {},
    goToBranch: (_) {},
  );

  final GlobalKey captureKey = GlobalKey();
  final FakeJournalRepository repository = FakeJournalRepository(
    todayEntry: entry ?? _longReferenceEntry(),
  );

  // 与真实 `FieldShell` 的首屏高度约束一致：顶部状态栏 24 + 页面页眉 +
  // 底部五入口导航 64。只套 shell，不改生产的日志页/业务控件。
  final Widget shell = Scaffold(
    body: FieldPageVisibilityScope(
      controller: visibility,
      isVisible: true,
      child: FieldPageActionsScope(
        actions: actions,
        child: FieldJournalPage(
          repository: repository,
          clock: TestJournalClock(journalTestInstant),
          draftStore: draftStore,
        ),
      ),
    ),
    bottomNavigationBar: NavigationBar(
      height: 64,
      selectedIndex: 2,
      onDestinationSelected: (_) {},
      destinations: <Widget>[
        for (final FieldTabDescriptor descriptor
            in FieldTabRegistry.descriptors)
          NavigationDestination(
            icon: PaperIcon(descriptor.glyph, size: descriptor.iconSize),
            selectedIcon: PaperIcon(
              descriptor.glyph,
              size: descriptor.iconSize,
            ),
            label: descriptor.label,
            tooltip: descriptor.tooltip,
          ),
      ],
    ),
  );

  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: brightness == Brightness.dark ? AppTheme.dark() : AppTheme.light(),
      home: Builder(
        builder: (BuildContext context) => MediaQuery(
          // 从测试视图继承 size / viewInsets：键盘用例可以在首帧后真的改变
          // `tester.view.viewInsets`，页面随之收到新的可用高度。
          data: MediaQuery.of(context).copyWith(
            // 模拟状态栏；页面自己的页眉用 SafeArea 消费它。
            padding: const EdgeInsets.only(top: 24),
            viewPadding: const EdgeInsets.only(top: 24),
            textScaler: TextScaler.linear(textScale),
          ),
          child: RepaintBoundary(key: captureKey, child: shell),
        ),
      ),
    ),
  );

  // 读取当天日志只需有限帧；不 pumpAndSettle，长任务名的自动滚动 Timer
  // 会让 settle 永远等不到「静止」。
  await tester.pump();
  for (int i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 40));
  }
  return captureKey;
}

Future<void> _capture(
  WidgetTester tester,
  GlobalKey captureKey,
  String name,
) async {
  final GoldenFileComparator previous = goldenFileComparator;
  goldenFileComparator = _JournalGoldenComparator(
    Directory('${_repositoryRoot().path}/.cache/ui-audit/fixes/journal'),
  );
  addTearDown(() => goldenFileComparator = previous);
  await expectLater(find.byKey(captureKey), matchesGoldenFile(name));
}

Finder _workedField() => find.byType(PaperTextField).at(0);

Finder _planField() => find.byType(PaperTextField).at(1);

Finder _outerScrollable() => find
    .descendant(
      of: find.byKey(const Key('journal-body')),
      matching: find.byType(Scrollable),
    )
    .first;

Future<void> _scrollPageToBottom(WidgetTester tester) async {
  final ScrollableState scrollable = tester.state<ScrollableState>(
    _outerScrollable(),
  );
  scrollable.position.jumpTo(scrollable.position.maxScrollExtent);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 16));
}

void _expectNoOverflow(WidgetTester tester) {
  expect(tester.takeException(), isNull);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await _loadFonts();
  });

  testWidgets('360×800 浅色：长引用可见，编辑区约 70% 下限，历史入口在首屏', (
    WidgetTester tester,
  ) async {
    final GlobalKey captureKey = await _pumpJournal(
      tester,
      size: const Size(360, 800),
      brightness: Brightness.light,
      draftStore: InMemoryJournalDraftStore(),
    );

    final Rect body = tester.getRect(find.byKey(const Key('journal-body')));
    final Rect date = tester.getRect(find.byKey(const Key('journal-date-bar')));
    final Rect editor = tester.getRect(
      find.byKey(const Key('journal-editor-area')),
    );
    final Rect entry = tester.getRect(
      find.byKey(const Key('journal-history-entry')),
    );
    final Rect nav = tester.getRect(find.byType(NavigationBar));
    final BuildContext pageContext = tester.element(
      find.byType(FieldJournalPage),
    );
    final Rect reference = tester.getRect(
      find.byKey(const ValueKey<String>('journal-reference-long-reference')),
    );
    final Rect save = tester.getRect(
      find.byKey(const Key('journal-save-button')),
    );
    final Rect rewrite = tester.getRect(
      find.byKey(const Key('journal-rewrite-button')),
    );

    // 真实外壳约束：状态栏 24 与 64 高的底部五入口导航都已占用。
    expect(MediaQuery.of(pageContext).padding.top, 24);
    expect(nav.height, 64);
    expect(nav.bottom, closeTo(800, 0.5));
    expect(body.height, lessThan(800 - nav.height - 24));
    // 顶部不再把 spaceBetween 的多余高度塞在日期和卡片之间。
    expect(editor.top - date.bottom, lessThanOrEqualTo(16));
    // 默认字号下必须仍是「约 70%」，不能被输入框的最大行高硬撑得更高，
    // 也不能因此把首屏的历史入口挤走。
    expect(
      editor.height / body.height,
      closeTo(JournalLayout.editorViewportFraction, 0.02),
    );
    expect(editor.bottom, lessThan(entry.top));
    // 长引用在第一次呈现时就在卡内可见；保存/重写紧接其后。
    expect(reference.top, greaterThan(editor.top));
    expect(reference.bottom, lessThan(save.top));
    expect(save.bottom, lessThanOrEqualTo(editor.bottom));
    expect(rewrite.height, greaterThanOrEqualTo(48));
    expect(save.height, greaterThanOrEqualTo(48));
    // 外层编辑卡不再使用重点黑框，只保留输入框自身 1px 边框，避免重复描边。
    final PaperCard editorCard = tester.widget<PaperCard>(
      find.byKey(const Key('journal-editor-card')),
    );
    expect(editorCard.emphasized, isFalse);
    expect(editorCard.hairline, isFalse);
    expect(find.byType(PaperTextField), findsNWidgets(2));
    // 首屏底部仍露出完整历史入口，且不会被 64 高的底部导航遮住。
    expect(entry.top, greaterThanOrEqualTo(body.top));
    expect(entry.height, greaterThan(0));
    expect(entry.bottom, lessThanOrEqualTo(body.bottom + 0.5));
    expect(entry.bottom, lessThanOrEqualTo(nav.top + 0.5));
    expect(body.bottom, lessThanOrEqualTo(nav.top + 0.5));
    expect(find.text('历史日志 · 查看全部'), findsOneWidget);
    expect(find.byKey(const Key('journal-history-list')), findsNothing);
    _expectNoOverflow(tester);

    await _capture(tester, captureKey, 'journal_360x800_light.png');
  });

  testWidgets('390×844 深色：引用与操作均不被卡片硬裁切', (WidgetTester tester) async {
    final GlobalKey captureKey = await _pumpJournal(
      tester,
      size: const Size(390, 844),
      brightness: Brightness.dark,
      draftStore: InMemoryJournalDraftStore(),
    );

    final Rect body = tester.getRect(find.byKey(const Key('journal-body')));
    final Rect editor = tester.getRect(
      find.byKey(const Key('journal-editor-area')),
    );
    final Rect entry = tester.getRect(
      find.byKey(const Key('journal-history-entry')),
    );
    final Rect nav = tester.getRect(find.byType(NavigationBar));
    final BuildContext pageContext = tester.element(
      find.byType(FieldJournalPage),
    );

    expect(MediaQuery.of(pageContext).padding.top, 24);
    expect(nav.height, 64);
    expect(nav.bottom, closeTo(844, 0.5));
    expect(body.height, lessThan(844 - 64 - 24));
    expect(
      editor.height / body.height,
      closeTo(JournalLayout.editorViewportFraction, 0.02),
    );
    expect(entry.top, greaterThanOrEqualTo(body.top));
    expect(entry.height, greaterThan(0));
    expect(entry.bottom, lessThanOrEqualTo(nav.top + 0.5));
    expect(body.bottom, lessThanOrEqualTo(nav.top + 0.5));

    expect(find.text('已引用任务'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('journal-reference-long-reference')),
      findsOneWidget,
    );
    expect(
      tester.getRect(find.byKey(const Key('journal-save-button'))).height,
      greaterThanOrEqualTo(48),
    );
    expect(
      tester.getRect(find.byKey(const Key('journal-rewrite-button'))).height,
      greaterThanOrEqualTo(48),
    );
    // 卡片不再套旧的固定正文滚动区：内容变高时由页面整体滚动。
    expect(
      find.byKey(const PageStorageKey<String>('journal-editor-scroll')),
      findsNothing,
    );
    _expectNoOverflow(tester);

    await _capture(tester, captureKey, 'journal_390x844_dark.png');
  });

  testWidgets('360×800 浅色、字号 1.3：可滚动到全部操作且引用仍可读', (WidgetTester tester) async {
    final GlobalKey captureKey = await _pumpJournal(
      tester,
      size: const Size(360, 800),
      brightness: Brightness.light,
      textScale: 1.3,
      draftStore: InMemoryJournalDraftStore(),
    );

    expect(find.text('已引用任务'), findsOneWidget);
    expect(find.textContaining('跨部门联调与验收'), findsOneWidget);
    expect(find.byType(NavigationBar), findsOneWidget);
    final BuildContext pageContext = tester.element(
      find.byType(FieldJournalPage),
    );
    expect(MediaQuery.of(pageContext).padding.top, 24);
    expect(tester.getSize(find.byType(NavigationBar)).height, 64);
    final ScrollableState pageScroll = tester.state<ScrollableState>(
      _outerScrollable(),
    );
    expect(
      pageScroll.position.maxScrollExtent,
      greaterThan(0),
      reason: '1.3 倍字号下页面应可滚动到保存与重写。',
    );
    _expectNoOverflow(tester);
    await _capture(tester, captureKey, 'journal_360x800_light_text130.png');

    await _scrollPageToBottom(tester);
    expect(
      find.byKey(const Key('journal-save-button')).hitTestable(),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('journal-rewrite-button')).hitTestable(),
      findsOneWidget,
    );
    _expectNoOverflow(tester);
  });

  testWidgets('键盘 viewInsets：草稿保留，页面可滚到保存与重写', (WidgetTester tester) async {
    final InMemoryJournalDraftStore draftStore = InMemoryJournalDraftStore();
    final GlobalKey captureKey = await _pumpJournal(
      tester,
      size: const Size(360, 800),
      brightness: Brightness.light,
      textScale: 1.3,
      draftStore: draftStore,
    );

    await tester.enterText(_workedField(), '键盘打开后仍保留的草稿');
    await tester.enterText(_planField(), '计划也不能被弄丢');
    await tester.pump();
    expect(draftStore.entryCount, 1);

    final double beforeKeyboard = tester
        .getSize(find.byKey(const Key('journal-body')))
        .height;
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    final double withKeyboard = tester
        .getSize(find.byKey(const Key('journal-body')))
        .height;
    expect(withKeyboard, lessThan(beforeKeyboard));
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('键盘打开后仍保留的草稿'), findsOneWidget);
    expect(find.text('计划也不能被弄丢'), findsOneWidget);
    expect(draftStore.entryCount, 1);
    _expectNoOverflow(tester);

    await _capture(tester, captureKey, 'journal_360x800_keyboard_text130.png');

    await _scrollPageToBottom(tester);
    expect(
      find.byKey(const Key('journal-save-button')).hitTestable(),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('journal-rewrite-button')).hitTestable(),
      findsOneWidget,
    );
    // 滚动与键盘变化都没有改写草稿或触发保存。
    expect(find.text('键盘打开后仍保留的草稿'), findsOneWidget);
    expect(draftStore.entryCount, 1);
    _expectNoOverflow(tester);

    await _capture(
      tester,
      captureKey,
      'journal_360x800_keyboard_text130_actions.png',
    );
  });

  testWidgets('390×844 深色、键盘 viewInsets：滚动后两个操作可点', (
    WidgetTester tester,
  ) async {
    final GlobalKey captureKey = await _pumpJournal(
      tester,
      size: const Size(390, 844),
      brightness: Brightness.dark,
      textScale: 1.3,
      keyboardInset: 280,
      draftStore: InMemoryJournalDraftStore(),
    );

    expect(find.byType(NavigationBar), findsOneWidget);
    await _scrollPageToBottom(tester);
    expect(
      find.byKey(const Key('journal-save-button')).hitTestable(),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('journal-rewrite-button')).hitTestable(),
      findsOneWidget,
    );
    _expectNoOverflow(tester);
    await _capture(
      tester,
      captureKey,
      'journal_390x844_dark_keyboard_actions.png',
    );
  });
}
