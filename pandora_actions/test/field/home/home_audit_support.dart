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

/// 主页窄屏/截图审计的测试脚手架（只用于 `test/field/home/**`）。
///
/// - 页面是生产 [FieldHomePage]（真实 `FieldPageFrame`、四宫格、AsyncRegion）；
/// - 外壳补上真实的顶部安全区与底部五入口导航，得到接近 ActualOutcome 的可用高度；
/// - 字体显式加载产物内嵌的 NotoSansSC，中文宽度与生产一致；
/// - 仓库是测试端口替身，不进入生产代码。
class HomeTestRepository implements FieldHomeRepository {
  List<HomeGoalSummary> goals = const <HomeGoalSummary>[];
  List<HomeTaskSummary> companyTasks = const <HomeTaskSummary>[];
  List<HomeTaskSummary> related = const <HomeTaskSummary>[];
  List<HomeJournalSummary> journals = const <HomeJournalSummary>[];

  Object? goalsError;
  Object? companyTasksError;
  Object? relatedError;
  Object? journalError;

  /// 非空时该格保持读取中，直到测试主动完成它。
  Completer<List<HomeGoalSummary>>? goalsGate;
  Completer<List<HomeTaskSummary>>? companyTasksGate;
  Completer<List<HomeTaskSummary>>? relatedGate;
  Completer<List<HomeJournalSummary>>? journalsGate;

  int goalsCalls = 0;
  int companyTaskCalls = 0;
  int relatedCalls = 0;
  int journalCalls = 0;

  Future<List<T>> _answer<T>(
    List<T> data,
    Object? error,
    Completer<List<T>>? gate,
  ) {
    if (gate != null) return gate.future;
    if (error != null) return Future<List<T>>.error(error);
    return Future<List<T>>.value(data);
  }

  @override
  Future<List<HomeGoalSummary>> loadCompanyGoals() {
    goalsCalls++;
    return _answer<HomeGoalSummary>(goals, goalsError, goalsGate);
  }

  @override
  Future<List<HomeTaskSummary>> loadCompanyTopTasks() {
    companyTaskCalls++;
    return _answer<HomeTaskSummary>(
      companyTasks,
      companyTasksError,
      companyTasksGate,
    );
  }

  @override
  Future<List<HomeTaskSummary>> loadMyRelatedTasks() {
    relatedCalls++;
    return _answer<HomeTaskSummary>(related, relatedError, relatedGate);
  }

  @override
  Future<List<HomeJournalSummary>> loadRecentJournals() {
    journalCalls++;
    return _answer<HomeJournalSummary>(journals, journalError, journalsGate);
  }
}

class TestHomeClock extends FieldHomeClock {
  const TestHomeClock(this.fixed);

  final DateTime fixed;

  @override
  DateTime now() => fixed;
}

HomeGoalSummary testGoal(String id) => HomeGoalSummary(id: id, text: '目标 $id');

HomeTaskSummary testTask(
  String id, {
  TaskStatus status = TaskStatus.ongoing,
  DateTime? dueAt,
}) => HomeTaskSummary(id: id, title: '任务 $id', status: status, dueAt: dueAt);

HomeJournalSummary testJournal(String id, DateTime date) =>
    HomeJournalSummary(id: id, businessDate: date, text: '$id 的日志原文');

HomeTestRepository readyHomeRepository() => HomeTestRepository()
  ..goals = <HomeGoalSummary>[testGoal('g1')]
  ..companyTasks = <HomeTaskSummary>[
    testTask('t1', dueAt: DateTime(2026, 9, 22)),
  ]
  ..related = <HomeTaskSummary>[testTask('r1')]
  ..journals = <HomeJournalSummary>[testJournal('j1', DateTime(2026, 9, 20))];

HomeTestRepository emptyHomeRepository() => HomeTestRepository();

HomeTestRepository failedHomeRepository() => HomeTestRepository()
  ..goalsError = const FieldHomeFailure(
    HomeFailureKind.unknown,
    '服务暂时不可用，请稍后重试。',
  )
  ..companyTasksError = const FieldHomeFailure(
    HomeFailureKind.unknown,
    '服务暂时不可用，请稍后重试。',
  )
  ..relatedError = const FieldHomeFailure(
    HomeFailureKind.unknown,
    '服务暂时不可用，请稍后重试。',
  )
  ..journalError = const FieldHomeFailure(
    HomeFailureKind.unknown,
    '服务暂时不可用，请稍后重试。',
  );

HomeTestRepository loadingHomeRepository() => HomeTestRepository()
  ..goalsGate = Completer<List<HomeGoalSummary>>()
  ..companyTasksGate = Completer<List<HomeTaskSummary>>()
  ..relatedGate = Completer<List<HomeTaskSummary>>()
  ..journalsGate = Completer<List<HomeJournalSummary>>();

const Key homeAuditBoundaryKey = Key('field-home-audit-boundary');

bool _fontLoaded = false;

/// 加载产物内嵌的 NotoSansSC（不子集化、不请求外部字体）与 MaterialIcons。
///
/// 测试环境不会自动把 pubspec 里的字体装进字体集合；中文若退回测试字体，
/// 字宽与生产不一致，截图就没有复核价值。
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
    // 某些测试资源包不带 MaterialIcons；回退到当前 Flutter SDK 的字体文件。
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
  final Widget page = FieldHomePage(
    repository: repository,
    clock: TestHomeClock(DateTime(2026, 9, 20)),
  );
  final Widget scoped = FieldPageActionsScope(
    actions:
        actions ??
        FieldPageActions(
          openTaskDetail: (_) {},
          openTaskCreate: () {},
          openJournalDetail: (_) {},
          setJournalFace: (_) {},
          goToBranch: (_) {},
        ),
    child: page,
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
          // 模拟状态栏；底部导航自身贴底，页面 SafeArea 不重复加底部内边距。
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
                  Expanded(child: scoped),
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
            : scoped,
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

  // `toImage` / `toByteData` / 文件写入都必须整体放在 runAsync 里：
  // 只包其中一段会让 fakeAsync 与真实异步互相等待，测试写完文件也不退出。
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

/// `.cache/ui-audit/` 下的审计输出目录；供需要显式选择落盘位置的新审计使用。
///
/// [relativePath] 使用 `/` 分隔，例如 `home-ongoing-compact` 或
/// `fixes/shared-home`；内部按当前平台分隔符拼装。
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

/// 既有首页审计画廊的默认输出位置，保持原目录不变。
Directory _defaultOutputDirectory() =>
    homeAuditCacheDirectory('fixes/shared-home');

String viewportToken(Size size) =>
    '${size.width.toInt()}x${size.height.toInt()}';

String brightnessToken(Brightness brightness) =>
    brightness == Brightness.dark ? 'dark' : 'light';
