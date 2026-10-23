/// 日历视觉回归的测试夹具 —— 只包含测试替身与截图辅助，不进入生产代码。
///
/// 真实生产控件（`FieldCalendarPage` 及其月/周/日子视图）在接近真实外壳的
/// 环境中渲染：360×800 / 390×844、浅色/深色、文字缩放 1.3、真实 NotoSansSC。
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/calendar/calendar_models.dart';
import 'package:pandora_actions/field/features/calendar/calendar_repository.dart';
import 'package:pandora_actions/field/navigation/field_page_actions.dart';
import 'package:pandora_actions/field/navigation/field_page_visibility.dart';
import 'package:pandora_actions/field/navigation/field_tabs.dart';
import 'package:pandora_actions/field/pages/field_calendar_page.dart';

import 'calendar_test_support.dart';

/// 视觉测试的画布尺寸与主题。
class CalendarVisualConfig {
  const CalendarVisualConfig({
    required this.size,
    required this.dark,
    required this.textScale,
    required this.businessToday,
  });

  final Size size;
  final bool dark;
  final double textScale;
  final DateTime businessToday;
}

/// 加载随产物分发的 NotoSansSC；真实截图不能使用测试默认的方块字体。
/// 同时加载 Flutter 自带的 MaterialIcons，避免任何 Material 图标退化成方块。
Future<void> loadNotoSansScForTests() async {
  final Uint8List? notoBytes = _readFontBytes(<String>[
    'assets/fonts/NotoSansSC-VF.ttf',
    'pandora_actions/assets/fonts/NotoSansSC-VF.ttf',
  ]);
  if (notoBytes == null) {
    throw StateError('找不到 NotoSansSC 字体资源，视觉截图会退化为方块字。');
  }

  final Uint8List? iconBytes = _readFontBytes(<String>[
    ..._materialIconsCandidates(),
  ]);
  if (iconBytes == null) {
    throw StateError('找不到 MaterialIcons 字体资源，无法完成真实截图。');
  }

  final FontLoader noto = FontLoader(AppThemeFont.family)
    ..addFont(Future<ByteData>.value(ByteData.sublistView(notoBytes)));
  final FontLoader icons = FontLoader('MaterialIcons')
    ..addFont(Future<ByteData>.value(ByteData.sublistView(iconBytes)));
  await Future.wait(<Future<void>>[noto.load(), icons.load()]);
}

Uint8List? _readFontBytes(List<String> candidates) {
  for (final String path in candidates) {
    final File file = File(path);
    if (file.existsSync()) return file.readAsBytesSync();
  }
  return null;
}

List<String> _materialIconsCandidates() {
  final List<String> candidates = <String>[];
  final String? flutterRoot = Platform.environment['FLUTTER_ROOT'];
  if (flutterRoot != null && flutterRoot.isNotEmpty) {
    candidates.add(
      '$flutterRoot/bin/cache/artifacts/material_fonts/'
      'MaterialIcons-Regular.otf',
    );
  }
  // 从 `flutter_tester.exe` / `dart.exe` 向上找 Flutter SDK 根目录。
  Directory directory = File(Platform.resolvedExecutable).parent;
  for (int depth = 0; depth < 8; depth++) {
    candidates.add(
      '${directory.path}/bin/cache/artifacts/material_fonts/'
      'MaterialIcons-Regular.otf',
    );
    final Directory parent = directory.parent;
    if (parent.path == directory.path) break;
    directory = parent;
  }
  return candidates;
}

/// 渲染真实日历页，返回用于截图的 RepaintBoundary Key。
///
/// 外壳模拟生产 `FieldShell` 的关键约束：顶部安全区 + 64dp 底部五入口导航；
/// 页面本身仍是生产 `FieldCalendarPage`，测试不注入 mock 到生产代码。
Future<GlobalKey> pumpCalendarVisual(
  WidgetTester tester, {
  required CalendarVisualConfig config,
  required FieldCalendarRepository repository,
}) async {
  tester.view.physicalSize = config.size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  final FieldPageVisibilityController visibility =
      FieldPageVisibilityController(visible: true);
  addTearDown(visibility.dispose);

  final GlobalKey captureKey = GlobalKey();
  final FieldPageActions actions = FieldPageActions(
    // 视觉证据按生产页眉渲染：外壳可用时加号与「回到本月」同排出现，
    // 窄屏宽度分配必须把新建入口计算在内。
    openTaskCreate: () {},
    openTaskDetail: (_) {},
    openJournalDetail: (_) {},
    setJournalFace: (_) {},
    goToBranch: (_) {},
  );

  final Widget shell = Scaffold(
    body: FieldPageScope(
      controller: visibility,
      isVisible: true,
      child: FieldPageActionsScope(
        actions: actions,
        child: FieldCalendarPage(
          repository: repository,
          clock: fixedClock(config.businessToday),
        ),
      ),
    ),
    bottomNavigationBar: NavigationBar(
      height: 64,
      selectedIndex: 1,
      onDestinationSelected: (_) {},
      destinations: FieldTabRegistry.descriptors
          .map(
            (descriptor) => NavigationDestination(
              icon: PaperIcon(descriptor.glyph, size: descriptor.iconSize),
              selectedIcon: PaperIcon(
                descriptor.glyph,
                size: descriptor.iconSize,
              ),
              label: descriptor.label,
              tooltip: descriptor.tooltip,
            ),
          )
          .toList(growable: false),
    ),
  );

  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: config.dark ? AppTheme.dark() : AppTheme.light(),
      home: MediaQuery(
        data: MediaQueryData(
          size: config.size,
          devicePixelRatio: 1,
          // 模拟状态栏；页面自己的页眉用 SafeArea 消费它。
          padding: const EdgeInsets.only(top: 24),
          viewPadding: const EdgeInsets.only(top: 24),
          textScaler: TextScaler.linear(config.textScale),
        ),
        child: RepaintBoundary(key: captureKey, child: shell),
      ),
    ),
  );
  await settleCalendarVisual(tester);
  return captureKey;
}

/// 让一次异步读取与首帧布局落地；不使用 `pumpAndSettle`，避免卡在
/// `OverflowText` 为自动滚动安排的定时器上。
Future<void> settleCalendarVisual(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 24));
  await tester.pump();
}

/// 截图写入仓库根目录 `.cache/ui-audit/implementation-v3/calendar/`，供主 Agent 肉眼复核。
///
/// `toImage` / `toByteData` 与文件写入必须完整放在 [WidgetTester.runAsync] 内：
/// widget 测试的 fakeAsync 不会驱动引擎的栅格与 IO Future，只包住局部会挂住进程。
Future<void> captureCalendarPng(
  WidgetTester tester,
  GlobalKey key,
  String fileName,
) => captureCalendarPngTo(
  tester,
  key,
  '.cache/ui-audit/implementation-v3/calendar',
  fileName,
);

/// 把当前帧写到仓库根目录下的指定相对目录（用于翻页动效的中间帧/终帧证据）。
Future<void> captureCalendarPngTo(
  WidgetTester tester,
  GlobalKey key,
  String relativeDirectory,
  String fileName,
) async {
  final RenderObject? renderObject = key.currentContext?.findRenderObject();
  if (renderObject is! RenderRepaintBoundary) {
    throw StateError('截图根节点不是 RepaintBoundary：$fileName');
  }
  await tester.runAsync(() async {
    final ui.Image image = await renderObject.toImage(pixelRatio: 2);
    try {
      final ByteData? data = await image.toByteData(
        format: ui.ImageByteFormat.png,
      );
      if (data == null) throw StateError('截图编码失败：$fileName');
      final Directory output = Directory(
        '${_repositoryRoot().path}/$relativeDirectory',
      )..createSync(recursive: true);
      File('${output.path}/$fileName')
          .writeAsBytesSync(data.buffer.asUint8List(), flush: true);
    } finally {
      image.dispose();
    }
  });
}

/// 用受版本管理的仓库标志定位根目录；干净 checkout 没有 `.cache`，
/// worktree 的 `.git` 也可能是文件，二者都不能作为根目录判断依据。
Directory _repositoryRoot() {
  Directory current = Directory.current.absolute;
  while (true) {
    final bool hasPackageMarker = File(
      '${current.path}/pandora_actions/pubspec.yaml',
    ).existsSync();
    final bool hasCiMarker = File('${current.path}/scripts/ci/run_checks.py')
        .existsSync();
    if (hasPackageMarker && hasCiMarker) return current;
    final Directory parent = current.parent;
    if (parent.path == current.path) {
      throw StateError(
        '找不到仓库根目录（需同时含 pandora_actions/pubspec.yaml 与 '
        'scripts/ci/run_checks.py）',
      );
    }
    current = parent;
  }
}

DateTime visualDate(int year, int month, int day) => DateTime(year, month, day);

/// 月/周/日视觉夹具：非空、跨天、重叠、四状态、超长标题。
List<CalendarTask> monthVisualTasks() {
  const TaskStatus ongoing = TaskStatus.ongoing;
  const TaskStatus pending = TaskStatus.pendingReview;
  const TaskStatus rejected = TaskStatus.rejected;
  const TaskStatus closed = TaskStatus.closed;
  return <CalendarTask>[
    // 6 周月的月初：同一格 5 条，触发 `+n` 提示，同时覆盖四种状态。
    calendarTask(
      'm-overflow-1',
      '完成 Q4 版本需求评审并同步各项目组排期',
      visualDate(2026, 8, 3),
      status: ongoing,
      createdAt: visualDate(2026, 7, 1),
    ),
    calendarTask(
      'm-overflow-2',
      '客户现场支持排期确认',
      visualDate(2026, 8, 3),
      status: pending,
      createdAt: visualDate(2026, 7, 2),
    ),
    calendarTask(
      'm-overflow-3',
      '数据看板指标口径对齐',
      visualDate(2026, 8, 3),
      status: rejected,
      createdAt: visualDate(2026, 7, 3),
    ),
    calendarTask(
      'm-overflow-4',
      '招聘流程线上化收尾',
      visualDate(2026, 8, 3),
      status: closed,
      createdAt: visualDate(2026, 7, 4),
    ),
    calendarTask(
      'm-overflow-5',
      '供应商结算单核对',
      visualDate(2026, 8, 3),
      status: ongoing,
      createdAt: visualDate(2026, 7, 5),
    ),
    // 跨天条：月格中在覆盖的每一天各出现一条。
    calendarTask(
      'm-span',
      '跨天：发布会全流程跟进',
      visualDate(2026, 8, 5),
      end: visualDate(2026, 8, 9),
      status: ongoing,
      createdAt: visualDate(2026, 7, 6),
    ),
    // 月中重叠条。
    calendarTask(
      'm-overlap',
      '回归测试与上线检查',
      visualDate(2026, 8, 7),
      end: visualDate(2026, 8, 8),
      status: pending,
      createdAt: visualDate(2026, 7, 7),
    ),
    calendarTask(
      'm-single',
      '单项任务',
      visualDate(2026, 8, 12),
      status: closed,
      createdAt: visualDate(2026, 7, 8),
    ),
    calendarTask(
      'm-day-long',
      '一条非常长的任务名称用于验证月格与日卡的单行自动滚动与可读性',
      visualDate(2026, 8, 17),
      status: ongoing,
      createdAt: visualDate(2026, 7, 9),
    ),
  ];
}

/// 周视图夹具：跨天、互不重叠合行、重叠分层、长标题。
List<CalendarTask> weekVisualTasks() {
  const TaskStatus ongoing = TaskStatus.ongoing;
  const TaskStatus pending = TaskStatus.pendingReview;
  const TaskStatus rejected = TaskStatus.rejected;
  const TaskStatus closed = TaskStatus.closed;
  return <CalendarTask>[
    calendarTask(
      'w-whole',
      '火箭队协作平台 v2 交付',
      visualDate(2026, 10, 12),
      end: visualDate(2026, 10, 18),
      status: ongoing,
      createdAt: visualDate(2026, 10, 1),
    ),
    calendarTask(
      'w-mid',
      '完成 Q4 版本需求评审并同步各项目组排期',
      visualDate(2026, 10, 13),
      end: visualDate(2026, 10, 15),
      status: pending,
      createdAt: visualDate(2026, 10, 2),
    ),
    calendarTask(
      'w-overlap',
      '回归测试',
      visualDate(2026, 10, 14),
      end: visualDate(2026, 10, 16),
      status: rejected,
      createdAt: visualDate(2026, 10, 3),
    ),
    calendarTask(
      'w-fri',
      '客户回访记录归档',
      visualDate(2026, 10, 16),
      status: closed,
      createdAt: visualDate(2026, 10, 4),
    ),
    calendarTask(
      'w-sat',
      '培训排期',
      visualDate(2026, 10, 17),
      end: visualDate(2026, 10, 18),
      status: ongoing,
      createdAt: visualDate(2026, 10, 5),
    ),
    calendarTask(
      'w-sun',
      '周报模板统一',
      visualDate(2026, 10, 18),
      status: pending,
      createdAt: visualDate(2026, 10, 6),
    ),
  ];
}

/// 周视图溢出夹具：同一周 18 条日程（都覆盖整周），需要上下拖动才可见全部。
List<CalendarTask> weekOverflowTasks() => <CalendarTask>[
  for (int index = 1; index <= 18; index++)
    calendarTask(
      'w-over-${index.toString().padLeft(2, '0')}',
      '第 $index 条排期',
      visualDate(2026, 10, 12),
      end: visualDate(2026, 10, 18),
      status: index.isEven ? TaskStatus.ongoing : TaskStatus.pendingReview,
      createdAt: visualDate(2026, 10, index.clamp(1, 18)),
    ),
];

/// 日视图夹具：同一天 8 条任务，含跨天与长标题。
List<CalendarTask> dayVisualTasks() {
  const TaskStatus ongoing = TaskStatus.ongoing;
  const TaskStatus pending = TaskStatus.pendingReview;
  const TaskStatus rejected = TaskStatus.rejected;
  const TaskStatus closed = TaskStatus.closed;
  return <CalendarTask>[
    calendarTask(
      'd-1',
      '火箭队协作平台 v2 交付',
      visualDate(2026, 10, 15),
      status: ongoing,
      createdAt: visualDate(2026, 10, 1),
    ),
    calendarTask(
      'd-2',
      '完成 Q4 版本需求评审并同步各项目组排期，标题很长用于验证单行滚动',
      visualDate(2026, 10, 15),
      status: pending,
      createdAt: visualDate(2026, 10, 2),
    ),
    calendarTask(
      'd-3',
      '客户现场支持排期确认',
      visualDate(2026, 10, 15),
      status: rejected,
      createdAt: visualDate(2026, 10, 3),
    ),
    calendarTask(
      'd-4',
      '数据看板指标口径对齐',
      visualDate(2026, 10, 13),
      end: visualDate(2026, 10, 16),
      status: ongoing,
      createdAt: visualDate(2026, 10, 4),
    ),
    calendarTask(
      'd-5',
      '招聘流程线上化收尾',
      visualDate(2026, 10, 15),
      status: closed,
      createdAt: visualDate(2026, 10, 5),
    ),
    calendarTask(
      'd-6',
      '供应商结算单核对',
      visualDate(2026, 10, 15),
      status: ongoing,
      createdAt: visualDate(2026, 10, 6),
    ),
    calendarTask(
      'd-7',
      '培训排期',
      visualDate(2026, 10, 15),
      status: pending,
      createdAt: visualDate(2026, 10, 7),
    ),
    calendarTask(
      'd-8',
      '周报模板统一',
      visualDate(2026, 10, 15),
      status: closed,
      createdAt: visualDate(2026, 10, 8),
    ),
  ];
}
