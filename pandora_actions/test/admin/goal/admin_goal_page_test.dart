import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/goal/widgets/goal_drag_handle.dart';
import 'package:pandora_actions/admin/features/goal/widgets/goal_edit_dialog.dart';
import 'package:pandora_actions/admin/features/goal/widgets/goal_picker_dialog.dart';
import 'package:pandora_actions/admin/features/goal/widgets/goal_remove_button.dart';
import 'package:pandora_actions/admin/pages/admin_goal_page.dart';
import 'package:pandora_actions/admin/shell/admin_long_text.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import 'fake_goal_repository.dart';

const ValueKey<String> configColumnKey = ValueKey<String>('goal-config-column');
const ValueKey<String> poolColumnKey = ValueKey<String>('goal-pool-column');

Finder configRow(String id) =>
    find.byKey(ValueKey<String>('goal-config-row-$id'));
Finder poolRow(String id) => find.byKey(ValueKey<String>('goal-pool-row-$id'));
Finder handleOf(String id) =>
    find.byKey(ValueKey<String>('goal-config-handle-$id'));
Finder removeOf(String id) =>
    find.byKey(ValueKey<String>('goal-config-remove-$id'));

Future<void> pumpGoalPage(
  WidgetTester tester, {
  required AdminGoalRepository repository,
  VoidCallback? onOpenArchive,
  ThemeData? theme,
  Size size = const Size(1360, 860),
  bool settle = true,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: theme ?? AppTheme.light(),
      home: AdminGoalPage(repository: repository, onOpenArchive: onOpenArchive),
    ),
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
}

double topOf(WidgetTester tester, Finder finder) =>
    tester.getTopLeft(finder).dy;

void main() {
  group('两个列区与目标池标题', () {
    testWidgets('展示配置列区与标题为「目标池」的表格列区同时存在', (WidgetTester tester) async {
      final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
        ongoing: <AdminGoal>[fakeGoal('g1', text: '原文一')],
        configIds: <String>['g1'],
      );
      await pumpGoalPage(tester, repository: repository);

      expect(find.text('公司十大目标'), findsOneWidget);
      expect(find.text('目标池'), findsOneWidget);
      expect(find.textContaining('未结束'), findsNothing);
      expect(find.byKey(configColumnKey), findsOneWidget);
      expect(find.byKey(poolColumnKey), findsOneWidget);
    });

    testWidgets('目标池表格只呈现已确认字段与两态状态', (WidgetTester tester) async {
      final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
        ongoing: <AdminGoal>[fakeGoal('g1', text: '原文一', creatorName: '张三')],
      );
      await pumpGoalPage(tester, repository: repository);

      expect(find.text('目标原文'), findsOneWidget);
      expect(find.text('创建者'), findsOneWidget);
      expect(find.text('最近编辑时间'), findsOneWidget);
      expect(find.text('状态'), findsOneWidget);
      expect(find.text('2026.09.01 周二'), findsOneWidget);
      expect(find.text('张三'), findsOneWidget);
      expect(find.text('进行中'), findsWidgets);

      for (final String banned in <String>[
        '期限',
        '紧急度',
        '待审核',
        '已驳回',
        '已关闭',
        '未结束',
      ]) {
        expect(find.textContaining(banned), findsNothing, reason: banned);
      }
    });

    testWidgets('常驻解释文字已移除：标题、字段、状态与动作足够', (WidgetTester tester) async {
      final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
        ongoing: <AdminGoal>[fakeGoal('g1', text: '原文一')],
        configIds: <String>['g1'],
      );
      await pumpGoalPage(tester, repository: repository);

      for (final String removed in <String>[
        '选取与顺序独立保存',
        '当前职位仅可查看',
        '创建者与最近编辑时间会自动记录',
        '只列出进行中的目标',
        '只移出配置，不删除、不归档',
      ]) {
        expect(find.textContaining(removed), findsNothing, reason: removed);
      }
      expect(find.text('已选 1/10'), findsOneWidget);
      expect(find.text('共 1 条'), findsOneWidget);
      expect(find.text('目标原文'), findsOneWidget);
      expect(find.text('创建者'), findsOneWidget);
    });

    testWidgets('新建表单不再常驻说明，字段与错误足够', (WidgetTester tester) async {
      final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
        ongoing: <AdminGoal>[fakeGoal('g1')],
      );
      await pumpGoalPage(tester, repository: repository);

      await tester.tap(find.text('新建目标'));
      await tester.pumpAndSettle();

      expect(find.byType(GoalEditDialog), findsOneWidget);
      expect(find.textContaining('会自动记录'), findsNothing);
      expect(find.text('填写目标的完整原文'), findsNothing);
      expect(
        find.descendant(
          of: find.byType(GoalEditDialog),
          matching: find.text('目标原文'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('已归档目标不出现在目标池', (WidgetTester tester) async {
      final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
        ongoing: <AdminGoal>[
          fakeGoal('g1', text: '进行中的原文'),
          fakeGoal('g2', text: '已归档的原文', status: GoalStatus.archived),
        ],
      );
      await pumpGoalPage(tester, repository: repository);

      expect(find.text('进行中的原文'), findsOneWidget);
      expect(find.text('已归档的原文'), findsNothing);
    });

    testWidgets('目标池分页有明确末页并可继续加载', (WidgetTester tester) async {
      final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
        ongoing: List<AdminGoal>.generate(
          25,
          (int i) => fakeGoal('p${i + 1}', text: '分页目标 ${i + 1}'),
        ),
      );
      await pumpGoalPage(tester, repository: repository);

      expect(find.text('加载更多'), findsOneWidget);
      expect(find.text('没有更多了'), findsNothing);

      await tester.tap(find.text('加载更多'));
      await tester.pumpAndSettle();

      expect(repository.ongoingCalls, 2);
      expect(find.text('没有更多了'), findsOneWidget);
      expect(find.textContaining('共 25 条'), findsOneWidget);
    });

    testWidgets('窄窗口下行内动作换行而不溢出，三个动作都仍在', (WidgetTester tester) async {
      final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
        ongoing: <AdminGoal>[fakeGoal('g1', text: '窄窗口目标')],
        configIds: <String>['g1'],
      );
      // 1024 宽时动作区不足以放下三个动作：必须换行，不得横向溢出（这里任何
      // RenderFlex overflow 都会让本用例失败）。
      await pumpGoalPage(
        tester,
        repository: repository,
        size: const Size(1024, 800),
      );

      expect(poolRow('g1'), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('goal-pool-add-g1')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('goal-pool-edit-g1')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('goal-pool-archive-g1')),
        findsOneWidget,
      );
    });
  });

  group('两栏等高', () {
    testWidgets('条目数明显不同时两栏仍上下对齐、等高', (WidgetTester tester) async {
      final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
        ongoing: List<AdminGoal>.generate(
          9,
          (int i) => fakeGoal('p${i + 1}', text: '目标池第 ${i + 1} 条'),
        ),
        configIds: <String>['p1', 'p2'],
      );
      await pumpGoalPage(tester, repository: repository);

      final Size config = tester.getSize(find.byKey(configColumnKey));
      final Size pool = tester.getSize(find.byKey(poolColumnKey));

      expect(config.height, pool.height);
      expect(
        tester.getTopLeft(find.byKey(configColumnKey)).dy,
        tester.getTopLeft(find.byKey(poolColumnKey)).dy,
      );
      expect(config.height, greaterThan(300));
    });

    testWidgets('一栏为空、另一栏读取失败时仍等高', (WidgetTester tester) async {
      final FakeAdminGoalRepository repository =
          FakeAdminGoalRepository(ongoing: <AdminGoal>[fakeGoal('g1')])
            ..configReadFailure = const GoalFailure(
              GoalFailureKind.unexpected,
              '配置读取失败',
            );
      await pumpGoalPage(tester, repository: repository);

      expect(find.text('尚未配置公司十大目标'), findsNothing);
      expect(find.text('展示配置读取失败'), findsOneWidget);

      final Size config = tester.getSize(find.byKey(configColumnKey));
      final Size pool = tester.getSize(find.byKey(poolColumnKey));
      expect(config.height, pool.height);
    });

    testWidgets('一栏加载中、另一栏已有内容时仍等高', (WidgetTester tester) async {
      final Completer<void> gate = Completer<void>();
      final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
        ongoing: <AdminGoal>[fakeGoal('g1')],
      )..firstOngoingGate = gate;

      await pumpGoalPage(tester, repository: repository, settle: false);
      // 有限 pump（不能用 pumpAndSettle：加载动画会持续调度帧）：
      // 先让「展示配置已就绪」的结果落到界面上，再断言只剩目标池一栏在加载。
      await tester.pump();
      await tester.pump();

      expect(find.text('正在读取'), findsOneWidget);
      expect(find.text('尚未配置公司十大目标'), findsOneWidget);

      final Size config = tester.getSize(find.byKey(configColumnKey));
      final Size pool = tester.getSize(find.byKey(poolColumnKey));
      expect(config.height, pool.height);

      gate.complete();
      await tester.pumpAndSettle();
      expect(poolRow('g1'), findsOneWidget);
    });

    testWidgets('空目标池也保持等高并呈现空态', (WidgetTester tester) async {
      final FakeAdminGoalRepository repository = FakeAdminGoalRepository();
      await pumpGoalPage(tester, repository: repository);

      expect(find.text('目标池为空'), findsOneWidget);
      expect(find.text('尚未配置公司十大目标'), findsOneWidget);

      final Size config = tester.getSize(find.byKey(configColumnKey));
      final Size pool = tester.getSize(find.byKey(poolColumnKey));
      expect(config.height, pool.height);
    });

    testWidgets('深色主题下两栏同样等高且不缺失内容', (WidgetTester tester) async {
      final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
        ongoing: <AdminGoal>[fakeGoal('g1', text: '原文一')],
        configIds: <String>['g1'],
      );
      await pumpGoalPage(
        tester,
        repository: repository,
        theme: AppTheme.dark(),
      );

      expect(find.text('目标池'), findsOneWidget);
      expect(find.text('原文一'), findsWidgets);
      expect(
        tester.getSize(find.byKey(configColumnKey)).height,
        tester.getSize(find.byKey(poolColumnKey)).height,
      );
    });
  });

  group('展示配置编辑控件', () {
    testWidgets('已入选行左侧有三横线把手、右侧有圆形叉号，且没有上移/下移文字按钮', (
      WidgetTester tester,
    ) async {
      final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
        ongoing: <AdminGoal>[fakeGoal('g1'), fakeGoal('g2')],
        configIds: <String>['g1', 'g2'],
      );
      await pumpGoalPage(tester, repository: repository);

      expect(find.byType(GoalDragHandle), findsNWidgets(2));
      expect(find.byType(GoalRemoveButton), findsNWidgets(2));
      expect(find.text('上移'), findsNothing);
      expect(find.text('下移'), findsNothing);

      // 把手在行左侧、叉号在行右侧。
      final double handleX = tester.getCenter(handleOf('g1')).dx;
      final double removeX = tester.getCenter(removeOf('g1')).dx;
      expect(handleX, lessThan(removeX));
    });

    testWidgets('按住把手拖动改变展示顺序（只改草稿，不立即保存）', (WidgetTester tester) async {
      final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
        ongoing: <AdminGoal>[fakeGoal('g1'), fakeGoal('g2'), fakeGoal('g3')],
        configIds: <String>['g1', 'g2', 'g3'],
      );
      await pumpGoalPage(tester, repository: repository);

      expect(
        topOf(tester, configRow('g1')),
        lessThan(topOf(tester, configRow('g2'))),
      );
      expect(
        topOf(tester, configRow('g2')),
        lessThan(topOf(tester, configRow('g3'))),
      );

      final TestGesture gesture = await tester.startGesture(
        tester.getCenter(handleOf('g3')),
      );
      await tester.pump(const Duration(milliseconds: 40));
      for (int i = 0; i < 8; i++) {
        await gesture.moveBy(const Offset(0, -28));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await gesture.up();
      await tester.pumpAndSettle();

      expect(
        topOf(tester, configRow('g3')),
        lessThan(topOf(tester, configRow('g1'))),
      );
      expect(
        topOf(tester, configRow('g1')),
        lessThan(topOf(tester, configRow('g2'))),
      );
      expect(repository.saveConfigCalls, 0);
      expect(find.text('有未保存的修改'), findsOneWidget);
    });

    testWidgets('把手支持键盘与辅助技术的等价重排', (WidgetTester tester) async {
      final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
        ongoing: <AdminGoal>[fakeGoal('g1'), fakeGoal('g2')],
        configIds: <String>['g1', 'g2'],
      );
      await pumpGoalPage(tester, repository: repository);

      // 用 Focus.of 取把手内部控件的「有效焦点节点」：Focus 组件的 focusNode
      // 字段可为空（由组件内部自建），不能作为测试入口。
      final Finder handleInner = find.descendant(
        of: handleOf('g2'),
        matching: find.byType(PaperIcon),
      );
      Focus.of(tester.element(handleInner)).requestFocus();
      await tester.pumpAndSettle();

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pumpAndSettle();

      expect(
        topOf(tester, configRow('g2')),
        lessThan(topOf(tester, configRow('g1'))),
      );
    });

    testWidgets('圆形叉号只把目标移出配置：仍在目标池、不归档、不立即保存', (WidgetTester tester) async {
      final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
        ongoing: <AdminGoal>[
          fakeGoal('g1', text: '第一目标'),
          fakeGoal('g2', text: '第二目标'),
        ],
        configIds: <String>['g1', 'g2'],
      );
      await pumpGoalPage(tester, repository: repository);

      await tester.tap(removeOf('g1'));
      await tester.pumpAndSettle();

      expect(configRow('g1'), findsNothing);
      expect(configRow('g2'), findsOneWidget);
      expect(poolRow('g1'), findsOneWidget);
      expect(repository.archiveCalls, 0);
      expect(repository.saveConfigCalls, 0);
      expect(find.textContaining('已选 1/10'), findsOneWidget);
      expect(find.text('有未保存的修改'), findsOneWidget);
    });

    testWidgets('保存成功后草稿与服务端一致，可继续操作', (WidgetTester tester) async {
      final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
        ongoing: <AdminGoal>[fakeGoal('g1'), fakeGoal('g2')],
        configIds: <String>['g1', 'g2'],
      );
      await pumpGoalPage(tester, repository: repository);

      await tester.tap(removeOf('g1'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('保存配置'));
      await tester.pumpAndSettle();

      expect(repository.lastSavedConfigIds, <String>['g2']);
      expect(find.text('有未保存的修改'), findsNothing);
      expect(
        tester
            .widget<PaperButton>(find.widgetWithText(PaperButton, '保存配置'))
            .onPressed,
        isNull,
      );
      expect(configRow('g1'), findsNothing);
    });

    testWidgets('保存失败保留修改并明确提示未保存', (WidgetTester tester) async {
      final FakeAdminGoalRepository repository =
          FakeAdminGoalRepository(
              ongoing: <AdminGoal>[fakeGoal('g1'), fakeGoal('g2')],
              configIds: <String>['g1', 'g2'],
            )
            ..saveFailure = const BackendUnavailableException(
              BackendUnavailableException.writeMessage,
            );
      await pumpGoalPage(tester, repository: repository);

      await tester.tap(removeOf('g1'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('保存配置'));
      await tester.pumpAndSettle();

      expect(find.textContaining('保存失败'), findsOneWidget);
      expect(find.textContaining('你的修改仍未保存'), findsOneWidget);
      expect(configRow('g2'), findsOneWidget);
      expect(configRow('g1'), findsNothing);
      expect(find.text('有未保存的修改'), findsOneWidget);
    });

    testWidgets('版本冲突后重新读取配置，草稿保留并可再次保存', (WidgetTester tester) async {
      final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
        ongoing: <AdminGoal>[fakeGoal('g1'), fakeGoal('g2'), fakeGoal('g3')],
        configIds: <String>['g1', 'g2'],
      );
      await pumpGoalPage(tester, repository: repository);

      await tester.tap(removeOf('g1'));
      await tester.pumpAndSettle();
      repository.saveFailure = const GoalFailure(
        GoalFailureKind.conflict,
        '配置已在别处更新',
      );

      await tester.tap(find.text('保存配置'));
      await tester.pumpAndSettle();

      expect(find.textContaining('保存失败'), findsOneWidget);
      expect(find.text('重新读取配置'), findsOneWidget);
      expect(find.text('有未保存的修改'), findsOneWidget);
      expect(configRow('g2'), findsOneWidget);

      // 另一位管理员已更新服务端配置；刷新取得新版本，页面保留本地草稿。
      repository.saveFailure = null;
      repository.setServerConfig(<String>['g2', 'g3']);
      await tester.tap(find.text('重新读取配置'));
      await tester.pumpAndSettle();

      expect(find.text('重新读取配置'), findsNothing);
      expect(find.text('有未保存的修改'), findsOneWidget);
      expect(configRow('g2'), findsOneWidget);
      expect(configRow('g3'), findsNothing);

      await tester.tap(find.text('保存配置'));
      await tester.pumpAndSettle();

      expect(repository.lastSavedConfigIds, <String>['g2']);
      expect(find.text('有未保存的修改'), findsNothing);
      expect(find.textContaining('保存失败'), findsNothing);
    });

    testWidgets('撤销修改回到已保存顺序', (WidgetTester tester) async {
      final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
        ongoing: <AdminGoal>[fakeGoal('g1'), fakeGoal('g2')],
        configIds: <String>['g1', 'g2'],
      );
      await pumpGoalPage(tester, repository: repository);

      await tester.tap(removeOf('g1'));
      await tester.pumpAndSettle();
      expect(find.text('有未保存的修改'), findsOneWidget);

      await tester.tap(find.text('撤销修改'));
      await tester.pumpAndSettle();

      expect(configRow('g1'), findsOneWidget);
      expect(find.text('有未保存的修改'), findsNothing);
    });
  });

  group('选取与十条上限', () {
    testWidgets('选择器列出进行中目标，确认后写入草稿', (WidgetTester tester) async {
      final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
        ongoing: <AdminGoal>[
          fakeGoal('g1', text: '目标甲'),
          fakeGoal('g2', text: '目标乙'),
          fakeGoal('g3', text: '目标丙'),
        ],
        configIds: <String>['g1'],
      );
      await pumpGoalPage(tester, repository: repository);

      await tester.tap(find.text('选择目标…'));
      await tester.pumpAndSettle();
      expect(find.byType(GoalPickerDialog), findsOneWidget);

      final Finder dialog = find.byType(GoalPickerDialog);
      await tester.tap(
        find.descendant(of: dialog, matching: find.byType(Checkbox)).at(1),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('确认选择'));
      await tester.pumpAndSettle();

      expect(find.byType(GoalPickerDialog), findsNothing);
      expect(configRow('g1'), findsOneWidget);
      expect(configRow('g2'), findsOneWidget);
      expect(configRow('g3'), findsNothing);
      expect(repository.saveConfigCalls, 0);
    });

    testWidgets('候选超过一页时选择器读取余下分页，已选目标不被静默丢弃', (WidgetTester tester) async {
      final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
        ongoing: List<AdminGoal>.generate(
          25,
          (int i) => fakeGoal('g${i + 1}', text: '分页候选 ${i + 1}'),
        ),
        configIds: <String>['g25'],
      );
      await pumpGoalPage(tester, repository: repository);

      // 首屏只加载 20 条，但第 25 条已经在展示配置中。
      expect(repository.ongoingOffsets, <int>[0]);
      expect(configRow('g25'), findsOneWidget);

      await tester.tap(find.text('选择目标…'));
      await tester.pumpAndSettle();

      // 打开选择器前补齐余下分页；第 25 条仍是已选状态。
      expect(repository.ongoingOffsets, <int>[0, 20]);

      final Finder dialog = find.byType(GoalPickerDialog);
      expect(
        find.descendant(of: dialog, matching: find.textContaining('已选 1/10')),
        findsOneWidget,
      );
      await tester.dragUntilVisible(
        find.descendant(of: dialog, matching: find.text('分页候选 25')),
        find.descendant(of: dialog, matching: find.byType(Scrollable)).first,
        const Offset(0, -160),
      );
      await tester.pumpAndSettle();

      // 再加选相邻的一条，确保保存真正发生；后页已选的 g25 必须仍在名单里。
      final Finder field24 = find.ancestor(
        of: find.descendant(of: dialog, matching: find.text('分页候选 24')),
        matching: find.byType(PaperCheckboxField),
      );
      await tester.ensureVisible(field24);
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(of: field24, matching: find.byType(Checkbox)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('确认选择'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('保存配置'));
      await tester.pumpAndSettle();

      expect(repository.lastSavedConfigIds, <String>['g25', 'g24']);
      expect(configRow('g25'), findsOneWidget);
      expect(configRow('g24'), findsOneWidget);
    });

    testWidgets('尝试选择第十一条时不被接受并给出上限说明', (WidgetTester tester) async {
      final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
        ongoing: List<AdminGoal>.generate(
          11,
          (int i) => fakeGoal('g${i + 1}', text: '候选 ${i + 1}'),
        ),
        configIds: List<String>.generate(10, (int i) => 'g${i + 1}'),
      );
      await pumpGoalPage(tester, repository: repository);

      await tester.tap(find.text('选择目标…'));
      await tester.pumpAndSettle();

      final Finder dialog = find.byType(GoalPickerDialog);
      expect(
        find.descendant(of: dialog, matching: find.textContaining('10/10')),
        findsOneWidget,
      );

      // 第十一条在对话框列表可视范围之外，先滚动到它再尝试勾选。
      // 注意：目标池列在对话框后面也渲染同名文本，查找与滚动都必须限定在对话框内。
      final Finder dialogScroll = find
          .descendant(of: dialog, matching: find.byType(Scrollable))
          .first;
      await tester.dragUntilVisible(
        find.descendant(of: dialog, matching: find.text('候选 11')),
        dialogScroll,
        const Offset(0, -120),
      );
      await tester.pumpAndSettle();

      final Finder field11 = find.ancestor(
        of: find.descendant(of: dialog, matching: find.text('候选 11')),
        matching: find.byType(PaperCheckboxField),
      );
      expect(field11, findsOneWidget);
      await tester.tap(
        find.descendant(of: field11, matching: find.byType(Checkbox)),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('最多 10 条'), findsOneWidget);
      await tester.tap(find.text('确认选择'));
      await tester.pumpAndSettle();

      // 名单仍是十条，没有被第十一条替换或扩展。
      expect(find.textContaining('已选 10/10'), findsOneWidget);
    });

    testWidgets('目标池行的加入按钮把目标追加进草稿，已在名单中时不再重复', (WidgetTester tester) async {
      final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
        ongoing: <AdminGoal>[fakeGoal('g1'), fakeGoal('g2')],
        configIds: <String>['g1'],
      );
      await pumpGoalPage(tester, repository: repository);

      await tester.tap(find.byKey(const ValueKey<String>('goal-pool-add-g2')));
      await tester.pumpAndSettle();

      expect(configRow('g2'), findsOneWidget);
      expect(find.textContaining('已选 2/10'), findsOneWidget);

      await tester.tap(find.text('保存配置'));
      await tester.pumpAndSettle();
      expect(repository.lastSavedConfigIds, <String>['g1', 'g2']);
    });
  });

  group('目标新建、编辑与归档', () {
    testWidgets('新建目标：空白被本地拒绝，填写成功后出现在目标池', (WidgetTester tester) async {
      final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
        ongoing: <AdminGoal>[fakeGoal('g1', text: '原有目标')],
      );
      await pumpGoalPage(tester, repository: repository);

      await tester.tap(find.text('新建目标'));
      await tester.pumpAndSettle();
      expect(find.byType(GoalEditDialog), findsOneWidget);

      await tester.tap(find.text('创建'));
      await tester.pumpAndSettle();
      expect(find.text('请输入目标原文'), findsOneWidget);
      expect(repository.createCalls, 0);

      await tester.enterText(find.byType(TextFormField), '  新的目标原文  ');
      await tester.tap(find.text('创建'));
      await tester.pumpAndSettle();

      expect(find.byType(GoalEditDialog), findsNothing);
      expect(repository.lastCreatedText, '新的目标原文');
      expect(find.text('新的目标原文'), findsWidgets);
    });

    testWidgets('新建失败时对话框保留输入并显示失败文字', (WidgetTester tester) async {
      final FakeAdminGoalRepository repository =
          FakeAdminGoalRepository(ongoing: <AdminGoal>[fakeGoal('g1')])
            ..createFailure = const BackendUnavailableException(
              BackendUnavailableException.writeMessage,
            );
      await pumpGoalPage(tester, repository: repository);

      await tester.tap(find.text('新建目标'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField), '未保存的新目标');
      await tester.tap(find.text('创建'));
      await tester.pumpAndSettle();

      expect(find.byType(GoalEditDialog), findsOneWidget);
      expect(
        find.textContaining(BackendUnavailableException.writeMessage),
        findsWidgets,
      );
      expect(find.text('未保存的新目标'), findsOneWidget);
      expect(poolRow('g1'), findsOneWidget);
    });

    testWidgets('新建成功但列表重读失败：不谎称没保存，保留已确认目标', (WidgetTester tester) async {
      final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
        ongoing: <AdminGoal>[fakeGoal('g1', text: '原有目标')],
      );
      await pumpGoalPage(tester, repository: repository);
      repository.ongoingFailure = const GoalFailure(
        GoalFailureKind.network,
        '列表暂时不可用',
      );

      await tester.tap(find.text('新建目标'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField), '已保存但重读失败');
      await tester.tap(find.text('创建'));
      await tester.pumpAndSettle();

      expect(find.byType(GoalEditDialog), findsNothing);
      expect(find.text('已保存但重读失败'), findsOneWidget);
      expect(find.textContaining('修改已保存，但列表暂时无法刷新'), findsOneWidget);
      expect(find.textContaining('创建未能完成'), findsNothing);
    });

    testWidgets('编辑目标原文使用既有原文预填，保存后行内更新', (WidgetTester tester) async {
      final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
        ongoing: <AdminGoal>[fakeGoal('g1', text: '修改前的原文')],
      );
      await pumpGoalPage(tester, repository: repository);

      await tester.tap(find.byKey(const ValueKey<String>('goal-pool-edit-g1')));
      await tester.pumpAndSettle();
      expect(find.byType(GoalEditDialog), findsOneWidget);
      expect(find.text('修改前的原文'), findsWidgets);

      await tester.enterText(find.byType(TextFormField), '修改后的原文');
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();

      expect(repository.lastUpdatedGoalId, 'g1');
      expect(repository.lastUpdatedText, '修改后的原文');
      expect(find.text('修改后的原文'), findsOneWidget);
      expect(find.text('修改前的原文'), findsNothing);
    });

    testWidgets('编辑失败保留原内容与失败文字', (WidgetTester tester) async {
      final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
        ongoing: <AdminGoal>[fakeGoal('g1', text: '修改前的原文')],
      )..updateFailure = const GoalFailure(GoalFailureKind.validation, '原文不合法');
      await pumpGoalPage(tester, repository: repository);

      await tester.tap(find.byKey(const ValueKey<String>('goal-pool-edit-g1')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField), '修改后的原文');
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();

      expect(find.byType(GoalEditDialog), findsOneWidget);
      expect(find.text('原文不合法'), findsOneWidget);
      expect(find.text('修改后的原文'), findsOneWidget);
    });

    testWidgets('归档：确认后目标离开目标池并与展示配置一致生效', (WidgetTester tester) async {
      final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
        ongoing: <AdminGoal>[
          fakeGoal('g1', text: '待归档目标'),
          fakeGoal('g2', text: '保留目标'),
        ],
        configIds: <String>['g1', 'g2'],
      );
      await pumpGoalPage(tester, repository: repository);

      await tester.tap(
        find.byKey(const ValueKey<String>('goal-pool-archive-g1')),
      );
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);

      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.widgetWithText(PaperButton, '归档'),
        ),
      );
      await tester.pumpAndSettle();

      expect(repository.archiveCalls, 1);
      expect(repository.lastArchivedGoalId, 'g1');
      expect(repository.lastArchiveConfigIds, <String>['g2']);
      expect(poolRow('g1'), findsNothing);
      expect(poolRow('g2'), findsOneWidget);
      expect(configRow('g1'), findsNothing);
      expect(configRow('g2'), findsOneWidget);
    });

    testWidgets('归档时未保存草稿不被丢弃，只移除被归档目标', (WidgetTester tester) async {
      final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
        ongoing: <AdminGoal>[
          fakeGoal('g1', text: '待归档目标'),
          fakeGoal('g2', text: '配置第二'),
          fakeGoal('g3', text: '配置第三'),
        ],
        configIds: <String>['g1', 'g2', 'g3'],
      );
      await pumpGoalPage(tester, repository: repository);

      // 未保存草稿：移出 g2，留下 g1、g3。
      await tester.tap(removeOf('g2'));
      await tester.pumpAndSettle();
      expect(find.text('有未保存的修改'), findsOneWidget);

      await tester.tap(
        find.byKey(const ValueKey<String>('goal-pool-archive-g1')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.widgetWithText(PaperButton, '归档'),
        ),
      );
      await tester.pumpAndSettle();

      expect(poolRow('g1'), findsNothing);
      expect(configRow('g1'), findsNothing);
      // 未被归档的草稿顺序仍在，且没有被服务端权威配置 g2、g3 覆盖。
      expect(configRow('g3'), findsOneWidget);
      expect(configRow('g2'), findsNothing);
      expect(find.text('有未保存的修改'), findsOneWidget);

      await tester.tap(find.text('保存配置'));
      await tester.pumpAndSettle();
      expect(repository.lastSavedConfigIds, <String>['g3']);
    });

    testWidgets('归档取消时不发起任何写入', (WidgetTester tester) async {
      final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
        ongoing: <AdminGoal>[fakeGoal('g1', text: '待归档目标')],
      );
      await pumpGoalPage(tester, repository: repository);

      await tester.tap(
        find.byKey(const ValueKey<String>('goal-pool-archive-g1')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.widgetWithText(PaperButton, '取消'),
        ),
      );
      await tester.pumpAndSettle();

      expect(repository.archiveCalls, 0);
      expect(poolRow('g1'), findsOneWidget);
    });

    testWidgets('归档失败如实反馈且目标与配置都不变', (WidgetTester tester) async {
      final FakeAdminGoalRepository repository =
          FakeAdminGoalRepository(
              ongoing: <AdminGoal>[fakeGoal('g1', text: '待归档目标')],
              configIds: <String>['g1'],
            )
            ..archiveFailure = const GoalFailure(
              GoalFailureKind.conflict,
              '归档与展示配置的并发提交冲突',
            );
      await pumpGoalPage(tester, repository: repository);

      await tester.tap(
        find.byKey(const ValueKey<String>('goal-pool-archive-g1')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.widgetWithText(PaperButton, '归档'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('归档失败'), findsOneWidget);
      expect(find.textContaining('目标与展示配置均未改变'), findsOneWidget);
      expect(poolRow('g1'), findsOneWidget);
      expect(configRow('g1'), findsOneWidget);
    });
  });

  group('权限裁剪', () {
    testWidgets('部门老总只读：没有增改入口，也没有拖动把手与叉号', (WidgetTester tester) async {
      final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
        access: const AdminGoalAccess(
          role: AdminGoalRole.departmentHead,
          canView: true,
          canEdit: true, // 即便上游误报放行，页面也不呈现写入口
        ),
        ongoing: <AdminGoal>[fakeGoal('g1', text: '老总可见目标')],
        configIds: <String>['g1'],
      );
      await pumpGoalPage(tester, repository: repository);

      expect(find.text('新建目标'), findsNothing);
      expect(find.text('归档'), findsNothing);
      expect(
        find.byKey(const ValueKey<String>('goal-pool-edit-g1')),
        findsNothing,
      );
      expect(find.text('选择目标…'), findsNothing);
      expect(find.text('保存配置'), findsNothing);
      expect(find.text('撤销修改'), findsNothing);
      expect(find.byType(GoalDragHandle), findsNothing);
      expect(find.byType(GoalRemoveButton), findsNothing);

      // 只读不靠常驻解释文字：字段、列表与动作的有无即可说明权限。
      expect(find.textContaining('仅可查看'), findsNothing);
      expect(find.textContaining('暂时无法确认修改权限'), findsNothing);

      // 只读不减少可见数据。
      expect(poolRow('g1'), findsOneWidget);
      expect(configRow('g1'), findsOneWidget);
      expect(find.text('老总可见目标'), findsWidgets);
    });

    testWidgets('管理员可见全部写入入口', (WidgetTester tester) async {
      final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
        ongoing: <AdminGoal>[fakeGoal('g1')],
        configIds: <String>['g1'],
      );
      await pumpGoalPage(tester, repository: repository);

      expect(find.text('新建目标'), findsOneWidget);
      expect(find.text('归档'), findsOneWidget);
      expect(find.text('选择目标…'), findsOneWidget);
      expect(find.text('保存配置'), findsOneWidget);
      expect(find.byType(GoalDragHandle), findsOneWidget);
      expect(find.byType(GoalRemoveButton), findsOneWidget);
    });

    testWidgets('无查看权限时两栏各自呈现权限态，且不请求数据', (WidgetTester tester) async {
      final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
        access: const AdminGoalAccess(
          role: AdminGoalRole.employee,
          canView: false,
          canEdit: false,
        ),
        ongoing: <AdminGoal>[fakeGoal('g1')],
      );
      await pumpGoalPage(tester, repository: repository);

      expect(find.text('没有查看目标的权限'), findsNWidgets(2));
      expect(find.text('新建目标'), findsNothing);
      expect(poolRow('g1'), findsNothing);
      expect(repository.ongoingCalls, 0);
      expect(repository.configReadCalls, 0);
    });

    testWidgets('未接入数据源：两栏各自报失败并给重试，不显示任何目标', (WidgetTester tester) async {
      await pumpGoalPage(
        tester,
        repository: const UnavailableAdminGoalRepository(),
      );

      expect(find.text('目标池读取失败'), findsOneWidget);
      expect(find.text('展示配置读取失败'), findsOneWidget);
      expect(
        find.textContaining(BackendUnavailableException.readMessage),
        findsWidgets,
      );
      expect(find.text('重新读取'), findsNWidgets(2));
      expect(find.text('新建目标'), findsNothing);
      expect(find.text('保存配置'), findsNothing);
      expect(find.textContaining('仅可查看'), findsNothing);
      expect(find.textContaining('暂时无法确认修改权限'), findsNothing);
    });

    testWidgets('重试会真实重新读取目标池', (WidgetTester tester) async {
      final FakeAdminGoalRepository repository =
          FakeAdminGoalRepository(
              ongoing: <AdminGoal>[fakeGoal('g1', text: '恢复后的目标')],
            )
            ..ongoingFailure = const GoalFailure(
              GoalFailureKind.unexpected,
              '网络不可用',
            );
      await pumpGoalPage(tester, repository: repository);

      expect(find.text('目标池读取失败'), findsOneWidget);
      expect(find.text('网络不可用'), findsOneWidget);
      final int calls = repository.ongoingCalls;

      repository.ongoingFailure = null;
      await tester.tap(
        find.descendant(
          of: find.byKey(poolColumnKey),
          matching: find.widgetWithText(PaperButton, '重新读取'),
        ),
      );
      await tester.pumpAndSettle();

      expect(repository.ongoingCalls, calls + 1);
      expect(poolRow('g1'), findsOneWidget);
      expect(find.text('恢复后的目标'), findsOneWidget);
    });
  });

  group('归档入口与长文本阅读', () {
    testWidgets('页面上有进入独立归档目标页的入口', (WidgetTester tester) async {
      bool opened = false;
      final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
        ongoing: <AdminGoal>[fakeGoal('g1')],
      );
      await pumpGoalPage(
        tester,
        repository: repository,
        onOpenArchive: () => opened = true,
      );

      await tester.tap(find.text('查看归档目标'));
      await tester.pumpAndSettle();

      expect(opened, isTrue);
    });

    testWidgets('目标池长原文在键盘焦点到达时可读全文，Escape 关闭浮层', (WidgetTester tester) async {
      final String longText = '这是一条很长的目标原文，需要在列宽之外也能完整读到。' * 8;
      final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
        ongoing: <AdminGoal>[fakeGoal('g1', text: longText)],
      );
      await pumpGoalPage(tester, repository: repository);

      final Finder cell = find.byKey(
        const ValueKey<String>('goal-pool-text-g1'),
      );
      expect(find.byType(AdminOverflowText), findsWidgets);
      expect(find.byKey(AdminFullTextOverlay.overlayKey), findsNothing);

      // 锚点文本位于 AdminOverflowText 的焦点节点内；Focus.of 解析有效节点，
      // 不依赖 Focus 组件的可空 focusNode 字段。
      final Finder anchor = find.descendant(
        of: cell,
        matching: find.byKey(AdminOverflowText.anchorTextKey),
      );
      Focus.of(tester.element(anchor)).requestFocus();
      await tester.pumpAndSettle();

      // 复用外壳的统一浮层，而不是页内自造的阅读层。
      expect(find.byKey(AdminFullTextOverlay.overlayKey), findsOneWidget);
      expect(find.text(longText), findsNWidgets(2));

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();

      expect(find.byKey(AdminFullTextOverlay.overlayKey), findsNothing);
      expect(find.text(longText), findsOneWidget);
    });

    testWidgets('鼠标悬停同样能读到完整原文，移开后浮层消失', (WidgetTester tester) async {
      final String longText = '另一条很长的目标原文，鼠标悬停即可读到完整内容。' * 8;
      final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
        ongoing: <AdminGoal>[fakeGoal('g1', text: longText)],
      );
      await pumpGoalPage(tester, repository: repository);

      final Finder cell = find.byKey(
        const ValueKey<String>('goal-pool-text-g1'),
      );
      final TestGesture mouse = await tester.createGesture(
        kind: PointerDeviceKind.mouse,
      );
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);

      await mouse.moveTo(tester.getCenter(cell));
      await tester.pumpAndSettle();
      expect(find.byKey(AdminFullTextOverlay.overlayKey), findsOneWidget);

      await mouse.moveTo(const Offset(2, 2));
      await tester.pumpAndSettle();
      expect(find.byKey(AdminFullTextOverlay.overlayKey), findsNothing);
    });

    testWidgets('列宽放得下的短文本不出现任何浮层', (WidgetTester tester) async {
      final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
        ongoing: <AdminGoal>[fakeGoal('g1', text: '短目标')],
      );
      await pumpGoalPage(tester, repository: repository);

      final Finder cell = find.byKey(
        const ValueKey<String>('goal-pool-text-g1'),
      );
      final TestGesture mouse = await tester.createGesture(
        kind: PointerDeviceKind.mouse,
      );
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);

      await mouse.moveTo(tester.getCenter(cell));
      await tester.pumpAndSettle();

      expect(find.byKey(AdminFullTextOverlay.overlayKey), findsNothing);
      expect(find.text('短目标'), findsOneWidget);
    });
  });
}
