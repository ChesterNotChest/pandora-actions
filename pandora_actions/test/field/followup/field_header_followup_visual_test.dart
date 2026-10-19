import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/home/home_grid.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_draft_store.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_task_ref.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_layout.dart';
import 'package:pandora_actions/field/navigation/field_page_actions.dart';
import 'package:pandora_actions/field/navigation/field_tab.dart';
import 'package:pandora_actions/field/navigation/field_tabs.dart';
import 'package:pandora_actions/field/navigation/journal_face.dart';
import 'package:pandora_actions/field/navigation/journal_faces_host.dart';
import 'package:pandora_actions/field/pages/field_home_page.dart';
import 'package:pandora_actions/field/pages/field_journal_page.dart';

import '../home/home_audit_support.dart';
import '../journal/support/journal_test_support.dart';

/// 本轮「首页顶部再压缩 + 日志日期入页眉」的真实生产 Widget 截图与几何断言。
///
/// 覆盖 360×800 / 390×844 / 420×900、1.3 字号、亮暗两套主题；字体使用产物
/// 内嵌 NotoSansSC 与 MaterialIcons，PNG 写入
/// `.cache/ui-audit/field-header-followup/`，供人工目视检查。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const List<Size> viewports = <Size>[
    Size(360, 800),
    Size(390, 844),
    Size(420, 900),
  ];
  const List<Brightness> brightnesses = <Brightness>[
    Brightness.light,
    Brightness.dark,
  ];

  setUpAll(loadEmbeddedHomeFont);

  for (final Size viewport in viewports) {
    for (final Brightness brightness in brightnesses) {
      final String token =
          '${viewport.width.toInt()}x${viewport.height.toInt()}-scale-1.3-'
          '${brightnessToken(brightness)}';

      testWidgets('首页 $token：24 留白 + 24 可视/48 命中且视觉不盖四区', (
        WidgetTester tester,
      ) async {
        int created = 0;
        final HomeTestRepository repository = readyHomeRepository();
        await pumpHomeAudit(
          tester,
          repository: repository,
          viewport: viewport,
          brightness: brightness,
          actions: FieldPageActions(
            openTaskDetail: (_) {},
            openJournalDetail: (_) {},
            setJournalFace: (_) {},
            goToBranch: (_) {},
            openTaskCreate: () => created++,
          ),
        );

        expect(tester.takeException(), isNull);
        expect(find.byType(PageHeader), findsNothing);
        final Rect topAction = tester.getRect(
          find.byKey(FieldHomePage.topActionKey),
        );
        expect(topAction.top, closeTo(24, 0.5), reason: 'SafeArea 顶部安全区保留');
        expect(topAction.height, 24, reason: '顶部留白为原 48 的一半');

        final Rect visual = tester.getRect(
          find.byKey(FieldHomePage.createTaskVisualKey),
        );
        expect(visual.size, const Size(24, 24));
        expect(visual.top, greaterThanOrEqualTo(topAction.top - 0.5));
        expect(visual.bottom, lessThanOrEqualTo(topAction.bottom + 0.5));

        final Finder button = find.byTooltip('新建任务');
        final Rect hit = tester.getRect(button);
        expect(hit.width, greaterThanOrEqualTo(48));
        expect(hit.height, greaterThanOrEqualTo(48));

        final Rect grid = tester.getRect(find.byType(HomeFourGrid));
        expect(
          visual.bottom,
          lessThanOrEqualTo(grid.top + 0.5),
          reason: '圆形视觉不覆盖四区内容',
        );
        expect(grid.top, closeTo(topAction.bottom, 1));
        expect(find.byType(HomeSectionCard), findsNWidgets(4));

        for (final Offset point in <Offset>[
          hit.topLeft + const Offset(2, 2),
          hit.bottomRight - const Offset(2, 2),
          hit.centerLeft + const Offset(2, 0),
        ]) {
          await tester.tapAt(point);
          await tester.pump();
        }
        expect(created, 3, reason: '48px 命中区上下边缘均实际可点，而非仅布局尺寸为48');

        final String path = await captureHomeAuditPng(
          tester,
          'home-$token',
          outputDirectory: homeAuditCacheDirectory('field-header-followup'),
        );
        debugPrint('FIELD_HEADER_AUDIT $path');
      });

      testWidgets('日志 $token：日期在真实页眉、与切换并置且不溢出', (WidgetTester tester) async {
        await _pumpJournalAudit(
          tester,
          viewport: viewport,
          brightness: brightness,
        );

        expect(tester.takeException(), isNull);

        final Finder header = find.byType(PageHeader);
        expect(header, findsOneWidget);
        expect(
          tester.getSize(header).height,
          PageHeader.standardHeight + 24,
          reason: '状态栏安全区 + 标准页眉高度',
        );
        expect(
          find.descendant(
            of: header,
            matching: find.text(journalTestBusinessDateLabel),
          ),
          findsOneWidget,
          reason: '当天日期必须是 PageHeader 的真实内容',
        );
        expect(find.text(journalTestBusinessDateLabel), findsOneWidget);

        final Finder date = find.byKey(const Key('journal-header-date'));
        final Finder toggle = find.byTooltip('切换到个人十大任务');
        expect(find.descendant(of: header, matching: date), findsOneWidget);
        expect(find.descendant(of: header, matching: toggle), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(const Key('journal-body')),
            matching: find.text(journalTestBusinessDateLabel),
          ),
          findsNothing,
          reason: '正文不重复日期',
        );

        final Rect dateRect = tester.getRect(date);
        final Rect toggleRect = tester.getRect(toggle);
        expect(dateRect.right, lessThanOrEqualTo(toggleRect.left));
        expect(toggleRect.width, greaterThanOrEqualTo(48));
        expect(toggleRect.height, greaterThanOrEqualTo(48));
        expect(dateRect.top, greaterThanOrEqualTo(tester.getRect(header).top));
        expect(
          dateRect.bottom,
          lessThanOrEqualTo(tester.getRect(header).bottom),
        );
        expect(
          tester.getRect(toggle).bottom,
          lessThanOrEqualTo(tester.getRect(header).bottom + 0.5),
        );
        expect(
          tester.getSize(find.byKey(const Key('journal-editor-area'))).height,
          greaterThanOrEqualTo(JournalLayout.minEditorExtent),
        );

        final String path = await _captureJournalAudit(
          tester,
          'journal-$token.png',
        );
        debugPrint('FIELD_HEADER_AUDIT $path');
      });
    }
  }
}

const Key _journalAuditBoundaryKey = Key('field-journal-audit-boundary');

Future<void> _pumpJournalAudit(
  WidgetTester tester, {
  required Size viewport,
  required Brightness brightness,
}) async {
  tester.view.physicalSize = viewport;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final JournalFaceController face = JournalFaceController();
  addTearDown(face.dispose);
  final FakeJournalRepository repository = FakeJournalRepository(
    todayEntry: sampleEntry(
      body:
          '完成了本轮需求评审，和同事确认了数据看板的验收口径。\n\n'
          '联调中发现的两处问题已记录，等待下一轮验证。',
      references: <JournalTaskRef>[
        sampleTask('long', title: '跨部门联调与验收：检查日志在窄屏和放大字号下的完整可读性'),
        sampleTask('short', title: '需求评审'),
      ],
    ),
  );

  final Widget page = FieldJournalFaceScope(
    controller: face,
    face: JournalFace.journal,
    child: FieldPageActionsScope(
      actions: FieldPageActions(
        openTaskDetail: (_) {},
        openJournalDetail: (_) {},
        setJournalFace: (_) {},
        goToBranch: (_) {},
      ),
      child: FieldJournalPage(
        repository: repository,
        clock: TestJournalClock(journalTestInstant),
        draftStore: InMemoryJournalDraftStore(),
      ),
    ),
  );

  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: brightness == Brightness.dark
          ? ThemeMode.dark
          : ThemeMode.light,
      builder: (BuildContext context, Widget? child) {
        final MediaQueryData media = MediaQuery.of(context);
        return MediaQuery(
          data: media.copyWith(
            textScaler: const TextScaler.linear(1.3),
            padding: const EdgeInsets.only(top: 24),
            viewPadding: const EdgeInsets.only(top: 24),
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: RepaintBoundary(
        key: _journalAuditBoundaryKey,
        child: Scaffold(
          body: Column(
            children: <Widget>[
              Expanded(child: page),
              NavigationBar(
                height: 64,
                selectedIndex: 2,
                onDestinationSelected: (_) {},
                destinations: <Widget>[
                  for (final FieldTabDescriptor descriptor
                      in FieldTabRegistry.descriptors)
                    NavigationDestination(
                      icon: PaperIcon(
                        descriptor.glyph,
                        size: descriptor.iconSize,
                      ),
                      selectedIcon: PaperIcon(
                        descriptor.glyph,
                        size: descriptor.iconSize,
                      ),
                      label: descriptor.label,
                      tooltip: descriptor.tooltip,
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
  for (int i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 40));
  }
}

Future<String> _captureJournalAudit(WidgetTester tester, String name) async {
  final RenderRepaintBoundary boundary = tester
      .renderObject<RenderRepaintBoundary>(
        find.byKey(_journalAuditBoundaryKey),
      );
  final String? path = await tester.runAsync<String>(() async {
    final Directory output = homeAuditCacheDirectory('field-header-followup');
    final ui.Image image = await boundary.toImage(pixelRatio: 3);
    final ByteData? data = await image.toByteData(
      format: ui.ImageByteFormat.png,
    );
    image.dispose();
    if (data == null) {
      throw StateError('无法编码日志页眉审计截图：$name');
    }
    final File file = File('${output.path}${Platform.pathSeparator}$name');
    await file.writeAsBytes(data.buffer.asUint8List(), flush: true);
    return file.path;
  });
  if (path == null) {
    throw StateError('日志页眉截图未能在真实异步中完成：$name');
  }
  return path;
}
