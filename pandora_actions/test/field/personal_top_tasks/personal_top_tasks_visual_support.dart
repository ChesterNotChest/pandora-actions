import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/personal_top_tasks/personal_top_tasks_models.dart';
import 'package:pandora_actions/field/navigation/field_tab.dart';
import 'package:pandora_actions/field/navigation/field_tabs.dart';
import 'package:pandora_actions/field/navigation/journal_face.dart';
import 'package:pandora_actions/field/navigation/journal_faces_host.dart';
import 'package:pandora_actions/field/pages/field_personal_top_tasks_page.dart';

import 'fake_personal_top_tasks_repository.dart';

/// 视觉证据配置：真实外壳约束（顶部安全区 + 64 高底部导航）与真实主题。
class PersonalTopVisualConfig {
  const PersonalTopVisualConfig({
    required this.size,
    required this.dark,
    required this.textScale,
  });

  final Size size;
  final bool dark;
  final double textScale;
}

/// 嵌入随包的 NotoSansSC；截图不能使用测试默认方块字。
Future<void> loadPersonalTopVisualFonts() async {
  final ByteData noto = await rootBundle.load('assets/fonts/NotoSansSC-VF.ttf');
  final FontLoader notoLoader = FontLoader(AppThemeFont.family)
    ..addFont(Future<ByteData>.value(noto));
  await notoLoader.load();

  final ByteData icons = await rootBundle.load(
    'fonts/MaterialIcons-Regular.otf',
  );
  final FontLoader iconLoader = FontLoader('MaterialIcons')
    ..addFont(Future<ByteData>.value(icons));
  await iconLoader.load();
}

/// 生产页面 + 真实页眉 + 底部导航的截图画布；返回用于截图的 RepaintBoundary key。
Future<GlobalKey> pumpPersonalTopVisual(
  WidgetTester tester, {
  required PersonalTopVisualConfig config,
}) async {
  tester.view.physicalSize = config.size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  final JournalFaceController controller = JournalFaceController(
    initial: JournalFace.personalTopTasks,
  );
  addTearDown(controller.dispose);

  final FakePersonalTopTasksRepository repository =
      FakePersonalTopTasksRepository(
        saved: tenVisualTasks(),
        candidates: tenVisualTasks(),
      );
  final GlobalKey captureKey = GlobalKey();
  final Widget page = FieldPersonalTopTasksPage(repository: repository);

  await tester.pumpWidget(
    RepaintBoundary(
      key: captureKey,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: config.dark ? AppTheme.dark() : AppTheme.light(),
        home: MediaQuery(
          data: MediaQueryData(
            size: config.size,
            devicePixelRatio: 1,
            // 模拟系统状态栏；页面自己的 PageHeader 通过 SafeArea 消费它。
            padding: const EdgeInsets.only(top: 24),
            viewPadding: const EdgeInsets.only(top: 24),
            textScaler: TextScaler.linear(config.textScale),
          ),
          child: AnimatedBuilder(
            animation: controller,
            child: page,
            builder: (BuildContext context, Widget? child) {
              return FieldJournalFaceScope(
                controller: controller,
                face: controller.value,
                child: Scaffold(
                  body: child,
                  bottomNavigationBar: NavigationBar(
                    height: 64,
                    selectedIndex: 2,
                    onDestinationSelected: (_) {},
                    destinations: FieldTabRegistry.descriptors
                        .map(
                          (FieldTabDescriptor descriptor) =>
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
                        )
                        .toList(growable: false),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    ),
  );

  await tester.pump();
  await tester.pump(const Duration(milliseconds: 24));
  await tester.pump();
  return captureKey;
}

/// 十条真实业务长标题；用于看窄屏、大字号下的行高与滚动可达性。
List<PersonalTopTaskSummary> tenVisualTasks() {
  const List<String> titles = <String>[
    '客户续约方案确认：华东区域重点客户第二轮商务谈判与交付窗口协调',
    '华东区域巡检复盘：门店陈列、库存周转与现场问题闭环',
    '版本发布窗口对齐：移动端与服务端联调、灰度与回滚预案',
    '供应商对账差异处理：第三季度付款单据与验收记录核对',
    '移动端性能专项验收：首屏耗时、列表滚动与弱网加载',
    '季度培训计划排期：新员工引导、合规课程与讲师确认',
    '客户现场支持安排：本周驻场人员、设备与问题升级路径',
    '数据看板指标校准：口径变更、历史数据回溯与口径说明',
    '重点客户回访记录：需求变化、满意度与后续行动项',
    '跨团队协作事项跟进：设计、研发与实施交付的依赖清单',
  ];
  const List<String> tagHexes = <String>[
    '#7299C4',
    '#AF8DBC',
    '#A9B96C',
    '#D98B83',
  ];
  return <PersonalTopTaskSummary>[
    for (int i = 0; i < titles.length; i++)
      PersonalTopTaskSummary(
        taskId: 'visual-t${i + 1}',
        title: titles[i],
        status: TaskStatus.values[i % TaskStatus.values.length],
        tagColorHex: tagHexes[i % tagHexes.length],
      ),
  ];
}

/// 写入仓库根 `.cache/ui-audit/implementation-v3/personal-top/`，供人工复核。
Future<void> capturePersonalTopPng(
  WidgetTester tester,
  GlobalKey key,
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
      if (data == null) {
        throw StateError('截图编码失败：$fileName');
      }
      final Directory output = Directory(
        '${_repositoryRoot().path}/.cache/ui-audit/implementation-v3/personal-top',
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
