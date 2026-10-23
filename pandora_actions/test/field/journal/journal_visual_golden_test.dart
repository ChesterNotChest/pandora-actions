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
import 'package:pandora_actions/field/features/journal/ui/journal_reference_section.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_task_picker_page.dart';
import 'package:pandora_actions/field/navigation/field_page_actions.dart';
import 'package:pandora_actions/field/navigation/field_page_visibility.dart';
import 'package:pandora_actions/field/navigation/field_tab.dart';
import 'package:pandora_actions/field/navigation/field_tabs.dart';
import 'package:pandora_actions/field/navigation/journal_face.dart';
import 'package:pandora_actions/field/navigation/journal_faces_host.dart';
import 'package:pandora_actions/field/pages/field_journal_page.dart';

import 'support/journal_test_support.dart';

/// 生产组件 + 真实外壳约束 + 内嵌 NotoSansSC/MaterialIcons 的 v3 视觉证据。
///
/// 图片写到仓库根目录 `.cache/ui-audit/field-header-followup/journal-final/`
/// （页眉日期调整后的新证据；旧 `implementation-v3/journal/` 保留不覆盖）。
/// 比较器只负责落 PNG 供主 Agent 目视检查；布局、可点击性、文本结构由断言守住。

Future<void> _loadFonts() async {
  final ByteData noto = await rootBundle.load('assets/fonts/NotoSansSC-VF.ttf');
  final FontLoader notoLoader = FontLoader('NotoSansSC');
  notoLoader.addFont(Future<ByteData>.value(noto));
  await notoLoader.load();

  final ByteData icons = await rootBundle.load(
    'fonts/MaterialIcons-Regular.otf',
  );
  final FontLoader iconLoader = FontLoader('MaterialIcons');
  iconLoader.addFont(Future<ByteData>.value(icons));
  await iconLoader.load();
}

/// 用受版本管理的仓库标志定位根目录；干净 checkout 没有 `.cache`，
/// worktree 的 `.git` 也可能是文件，二者都不能作为根目录判断依据。
Directory _repositoryRoot() {
  Directory dir = Directory.current.absolute;
  while (true) {
    final bool hasPackageMarker = File(
      '${dir.path}/pandora_actions/pubspec.yaml',
    ).existsSync();
    final bool hasCiMarker = File('${dir.path}/scripts/ci/run_checks.py')
        .existsSync();
    if (hasPackageMarker && hasCiMarker) return dir;
    final Directory parent = dir.parent;
    if (parent.path == dir.path) {
      throw StateError(
        '找不到仓库根目录（需同时含 pandora_actions/pubspec.yaml 与 '
        'scripts/ci/run_checks.py）',
      );
    }
    dir = parent;
  }
}

class _ImageComparator extends GoldenFileComparator {
  _ImageComparator(this.outputDirectory);

  final Directory outputDirectory;

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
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

const String _longTitle = '跨部门联调与验收：检查日志引用任务在窄屏、放大字号和键盘弹出时的完整可读性';

JournalEntry _visualEntry() => sampleEntry(
  body:
      '完成了本轮需求评审，和同事确认了数据看板的验收口径。联调中发现的两处问题已记录，等待下一轮验证。\n\n'
      '客户现场支持的排期还需重新确认，相关背景已补充到任务里。',
  references: <JournalTaskRef>[
    sampleTask(
      'long',
      title: _longTitle,
      status: TaskStatus.ongoing,
      startDate: DateTime(2026, 10, 12),
      endDate: DateTime(2026, 10, 16),
    ),
    sampleTask(
      'short',
      title: '需求评审',
      status: TaskStatus.pendingReview,
      startDate: DateTime(2026, 10, 13),
      endDate: DateTime(2026, 10, 15),
    ),
  ],
);

List<JournalTaskRef> _pickerTasks() => <JournalTaskRef>[
  sampleTask(
    'long',
    title: '版本验收与交付材料整理',
    status: TaskStatus.ongoing,
    startDate: DateTime(2026, 10, 9),
    endDate: DateTime(2026, 10, 14),
  ),
  sampleTask(
    'short',
    title: _longTitle,
    status: TaskStatus.ongoing,
    startDate: DateTime(2026, 10, 12),
    endDate: DateTime(2026, 10, 16),
  ),
  sampleTask(
    'req',
    title: '需求评审',
    status: TaskStatus.pendingReview,
    startDate: DateTime(2026, 10, 13),
    endDate: DateTime(2026, 10, 15),
  ),
  sampleTask(
    'customer',
    title: '客户现场支持排期确认及相关资料补齐',
    status: TaskStatus.rejected,
    startDate: DateTime(2026, 10, 15),
    endDate: DateTime(2026, 10, 15),
  ),
  sampleTask(
    'release',
    title: '发布准备',
    status: TaskStatus.ongoing,
    startDate: DateTime(2026, 10, 16),
    endDate: DateTime(2026, 10, 18),
  ),
  sampleTask(
    'extra',
    title: '待整理的长标题任务用于检查底部确认栏不会覆盖最后一条',
    status: TaskStatus.closed,
    startDate: DateTime(2026, 10, 18),
    endDate: DateTime(2026, 10, 20),
  ),
];

Future<GlobalKey> _pumpJournalShell(
  WidgetTester tester, {
  required Size size,
  required Brightness brightness,
  double textScale = 1.0,
  double keyboardInset = 0,
  JournalDraftStore? draftStore,
  JournalEntry? entry,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.view.viewInsets = FakeViewPadding(bottom: keyboardInset);
  addTearDown(tester.view.reset);

  final FieldPageVisibilityController visibility =
      FieldPageVisibilityController(visible: true);
  addTearDown(visibility.dispose);
  final JournalFaceController face = JournalFaceController();
  addTearDown(face.dispose);
  final FieldPageActions actions = FieldPageActions(
    openTaskDetail: (_) {},
    openJournalDetail: (_) {},
    setJournalFace: (_) {},
    goToBranch: (_) {},
  );
  final GlobalKey captureKey = GlobalKey();
  final FakeJournalRepository repository = FakeJournalRepository(
    todayEntry: entry ?? _visualEntry(),
  );

  final Widget shell = Scaffold(
    body: FieldPageVisibilityScope(
      controller: visibility,
      isVisible: true,
      child: FieldJournalFaceScope(
        controller: face,
        face: JournalFace.journal,
        child: FieldPageActionsScope(
          actions: actions,
          child: FieldJournalPage(
            repository: repository,
            clock: TestJournalClock(journalTestInstant),
            draftStore: draftStore ?? InMemoryJournalDraftStore(),
          ),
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
          data: MediaQuery.of(context).copyWith(
            padding: const EdgeInsets.only(top: 24),
            viewPadding: const EdgeInsets.only(top: 24),
            textScaler: TextScaler.linear(textScale),
          ),
          child: RepaintBoundary(key: captureKey, child: shell),
        ),
      ),
    ),
  );
  await _settle(tester);
  return captureKey;
}

Future<GlobalKey> _pumpPicker(
  WidgetTester tester, {
  required Size size,
  required Brightness brightness,
  double textScale = 1.0,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final GlobalKey captureKey = GlobalKey();
  final List<JournalTaskRef> tasks = _pickerTasks();
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: brightness == Brightness.dark ? AppTheme.dark() : AppTheme.light(),
      home: Builder(
        builder: (BuildContext context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            padding: const EdgeInsets.only(top: 24),
            viewPadding: const EdgeInsets.only(top: 24),
            textScaler: TextScaler.linear(textScale),
          ),
          child: RepaintBoundary(
            key: captureKey,
            child: JournalTaskPickerPage(
              repository: FakeJournalRepository(tasks: tasks),
              initiallySelected: <JournalTaskRef>[tasks[1], tasks[2]],
            ),
          ),
        ),
      ),
    ),
  );
  await _settle(tester);
  return captureKey;
}

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  for (int i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 40));
  }
}

Future<void> _capture(
  WidgetTester tester,
  GlobalKey captureKey,
  String name, {
  String directory = '.cache/ui-audit/field-header-followup/journal-final',
}) async {
  final GoldenFileComparator previous = goldenFileComparator;
  final Directory output = Directory('${_repositoryRoot().path}/$directory')
    ..createSync(recursive: true);
  goldenFileComparator = _ImageComparator(output);
  addTearDown(() => goldenFileComparator = previous);
  await expectLater(find.byKey(captureKey), matchesGoldenFile(name));
}

Future<ScrollableState> _outerScrollable(WidgetTester tester) async {
  return tester.state<ScrollableState>(
    find
        .descendant(
          of: find.byKey(const Key('journal-body')),
          matching: find.byType(Scrollable),
        )
        .first,
  );
}

Future<void> _scrollPageToBottom(WidgetTester tester) async {
  final ScrollableState scroll = await _outerScrollable(tester);
  scroll.position.jumpTo(scroll.position.maxScrollExtent);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 16));
}

Finder _saveControl() => find.byKey(const Key('journal-save-button'));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(_loadFonts);

  testWidgets('390×844 浅色：单一正文卡、引用 Tag、历史入口与保存勾', (tester) async {
    final GlobalKey shot = await _pumpJournalShell(
      tester,
      size: const Size(390, 844),
      brightness: Brightness.light,
    );

    final Rect body = tester.getRect(find.byKey(const Key('journal-body')));
    final Rect card = tester.getRect(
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
    expect(
      card.height / body.height,
      closeTo(JournalLayout.bodyCardViewportFraction, 0.02),
    );
    expect(entry.bottom, lessThanOrEqualTo(nav.top + 0.5));
    expect(find.byType(PageHeader), findsOneWidget);
    // 「个人十大任务」入口在视图页眉；日志页眉只有当天日期。
    expect(
      find.descendant(
        of: find.byType(PageHeader),
        matching: find.byTooltip('切换到个人十大任务'),
      ),
      findsNothing,
    );
    expect(
      find.descendant(
        of: find.byType(PageHeader),
        matching: find.text(journalTestBusinessDateLabel),
      ),
      findsOneWidget,
      reason: '当天日期应位于实际页眉',
    );
    expect(find.text(journalTestBusinessDateLabel), findsOneWidget);
    expect(find.text('正文'), findsOneWidget);
    expect(find.text('当天工作'), findsNothing);
    expect(find.text('后续计划'), findsNothing);
    expect(find.text('整篇重写'), findsNothing);
    expect(find.text('保存修改'), findsNothing);
    expect(find.byType(JournalReferenceTag), findsNWidgets(2));
    expect(tester.getSize(_saveControl()).width, greaterThanOrEqualTo(48));
    expect(tester.getSize(_saveControl()).height, greaterThanOrEqualTo(48));
    final PaperIconButton save = tester.widget<PaperIconButton>(
      find.descendant(
        of: _saveControl(),
        matching: find.byType(PaperIconButton),
      ),
    );
    expect(save.semanticLabel, '保存日志');
    expect(save.onPressed, isNull);
    expect(tester.takeException(), isNull);

    await _capture(tester, shot, 'journal_390x844_light.png');
  });

  testWidgets('390×844 浅色：全屏引用选择页、已选 Tag、长标题与固定确认栏', (tester) async {
    final GlobalKey shot = await _pumpPicker(
      tester,
      size: const Size(390, 844),
      brightness: Brightness.light,
    );

    expect(find.byType(PageHeader), findsOneWidget);
    expect(find.text('引用到当日日志'), findsOneWidget);
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.byType(JournalReferenceTag), findsNWidgets(2));
    expect(find.text('本人关联的任务'), findsOneWidget);
    expect(find.byKey(const Key('journal-task-picker-footer')), findsOneWidget);
    expect(find.text('确认引用 (2)'), findsOneWidget);

    final Text longTask = tester.widget<Text>(
      find.byKey(const ValueKey<String>('journal-task-title-short')),
    );
    expect(longTask.maxLines, isNull);
    expect(longTask.softWrap, isTrue);
    expect(
      tester
          .getSize(
            find.byKey(const ValueKey<String>('journal-task-title-short')),
          )
          .height,
      greaterThan(24),
    );

    final ScrollableState listScroll = tester.state<ScrollableState>(
      find
          .descendant(
            of: find.byKey(const Key('journal-task-picker-list')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    listScroll.position.jumpTo(listScroll.position.maxScrollExtent);
    await tester.pump();
    final Rect footer = tester.getRect(
      find.byKey(const Key('journal-task-picker-footer')),
    );
    final Rect last = tester.getRect(
      find.byKey(const ValueKey<String>('journal-task-option-extra')),
    );
    expect(last.bottom, lessThanOrEqualTo(footer.top + 0.5));
    expect(tester.takeException(), isNull);

    await _capture(tester, shot, 'journal_390x844_light_picker.png');
  });

  testWidgets('360×800 浅色 1.3 字号：纵向可达且保存勾可点', (tester) async {
    final GlobalKey shot = await _pumpJournalShell(
      tester,
      size: const Size(360, 800),
      brightness: Brightness.light,
      textScale: 1.3,
    );
    await tester.enterText(
      find.byKey(const Key('journal-body-field')),
      '放大字号后仍可编辑的正文',
    );
    await tester.pump();
    expect(find.text('正文'), findsOneWidget);
    expect(find.byType(JournalReferenceTag), findsNWidgets(2));
    final PaperIconButton save = tester.widget<PaperIconButton>(
      find.descendant(
        of: _saveControl(),
        matching: find.byType(PaperIconButton),
      ),
    );
    expect(save.onPressed, isNotNull);
    await tester.pump(const Duration(milliseconds: 120));
    await _scrollPageToBottom(tester);
    await tester.pump(const Duration(milliseconds: 120));
    expect(_saveControl().hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _capture(tester, shot, 'journal_360x800_text130.png');
  });

  testWidgets('360×800 键盘 viewInsets：正文与操作纵向可达、草稿保留', (tester) async {
    final InMemoryJournalDraftStore draftStore = InMemoryJournalDraftStore();
    final GlobalKey shot = await _pumpJournalShell(
      tester,
      size: const Size(360, 800),
      brightness: Brightness.light,
      textScale: 1.3,
      draftStore: draftStore,
    );
    await tester.enterText(
      find.byKey(const Key('journal-body-field')),
      '键盘打开后仍保留的草稿',
    );
    await tester.pump();
    final double before = tester
        .getSize(find.byKey(const Key('journal-body')))
        .height;
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    expect(
      tester.getSize(find.byKey(const Key('journal-body'))).height,
      lessThan(before),
    );
    expect(draftStore.entryCount, 1);
    expect(find.text('键盘打开后仍保留的草稿'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 120));
    await _scrollPageToBottom(tester);
    await tester.pump(const Duration(milliseconds: 120));
    expect(_saveControl().hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _capture(
      tester,
      shot,
      'journal_360x800_keyboard_text130_actions.png',
    );
  });

  testWidgets('390×844 深色：正文页同版式', (tester) async {
    final GlobalKey shot = await _pumpJournalShell(
      tester,
      size: const Size(390, 844),
      brightness: Brightness.dark,
    );
    expect(find.byType(JournalReferenceTag), findsNWidgets(2));
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _capture(tester, shot, 'journal_390x844_dark.png');
  });

  testWidgets('390×844 浅色：取消变更与 dirty 保存勾同处动作行', (tester) async {
    final GlobalKey shot = await _pumpJournalShell(
      tester,
      size: const Size(390, 844),
      brightness: Brightness.light,
    );
    await tester.enterText(
      find.byKey(const Key('journal-body-field')),
      '本次联调补充：取消变更应恢复最近保存的正文和引用。',
    );
    await tester.pump(const Duration(milliseconds: 40));
    // 让保存勾的 90ms 启用过渡走完，截图才是用户实际看到的深色圆圈。
    await tester.pump(const Duration(milliseconds: 120));

    final Finder cancel = find.byKey(
      const Key('journal-cancel-changes-button'),
    );
    expect(cancel, findsOneWidget);
    expect(find.text('取消变更'), findsOneWidget);
    expect(
      tester
          .getSize(find.byKey(const Key('journal-cancel-changes-pill')))
          .height,
      closeTo(32, 2.5),
    );
    expect(tester.getSize(cancel).height, greaterThanOrEqualTo(48));
    expect(
      tester.getRect(find.byKey(const Key('journal-body-field'))).bottom,
      lessThanOrEqualTo(tester.getRect(cancel).top + 0.5),
    );
    final PaperIconButton save = tester.widget<PaperIconButton>(
      find.descendant(
        of: _saveControl(),
        matching: find.byType(PaperIconButton),
      ),
    );
    expect(save.onPressed, isNotNull, reason: '有未保存改动时圆形保存勾可点');
    expect(find.textContaining('恢复为最近读取'), findsNothing);
    expect(tester.takeException(), isNull);

    await _capture(
      tester,
      shot,
      'journal_390x844_cancel_changes.png',
      directory: '.cache/ui-audit/followup-20261019/journal',
    );
  });
}
