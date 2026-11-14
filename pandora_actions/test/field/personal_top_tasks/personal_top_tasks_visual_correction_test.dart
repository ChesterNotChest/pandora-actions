import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/personal_top_tasks/personal_top_tasks_models.dart';
import 'package:pandora_actions/field/features/personal_top_tasks/personal_top_tasks_repository.dart';
import 'package:pandora_actions/field/navigation/journal_face.dart';
import 'package:pandora_actions/field/navigation/journal_face_header.dart';
import 'package:pandora_actions/field/navigation/journal_faces_host.dart';
import 'package:pandora_actions/field/pages/field_personal_top_tasks_page.dart';

import 'fake_personal_top_tasks_repository.dart';
import 'page_test_harness.dart';

void main() {
  group('页眉双面切换', () {
    testWidgets('切换动作固定在正常 PageHeader 内，不产生第二个悬浮入口', (
      WidgetTester tester,
    ) async {
      final controller = await _pumpWithFace(
        tester,
        repository: FakePersonalTopTasksRepository(saved: manyTasks(10)),
        size: const Size(390, 844),
      );

      expect(find.byType(PageHeader), findsOneWidget);
      expect(find.byTooltip('切换到日志'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(PageHeader),
          matching: find.byTooltip('切换到日志'),
        ),
        findsOneWidget,
      );
      expect(find.byTooltip('切换到个人十大任务'), findsNothing);

      final PageHeader header = tester.widget<PageHeader>(
        find.byType(PageHeader),
      );
      expect(header.preferredSize.height, PageHeader.standardHeight);
      expect(header.actions, isEmpty);
      expect(header.leadingAction, isNotNull);
      expect(header.leadingAction!.glyph, PaperGlyph.journal);
      expect(header.leadingAction!.tooltip, '切换到日志');
      final actionRect = tester.getRect(find.byTooltip('切换到日志'));
      expect(actionRect.center.dx, lessThan(390 / 2));
      expect(actionRect.width, greaterThanOrEqualTo(48));
      expect(actionRect.height, greaterThanOrEqualTo(48));

      final Offset before = tester.getCenter(find.byTooltip('切换到日志'));
      await tester.drag(
        find.byKey(const Key('personal-top-tasks-list')),
        const Offset(0, -300),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.getCenter(find.byTooltip('切换到日志')), before);

      await tester.tap(find.byTooltip('切换到日志'));
      await tester.pump();
      expect(controller.value, JournalFace.journal);
      // 日志面不提供同一入口的翻转动作：入口只在视图页眉。
      expect(find.byTooltip('切换到个人十大任务'), findsNothing);
    });

    testWidgets('十大任务面保留回到日志的页眉动作，切回后另一面状态仍在', (WidgetTester tester) async {
      final controller = JournalFaceController();
      addTearDown(controller.dispose);
      final repository = FakePersonalTopTasksRepository(saved: manyTasks(5));

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: AnimatedBuilder(
            animation: controller,
            builder: (BuildContext context, Widget? child) {
              return FieldJournalFaceScope(
                controller: controller,
                face: controller.value,
                child: JournalFacesHost(
                  initialFace: JournalFace.journal,
                  buildJournal: () => _JournalFaceProbe(
                    key: const Key('probe-journal-face'),
                    child: TextButton(
                      onPressed: () =>
                          controller.show(JournalFace.personalTopTasks),
                      child: const Text('日志占位'),
                    ),
                  ),
                  buildPersonalTopTasks: () =>
                      FieldPersonalTopTasksPage(repository: repository),
                ),
              );
            },
          ),
        ),
      );
      await tester.pump();
      await tester.pump(kAsyncSettle);

      expect(find.text('日志占位'), findsOneWidget);
      expect(find.byTooltip(RegExp(r'^切换到')), findsNothing);

      // 日志面没有翻转动作，改由面内动作进入十大任务面（生产上来自视图页眉）。
      await tester.tap(find.text('日志占位'));
      await tester.pump();
      await tester.pump(kAsyncSettle);
      expect(controller.value, JournalFace.personalTopTasks);
      expect(find.byTooltip('切换到日志'), findsOneWidget);
      expect(
        find.byType(FieldPersonalTopTasksPage, skipOffstage: false),
        findsOneWidget,
      );
      // 日志面没有重建：仍在 IndexedStack 的 offstage 槽位里。
      expect(
        find.byKey(const Key('probe-journal-face'), skipOffstage: false),
        findsOneWidget,
      );

      await tester.tap(find.byTooltip('切换到日志'));
      await tester.pump();
      await tester.pump(kAsyncSettle);
      expect(controller.value, JournalFace.journal);
      expect(find.text('日志占位'), findsOneWidget);
    });
  });

  group('任务行信息层级', () {
    testWidgets('360×800、1.3 倍字号：标题独占主行主要宽度，状态在次级行', (
      WidgetTester tester,
    ) async {
      const String longTitle = '客户续约方案确认：华东区域重点客户第二轮商务谈判与交付窗口协调';
      final repository = FakePersonalTopTasksRepository(
        saved: <PersonalTopTaskSummary>[
          ongoingTask('t1', title: longTitle),
          ongoingTask('t2'),
        ],
      );
      await pumpPersonalTopTasksPage(
        tester,
        repository: repository,
        size: const Size(360, 800),
        textScale: 1.3,
      );
      await enterEditMode(tester);

      final Rect row = tester.getRect(
        find.byKey(const Key('personal-top-tasks-item-t1')),
      );
      final Rect title = tester.getRect(
        find.byKey(const Key('personal-top-tasks-title-t1')),
      );
      final Rect status = tester.getRect(
        find.byKey(const Key('personal-top-tasks-status-t1')),
      );

      expect(
        title.width,
        greaterThan(row.width * 0.55),
        reason: '标题必须占主要阅读宽度，不能与把手、圆 X、状态挤在一行',
      );
      expect(
        status.top,
        greaterThanOrEqualTo(title.bottom - 0.5),
        reason: '状态应退到标题下方的次级信息行',
      );
      expect(
        tester
            .getSize(find.byKey(const Key('personal-top-tasks-item-t1')))
            .height,
        greaterThan(56),
        reason: '行高随大字号自然撑开，不压缩行高',
      );

      final OverflowText titleWidget = tester.widget<OverflowText>(
        find.byKey(const Key('personal-top-tasks-title-t1')),
      );
      final AppTextStyles text = AppTheme.text(
        tester.element(find.byKey(const Key('personal-top-tasks-item-t1'))),
      );
      expect(titleWidget.style?.fontSize, text.body.fontSize);
      expect(find.text(longTitle), findsOneWidget);
      expect(find.text('t1'), findsNothing, reason: '不得展示内部任务 ID');
      expect(find.textContaining('任务 t1'), findsNothing);
    });

    testWidgets('真实任务标题原样保留，不按标题正则删改', (WidgetTester tester) async {
      const String realTitle = '任务交接复盘：客户交付材料整理';
      await pumpPersonalTopTasksPage(
        tester,
        repository: FakePersonalTopTasksRepository(
          saved: <PersonalTopTaskSummary>[ongoingTask('t1', title: realTitle)],
        ),
        size: const Size(360, 800),
      );

      expect(find.text(realTitle), findsOneWidget);
      expect(find.text('t1'), findsNothing);
      expect(find.textContaining('任务01'), findsNothing);
      expect(find.textContaining('Task01'), findsNothing);
    });
  });

  group('添加任务在名单滚动区末尾', () {
    testWidgets('footer 是虚线加号条目，不计入任务数量、不参与排序', (WidgetTester tester) async {
      final repository = FakePersonalTopTasksRepository(
        saved: manyTasks(3),
        candidates: manyTasks(5),
      );
      await pumpPersonalTopTasksPage(tester, repository: repository);
      await enterEditMode(tester);

      final ReorderableListView list = tester.widget<ReorderableListView>(
        find.byKey(const Key('personal-top-tasks-list')),
      );
      expect(list.footer, isNotNull);
      expect(list.itemCount, 3);
      expect(
        find.descendant(
          of: find.byKey(const Key('personal-top-tasks-list-region')),
          matching: find.byKey(const Key('personal-top-tasks-add')),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('personal-top-tasks-add')),
          matching: find.byType(ReorderableDelayedDragStartListener),
        ),
        findsNothing,
        reason: '添加入口不能被当成任务行或被拖动排序',
      );
      expect(
        tester.getTopLeft(find.byKey(const Key('personal-top-tasks-add'))).dy,
        greaterThan(
          tester
              .getTopLeft(find.byKey(const Key('personal-top-tasks-item-t3')))
              .dy,
        ),
      );

      await openPicker(tester);
      expect(
        find.byKey(const Key('personal-top-tasks-candidate-list')),
        findsOneWidget,
      );
    });

    testWidgets('空名单进入编辑后仍能从末尾虚线条目进入选择', (WidgetTester tester) async {
      final repository = FakePersonalTopTasksRepository(
        saved: const <PersonalTopTaskSummary>[],
        candidates: <PersonalTopTaskSummary>[ongoingTask('t1')],
      );
      await pumpPersonalTopTasksPage(
        tester,
        repository: repository,
        size: const Size(360, 800),
      );

      expect(find.text('还没有个人十大任务'), findsOneWidget);
      // 正常的空结果不是失败：不出现可见的重试按钮。
      expect(find.textContaining('重试'), findsNothing);
      expect(find.textContaining('重新读取'), findsNothing);
      await enterEditMode(tester);

      expect(find.text('还没有个人十大任务'), findsNothing);
      expect(
        find.byKey(const Key('personal-top-tasks-list-region')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('personal-top-tasks-add')), findsOneWidget);
      expect(
        tester
            .widget<ReorderableListView>(
              find.byKey(const Key('personal-top-tasks-list')),
            )
            .itemCount,
        0,
      );

      await openPicker(tester);
      expect(
        find.byKey(const Key('personal-top-tasks-candidate-list')),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(const Key('personal-top-tasks-candidate-t1')),
      );
      await tester.pump();
      await tester.tap(
        find.byKey(const Key('personal-top-tasks-picker-confirm')),
      );
      await tester.pump();
      await tester.pump(kAsyncSettle);

      expect(
        find.byKey(const Key('personal-top-tasks-item-t1')),
        findsOneWidget,
      );
      expect(
        tester
            .widget<ReorderableListView>(
              find.byKey(const Key('personal-top-tasks-list')),
            )
            .itemCount,
        1,
      );
      expect(find.byKey(const Key('personal-top-tasks-add')), findsOneWidget);
    });

    testWidgets('十条长标题滚到末尾可达虚线添加入口，保存与取消仍固定可见', (WidgetTester tester) async {
      final repository = FakePersonalTopTasksRepository(
        saved: _tenLongTasks(),
        candidates: _tenLongTasks(),
      );
      await pumpPersonalTopTasksPage(
        tester,
        repository: repository,
        size: const Size(360, 800),
        textScale: 1.3,
      );
      await enterEditMode(tester);

      final Finder add = find.byKey(const Key('personal-top-tasks-add'));
      final ScrollController controller = tester
          .widget<ReorderableListView>(
            find.byKey(const Key('personal-top-tasks-list')),
          )
          .scrollController!;
      for (int i = 0; i < 10 && add.evaluate().isEmpty; i++) {
        controller.jumpTo(controller.position.maxScrollExtent);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.ensureVisible(add);
      await tester.pump();

      expect(add.hitTestable(), findsOneWidget);
      expect(find.byKey(const Key('personal-top-tasks-save')), findsOneWidget);
      expect(
        find.byKey(const Key('personal-top-tasks-cancel-edit')),
        findsOneWidget,
      );
      expect(
        tester
            .widget<ReorderableListView>(
              find.byKey(const Key('personal-top-tasks-list')),
            )
            .itemCount,
        10,
      );
      expect(tester.takeException(), isNull);
    });
  });
}

Future<JournalFaceController> _pumpWithFace(
  WidgetTester tester, {
  required PersonalTopTasksRepository repository,
  required Size size,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  final JournalFaceController controller = JournalFaceController(
    initial: JournalFace.personalTopTasks,
  );
  addTearDown(controller.dispose);

  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      home: MediaQuery(
        data: MediaQueryData(
          size: size,
          devicePixelRatio: 1,
          padding: const EdgeInsets.only(top: 24),
          viewPadding: const EdgeInsets.only(top: 24),
        ),
        child: AnimatedBuilder(
          animation: controller,
          child: FieldPersonalTopTasksPage(repository: repository),
          builder: (BuildContext context, Widget? child) {
            return FieldJournalFaceScope(
              controller: controller,
              face: controller.value,
              child: child!,
            );
          },
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(kAsyncSettle);
  return controller;
}

/// 最小日志面探针：只验证宿主的页眉切换与保活，不接入真实日志页。
class _JournalFaceProbe extends StatelessWidget {
  const _JournalFaceProbe({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: PageHeader(actions: journalFaceHeaderActions(context)),
      body: Center(child: child),
    );
  }
}

List<PersonalTopTaskSummary> _tenLongTasks() {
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
  return <PersonalTopTaskSummary>[
    for (int i = 0; i < titles.length; i++)
      PersonalTopTaskSummary(
        taskId: 't${i + 1}',
        title: titles[i],
        status: TaskStatus.values[i % TaskStatus.values.length],
      ),
  ];
}
