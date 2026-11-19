import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/theme/cheerful_theme.dart';
import 'package:pandora_actions/core/ui/task_status.dart';
import 'package:pandora_actions/field/features/annotations/annotation_repository.dart';
import 'package:pandora_actions/field/features/home/home_expanded_page.dart';
import 'package:pandora_actions/field/features/home/home_models.dart';
import 'package:pandora_actions/field/features/home/home_tiles.dart';

import 'home_test_support.dart';

const String _agenda =
    '十一月协同验收\n'
    '核对月视图的跨日任务跨度\n'
    '检查通知、标签与个人事项\n'
    '记录验收结论并完成归档';

const List<String?> _boardTagColors = <String?>[
  '#5D4037',
  '#38877D',
  '#F0AD3F',
  '#70259C',
  null,
];

double _contrast(Color a, Color b) {
  final double x = a.computeLuminance();
  final double y = b.computeLuminance();
  return ((x > y ? x : y) + .05) / ((x < y ? x : y) + .05);
}

Directory _screenshotDirectory() {
  final Directory app = Directory.current;
  final Directory workspace =
      File('${app.path}${Platform.pathSeparator}pubspec.yaml').existsSync()
      ? app.parent
      : app;
  return Directory(
    '${workspace.path}${Platform.pathSeparator}.cache'
    '${Platform.pathSeparator}tag-event-readability-20261119',
  )..createSync(recursive: true);
}

Future<String> _savePng(
  WidgetTester tester,
  GlobalKey boundaryKey,
  String name, {
  double pixelRatio = 3,
}) async {
  final RenderRepaintBoundary boundary = tester
      .renderObject<RenderRepaintBoundary>(find.byKey(boundaryKey));
  final Uint8List? bytes = await tester.runAsync<Uint8List?>(() async {
    final ui.Image image = await boundary.toImage(pixelRatio: pixelRatio);
    try {
      final ByteData? data = await image.toByteData(
        format: ui.ImageByteFormat.png,
      );
      return data?.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  });
  if (bytes == null) throw StateError('无法编码截图 $name');
  final File file = File(
    '${_screenshotDirectory().path}${Platform.pathSeparator}$name.png',
  );
  file.writeAsBytesSync(bytes, flush: true);
  return file.path;
}

Future<void> _pumpExpanded(
  WidgetTester tester, {
  required HomeSectionId section,
  required TestHomeRepository repository,
  required Brightness brightness,
  required GlobalKey boundaryKey,
  Size viewport = const Size(390, 844),
}) async {
  await loadHomeTestFont();
  final FontLoader icons = FontLoader('MaterialIcons')
    ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
  await icons.load();
  tester.view.physicalSize = viewport;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    RepaintBoundary(
      key: boundaryKey,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: CheerfulTheme.of(Brightness.light),
        darkTheme: CheerfulTheme.of(Brightness.dark),
        themeMode: brightness == Brightness.dark
            ? ThemeMode.dark
            : ThemeMode.light,
        home: HomeExpandedPage(
          key: ValueKey<String>('${section.name}-${brightness.name}'),
          section: section,
          repository: repository,
          clock: TestHomeClock(DateTime(2026, 11, 19, 9)),
          onOpenTask: (_) {},
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 40));
  await tester.pumpAndSettle();
}

TestHomeRepository _boardRepository() {
  const List<String> titles = <String>[
    '深棕标签任务',
    '青绿标签任务',
    '金黄标签任务',
    '紫色标签任务',
    '无标签任务',
  ];
  return TestHomeRepository()
    ..companyTasks = <HomeTaskSummary>[
      for (int i = 0; i < titles.length; i++)
        HomeTaskSummary(
          id: 'board-$i',
          title: titles[i],
          // 首页看板只保留进行中且未过期任务；截图需要五种标签色同屏。
          status: TaskStatus.ongoing,
          dueAt: DateTime(2026, 11, 20 + i),
          tagColorHex: _boardTagColors[i],
          tags: _boardTagColors[i] == null
              ? const <TagLabel>[]
              : <TagLabel>[TagLabel(i + 1, '验收', _boardTagColors[i]!)],
        ),
    ];
}

void main() {
  testWidgets('任务看板五种首标签色真实截图并逐条校验对比度 浅/深', (tester) async {
    for (final Brightness brightness in Brightness.values) {
      final GlobalKey boundaryKey = GlobalKey();
      final TestHomeRepository repository = _boardRepository();
      await _pumpExpanded(
        tester,
        section: HomeSectionId.companyTasks,
        repository: repository,
        brightness: brightness,
        boundaryKey: boundaryKey,
      );

      expect(find.text('任务看板'), findsOneWidget);
      final String path = await _savePng(
        tester,
        boundaryKey,
        'task-board-${brightness.name}',
      );
      expect(File(path).existsSync(), isTrue);
      expect(File(path).lengthSync(), greaterThan(10000));
      for (final HomeTaskSummary task in repository.companyTasks) {
        final Finder titleFinder = find.text(task.title);
        expect(titleFinder, findsOneWidget, reason: task.title);
        final Text title = tester.widget<Text>(titleFinder);
        final Finder tile = find
            .ancestor(of: titleFinder, matching: find.byType(HomeTaskTile))
            .first;
        final Material card = tester.widget<Material>(
          find.descendant(of: tile, matching: find.byType(Material)).first,
        );
        expect(
          _contrast(title.style!.color!, card.color!),
          greaterThanOrEqualTo(4.5),
          reason: '${brightness.name} ${task.title}',
        );
      }
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('事件纪浅/深色折叠与展开真实截图，四行示例与按钮均保持可读', (tester) async {
    for (final Brightness brightness in Brightness.values) {
      final GlobalKey boundaryKey = GlobalKey();
      final TestHomeRepository repository = TestHomeRepository()
        ..goals = const <HomeGoalSummary>[
          HomeGoalSummary(id: 'g-agenda', text: _agenda),
          HomeGoalSummary(id: 'g-2', text: '同步十一月验收结论'),
          HomeGoalSummary(id: 'g-3', text: '整理跨日任务检查清单'),
          HomeGoalSummary(id: 'g-4', text: '归档通知与标签复核记录'),
        ];
      await _pumpExpanded(
        tester,
        section: HomeSectionId.companyGoals,
        repository: repository,
        brightness: brightness,
        boundaryKey: boundaryKey,
      );

      final Finder goals = find.byType(NumberedGoalTile);
      expect(goals, findsNWidgets(4));
      for (int i = 0; i < goals.evaluate().length; i++) {
        final BuildContext goalContext = tester.element(goals.at(i));
        final AppColors goalColors = AppTheme.colors(goalContext);
        final Color overlay = NumberedGoalTile.background(goalContext);
        final DecoratedBox background = tester.widget<DecoratedBox>(
          find
              .descendant(of: goals.at(i), matching: find.byType(DecoratedBox))
              .first,
        );
        final BoxDecoration decoration = background.decoration as BoxDecoration;
        expect(
          decoration.color,
          overlay,
          reason: '第 ${i + 1} 条使用当前主题表面 70% 半透明底',
        );
        expect(overlay.a, closeTo(.70, .001));
        expect(decoration.color, goalColors.surface.withValues(alpha: .70));
        expect(decoration.border!.top.color, goalColors.hairline);
      }
      final Finder tile = goals.first;
      expect(
        find.textContaining('十一月协同验收', findRichText: true),
        findsOneWidget,
      );
      expect(find.text('展开全文'), findsOneWidget);

      final BuildContext context = tester.element(tile);
      final AppColors colors = AppTheme.colors(context);
      final Color actualFill = NumberedGoalTile.resolvedBackground(context);
      final Text body = tester.widget<Text>(
        find.descendant(
          of: tile,
          matching: find.byWidgetPredicate(
            (Widget widget) =>
                widget is Text &&
                widget.textSpan != null &&
                widget.textSpan!.toPlainText().contains('记录验收结论'),
          ),
        ),
      );
      final TextSpan bodySpan =
          (body.textSpan! as TextSpan).children!.last as TextSpan;
      expect(
        _contrast(bodySpan.style!.color!, actualFill),
        greaterThanOrEqualTo(4.5),
      );
      expect(bodySpan.style!.color, colors.ink);
      final TextButton toggle = tester.widget<TextButton>(
        find.byType(TextButton),
      );
      final Color actionInk = toggle.style!.foregroundColor!.resolve(
        <WidgetState>{},
      )!;
      expect(_contrast(actionInk, actualFill), greaterThanOrEqualTo(4.5));
      expect(actionInk, colors.inkMuted);

      final String collapsed = await _savePng(
        tester,
        boundaryKey,
        'event-journal-${brightness.name}-collapsed',
      );
      expect(File(collapsed).existsSync(), isTrue);
      expect(File(collapsed).lengthSync(), greaterThan(10000));

      await tester.tap(find.text('展开全文'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      expect(find.text('收起'), findsOneWidget);
      final String expanded = await _savePng(
        tester,
        boundaryKey,
        'event-journal-${brightness.name}-expanded',
      );
      expect(File(expanded).existsSync(), isTrue);
      expect(File(expanded).lengthSync(), greaterThan(10000));
    }
    expect(tester.takeException(), isNull);
  });
}
