import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_task_ref.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_history_entry.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_layout.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_reference_section.dart';

import 'support/journal_test_support.dart';

/// 引用区在真实页面框架中的亮/暗、小屏、1.3 字号渲染证据。
///
/// 图片写到仓库根目录 `.cache/ui-audit/journal-scroll-followup/`，供主 Agent
/// 目视检查；测试同时守住固定高度、空态同高与区内滚动行为。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(_loadFonts);

  testWidgets('360×800 / 1.3 / light：引用 Tag 更紧凑，内容区固定高度', (tester) async {
    final GlobalKey shot = await _pumpReferencePage(
      tester,
      brightness: Brightness.light,
      references: _references(),
    );

    _expectFixedArea(tester);
    final ScrollableState inner = _innerScroll(tester);
    expect(inner.position.maxScrollExtent, greaterThan(0));
    expect(tester.takeException(), isNull);
    await _capture(tester, shot, 'reference-360x800-1.3-light');
  });

  testWidgets('360×800 / 1.3 / dark：引用 Tag 更紧凑，内容区固定高度', (tester) async {
    final GlobalKey shot = await _pumpReferencePage(
      tester,
      brightness: Brightness.dark,
      references: _references(),
    );

    _expectFixedArea(tester);
    expect(_innerScroll(tester).position.maxScrollExtent, greaterThan(0));
    expect(tester.takeException(), isNull);
    await _capture(tester, shot, 'reference-360x800-1.3-dark');
  });

  testWidgets('360×800 / 1.3 / light：空态与有引用同高，文案友好', (tester) async {
    final GlobalKey shot = await _pumpReferencePage(
      tester,
      brightness: Brightness.light,
      references: const <JournalTaskRef>[],
    );

    expect(
      tester.getSize(find.byKey(const Key('journal-reference-empty'))).height,
      JournalLayout.referenceAreaHeight,
    );
    expect(find.textContaining('尚未引用任务'), findsOneWidget);
    expect(find.text('尚未引用任务'), findsOneWidget);
    expect(find.byType(PaperIconButton), findsNothing);
    expect(tester.takeException(), isNull);
    await _capture(tester, shot, 'reference-empty-360x800-1.3-light');
  });

  testWidgets('360×800 / 1.3 / dark：空态与有引用同高，文案友好', (tester) async {
    final GlobalKey shot = await _pumpReferencePage(
      tester,
      brightness: Brightness.dark,
      references: const <JournalTaskRef>[],
    );

    expect(
      tester.getSize(find.byKey(const Key('journal-reference-empty'))).height,
      JournalLayout.referenceAreaHeight,
    );
    expect(find.textContaining('尚未引用任务'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _capture(tester, shot, 'reference-empty-360x800-1.3-dark');
  });

  testWidgets('360×800 / 1.3 / light：区内滚动后高度不变', (tester) async {
    final GlobalKey shot = await _pumpReferencePage(
      tester,
      brightness: Brightness.light,
      references: _references(),
    );
    final Finder cloud = find.byKey(const Key('journal-reference-tags-scroll'));
    final ScrollableState inner = _innerScroll(tester);
    await tester.drag(cloud, const Offset(0, -96));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));

    expect(inner.position.pixels, greaterThan(0));
    _expectFixedArea(tester);
    expect(tester.takeException(), isNull);
    await _capture(tester, shot, 'reference-scrolled-360x800-1.3-light');
  });
}

void _expectFixedArea(WidgetTester tester) {
  expect(
    tester
        .getSize(find.byKey(const Key('journal-reference-tags-scroll')))
        .height,
    JournalLayout.referenceAreaHeight,
    reason: '引用区运行高度固定，不随条数变化',
  );
}

ScrollableState _innerScroll(WidgetTester tester) {
  return tester.state<ScrollableState>(
    find
        .descendant(
          of: find.byKey(const Key('journal-reference-tags-scroll')),
          matching: find.byType(Scrollable),
        )
        .first,
  );
}

List<JournalTaskRef> _references() => <JournalTaskRef>[
  for (int i = 1; i <= 8; i++)
    sampleTask(
      't$i',
      title: switch (i) {
        1 => '跨部门联调与验收：检查日志引用任务在窄屏、放大字号和键盘弹出时的完整可读性',
        2 => '需求评审',
        3 => '客户现场支持排期确认及相关资料补齐',
        4 => '版本验收与交付材料整理',
        5 => '发布准备',
        6 => '目标复盘与下周计划',
        7 => '数据集校验',
        _ => '待整理的长标题任务',
      },
      status: TaskStatus.ongoing,
    ),
];

Future<GlobalKey> _pumpReferencePage(
  WidgetTester tester, {
  required Brightness brightness,
  required List<JournalTaskRef> references,
}) async {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final GlobalKey captureKey = GlobalKey();
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: brightness == Brightness.dark ? AppTheme.dark() : AppTheme.light(),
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
        key: captureKey,
        child: FieldPageFrame(
          header: const PageHeader(contextLabel: '2026.09.01 周二'),
          onRefresh: () async {},
          child: Builder(
            builder: (BuildContext context) {
              final AppTextStyles text = AppTheme.text(context);
              return ListView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpace.fieldPage,
                  AppSpace.xs,
                  AppSpace.fieldPage,
                  AppSpace.md,
                ),
                children: <Widget>[
                  PaperCard(
                    padding: const EdgeInsets.all(AppSpace.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Text('正文', style: text.dense),
                        const SizedBox(height: AppSpace.xs),
                        Text(
                          '完成了本轮需求评审，和同事确认了数据看板的验收口径。'
                          '联调中发现的两处问题已记录，等待下一轮验证。',
                          style: text.body,
                        ),
                        const SizedBox(height: AppSpace.lg),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpace.md),
                  JournalReferenceSection(
                    references: references,
                    onRemove: (_) {},
                    onOpenTask: (_) {},
                    onPick: () {},
                  ),
                  const SizedBox(height: AppSpace.md),
                  JournalHistoryEntry(onTap: () {}),
                ],
              );
            },
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 40));
  await tester.pump(const Duration(milliseconds: 40));
  return captureKey;
}

Future<void> _capture(
  WidgetTester tester,
  GlobalKey captureKey,
  String name,
) async {
  final RenderRepaintBoundary boundary = tester
      .renderObject<RenderRepaintBoundary>(find.byKey(captureKey));
  final String? path = await tester.runAsync<String>(() async {
    final Directory output = Directory(
      '${_repositoryRoot().path}/.cache/ui-audit/journal-scroll-followup',
    )..createSync(recursive: true);
    final ui.Image image = await boundary.toImage(pixelRatio: 3);
    final ByteData? data = await image.toByteData(
      format: ui.ImageByteFormat.png,
    );
    image.dispose();
    if (data == null) {
      throw StateError('无法编码引用区审计截图：$name');
    }
    final File file = File('${output.path}${Platform.pathSeparator}$name.png');
    await file.writeAsBytes(data.buffer.asUint8List(), flush: true);
    return file.path;
  });
  if (path == null) {
    throw StateError('引用区截图未能在真实异步中完成：$name');
  }
  debugPrint('JOURNAL_REFERENCE_AUDIT $path');
}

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

/// 用受版本管理的仓库标志定位根目录；干净 checkout 没有 `.cache`。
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
