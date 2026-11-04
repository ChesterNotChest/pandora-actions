import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_icon.dart';
import 'package:pandora_actions/core/ui/task_status.dart';
import 'package:pandora_actions/field/features/home/home_models.dart';
import 'package:pandora_actions/field/features/home/home_repository.dart';
import 'package:pandora_actions/field/navigation/field_page_actions.dart';
import 'package:pandora_actions/field/navigation/field_tab.dart';
import 'package:pandora_actions/field/navigation/field_tabs.dart';
import 'package:pandora_actions/field/pages/field_home_page.dart';

import '../daily_plans/support.dart';
import 'home_test_support.dart';

export 'home_test_support.dart'
    show FixedNotificationRepository, TestHomeClock, testGoal, testTask;

/// 旧首页审计测试的兼容脚手架。
///
/// 新首页只有公司目标、公司重要事项和每日事项；这里保留旧测试仍在使用的
/// 仓库、页面外壳、字体加载与截图入口，但不再提供个人任务或日志端口。
class HomeTestRepository extends TestHomeRepository {}

HomeTestRepository readyHomeRepository() => HomeTestRepository()
  ..goals = <HomeGoalSummary>[testGoal('g1')]
  ..companyTasks = <HomeTaskSummary>[
    testTask('t1', dueAt: DateTime(2026, 9, 22)),
  ];

HomeTestRepository emptyHomeRepository() => HomeTestRepository();

HomeTestRepository failedHomeRepository() => HomeTestRepository()
  ..goalsError = const FieldHomeFailure(
    HomeFailureKind.unknown,
    '服务暂时不可用，请稍后重试。',
  )
  ..companyTasksError = const FieldHomeFailure(
    HomeFailureKind.unknown,
    '服务暂时不可用，请稍后重试。',
  );

HomeTestRepository loadingHomeRepository() => HomeTestRepository()
  ..goalsGate = Completer<List<HomeGoalSummary>>()
  ..companyTasksGate = Completer<List<HomeTaskSummary>>();

const Key homeAuditBoundaryKey = Key('field-home-audit-boundary');

bool _fontLoaded = false;

/// 加载产物内嵌的 NotoSansSC 与 MaterialIcons。
Future<void> loadEmbeddedHomeFont() async {
  if (_fontLoaded) return;
  final FontLoader noto = FontLoader(AppTheme.fontFamily);
  noto.addFont(rootBundle.load('assets/fonts/NotoSansSC-VF.ttf'));
  await noto.load();
  await _loadMaterialIcons();
  _fontLoaded = true;
}

Future<void> _loadMaterialIcons() async {
  ByteData? bytes;
  try {
    bytes = await rootBundle.load('fonts/MaterialIcons-Regular.otf');
  } catch (_) {
    final Directory? fontDir = _materialFontDirectory();
    final File file = File(
      '${fontDir?.path}${Platform.pathSeparator}MaterialIcons-Regular.otf',
    );
    if (file.existsSync()) {
      bytes = ByteData.sublistView(file.readAsBytesSync());
    }
  }
  if (bytes == null) {
    throw StateError('无法加载 MaterialIcons 字体（测试资源与 Flutter SDK 均不可用）');
  }
  final FontLoader loader = FontLoader('MaterialIcons');
  loader.addFont(Future<ByteData>.value(bytes));
  await loader.load();
}

Directory? _materialFontDirectory() {
  final List<Directory> roots = <Directory>[
    Directory(Platform.resolvedExecutable).parent,
    if (Platform.environment['FLUTTER_ROOT'] case final String root?)
      Directory(root),
  ];
  for (final Directory start in roots) {
    Directory current = start;
    for (int depth = 0; depth < 8; depth++) {
      final Directory candidate = Directory(
        '${current.path}${Platform.pathSeparator}bin'
        '${Platform.pathSeparator}cache'
        '${Platform.pathSeparator}artifacts'
        '${Platform.pathSeparator}material_fonts',
      );
      if (candidate.existsSync()) return candidate;
      if (current.parent.path == current.path) break;
      current = current.parent;
    }
  }
  return null;
}

/// 360x800 / 390x844 等逻辑尺寸；物理像素比用 1，截图时再按 3x 栅格化。
Future<void> pumpHomeAudit(
  WidgetTester tester, {
  required HomeTestRepository repository,
  required Size viewport,
  required Brightness brightness,
  double textScale = 1.3,
  bool withNavigation = true,
  FieldPageActions? actions,
}) async {
  await loadEmbeddedHomeFont();
  tester.view.physicalSize = viewport;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    homeAuditApp(
      repository: repository,
      brightness: brightness,
      textScale: textScale,
      withNavigation: withNavigation,
      actions: actions,
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 32));
  await tester.pump(const Duration(milliseconds: 32));
}

Widget homeAuditApp({
  required HomeTestRepository repository,
  required Brightness brightness,
  double textScale = 1.3,
  bool withNavigation = true,
  FieldPageActions? actions,
  ThemeData? theme,
}) {
  final Widget page = FieldPageActionsScope(
    actions:
        actions ??
        FieldPageActions(
          openTaskDetail: (_) {},
          openTaskCreate: () {},
          openJournalDetail: (_) {},
          setJournalFace: (_) {},
          goToBranch: (_) {},
        ),
    child: FieldHomePage(
      repository: repository,
      dailyPlansRepository: FakeDailyPlansRepository(),
      clock: TestHomeClock(DateTime(2026, 9, 20)),
      businessTime: testBusinessTime,
      sessionKey: 'user-a',
      notificationRepository: FixedNotificationRepository(0),
    ),
  );

  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: theme ?? AppTheme.light(),
    darkTheme: AppTheme.dark(),
    themeMode: brightness == Brightness.dark ? ThemeMode.dark : ThemeMode.light,
    builder: (BuildContext context, Widget? child) {
      final MediaQueryData media = MediaQuery.of(context);
      return MediaQuery(
        data: media.copyWith(
          textScaler: TextScaler.linear(textScale),
          padding: const EdgeInsets.only(top: 24),
          viewPadding: const EdgeInsets.only(top: 24),
        ),
        child: child ?? const SizedBox.shrink(),
      );
    },
    home: RepaintBoundary(
      key: homeAuditBoundaryKey,
      child: Scaffold(
        body: withNavigation
            ? Column(
                children: <Widget>[
                  Expanded(child: page),
                  NavigationBar(
                    height: 64,
                    selectedIndex: 0,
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
              )
            : page,
      ),
    ),
  );
}

Future<String> captureHomeAuditPng(
  WidgetTester tester,
  String name, {
  Directory? outputDirectory,
}) async {
  final RenderRepaintBoundary boundary = tester
      .renderObject<RenderRepaintBoundary>(find.byKey(homeAuditBoundaryKey));

  final String? path = await tester.runAsync<String>(() async {
    final Directory output = outputDirectory ?? _defaultOutputDirectory();
    final ui.Image image = await boundary.toImage(pixelRatio: 3);
    final ByteData? data = await image.toByteData(
      format: ui.ImageByteFormat.png,
    );
    image.dispose();
    if (data == null) {
      throw StateError('无法编码主页审计截图：$name');
    }
    final File file = File('${output.path}${Platform.pathSeparator}$name.png');
    await file.writeAsBytes(data.buffer.asUint8List(), flush: true);
    return file.path;
  });
  if (path == null) {
    throw StateError('主页审计截图未能在真实异步中完成：$name');
  }
  return path;
}

Directory homeAuditCacheDirectory(String relativePath) {
  final Directory packageRoot = Directory.current;
  final Directory repoRoot = packageRoot.parent.path.endsWith('pandora-actions')
      ? packageRoot.parent
      : packageRoot;
  final String suffix = relativePath.split('/').join(Platform.pathSeparator);
  final Directory output = Directory(
    '${repoRoot.path}${Platform.pathSeparator}.cache'
    '${Platform.pathSeparator}ui-audit'
    '${Platform.pathSeparator}$suffix',
  );
  output.createSync(recursive: true);
  return output;
}

Directory _defaultOutputDirectory() =>
    homeAuditCacheDirectory('fixes/shared-home');

String viewportToken(Size size) =>
    '${size.width.toInt()}x${size.height.toInt()}';

String brightnessToken(Brightness brightness) =>
    brightness == Brightness.dark ? 'dark' : 'light';

// 兼容旧审计测试仍在引用的任务状态辅助类型。
typedef HomeTaskStatus = TaskStatus;
