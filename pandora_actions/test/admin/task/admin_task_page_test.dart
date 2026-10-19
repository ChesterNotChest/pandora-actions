import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/task/admin_task_widgets.dart';
import 'package:pandora_actions/admin/features/task/task_models.dart';
import 'package:pandora_actions/admin/pages/admin_task_page.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import 'test_support.dart';

/// 用真实的两端布局上下文承载页面（管理端外壳负责左侧导航，本页只提供工作区内容）。
Future<void> pumpTaskPage(
  WidgetTester tester, {
  required FakeAdminTaskRepository repository,
  TaskActor? actor,
  ThemeData? theme,
  double textScale = 1,
}) async {
  useDesktopWorkspace(tester);
  await tester.pumpWidget(
    MaterialApp(
      theme: theme ?? AppTheme.light(),
      home: Builder(
        builder: (BuildContext context) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: Scaffold(
            body: AdminTaskPage(repository: repository, actor: actor),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Finder rowOf(String taskId) => find.byKey(ValueKey<String>('task-row-$taskId'));

Finder buttonIn(Finder parent, String label) => find.descendant(
  of: parent,
  matching: find.widgetWithText(PaperButton, label),
);

void main() {
  testWidgets('默认可 const 构造：未连接后端时显式失败，不显示假任务', (WidgetTester tester) async {
    const AdminTaskPage page = AdminTaskPage();
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: page)));
    await tester.pumpAndSettle();

    expect(find.text('任务数据暂不可用'), findsOneWidget);
    expect(find.textContaining('任务服务暂不可用'), findsWidgets);
    expect(find.byType(AdminTaskRow), findsNothing);
    // 未接入身份：写操作全部停用（按钮不接受操作）。
    final PaperButton createButton = tester.widget<PaperButton>(
      find.widgetWithText(PaperButton, '新建任务').first,
    );
    expect(createButton.onPressed, isNull);
  });

  testWidgets('任务页不再提供公司十大任务配置入口，任务管理仍可用', (WidgetTester tester) async {
    final FakeAdminTaskRepository repository = FakeAdminTaskRepository(
      actor: adminActor,
      tasks: <TaskView>[sampleTask(id: 'a', name: '甲任务')],
    );
    await pumpTaskPage(tester, repository: repository, actor: adminActor);

    // 配置入口彻底退役：没有分区 chip、配置面板、保存或预览。
    expect(find.text('公司十大任务'), findsNothing);
    expect(find.text('已入选名单（顺序 = 主页展示顺序）'), findsNothing);
    expect(find.text('主页展示预览'), findsNothing);
    expect(find.widgetWithText(AdminFilterChip, '任务管理'), findsNothing);

    // 任务管理本身不被缩减：列表、状态筛选与新建仍在。
    expect(rowOf('a'), findsOneWidget);
    expect(find.widgetWithText(AdminFilterChip, '全部'), findsOneWidget);
    expect(find.widgetWithText(PaperButton, '新建任务'), findsOneWidget);
    expect(repository.calls, contains('list'));
    expect(
      repository.calls.any(
        (String call) =>
            call == 'config' || call == 'saveConfig' || call == 'candidates',
      ),
      isFalse,
    );
  });

  testWidgets('列表呈现真实状态、来源与统一日期格式', (WidgetTester tester) async {
    final FakeAdminTaskRepository repository = FakeAdminTaskRepository(
      actor: adminActor,
      tasks: <TaskView>[
        sampleTask(
          id: 'a',
          name: '完成季度复盘',
          creatorId: 'u-staff',
          creatorName: '袁员工',
          creatorPosition: TaskPosition.staff,
          status: TaskStatus.ongoing,
          endAt: DateTime(2026, 9, 10),
        ),
        sampleTask(
          id: 'b',
          name: '整理客户名单',
          creatorId: 'u-admin',
          creatorName: '安管理',
          creatorPosition: TaskPosition.admin,
          status: TaskStatus.closed,
          endAt: DateTime(2026, 9, 2),
          completedAt: DateTime(2026, 9, 3),
        ),
      ],
    );
    await pumpTaskPage(tester, repository: repository, actor: adminActor);

    expect(rowOf('a'), findsOneWidget);
    expect(rowOf('b'), findsOneWidget);
    // 进行中先于已关闭。
    expect(
      tester.getTopLeft(rowOf('a')).dy,
      lessThan(tester.getTopLeft(rowOf('b')).dy),
    );
    expect(
      find.descendant(of: rowOf('a'), matching: find.text('进行中')),
      findsOneWidget,
    );
    // 他人创建 → 对当前用户是公司任务。
    expect(
      find.descendant(
        of: rowOf('a'),
        matching: find.textContaining('公司 · 创建者 袁员工'),
      ),
      findsOneWidget,
    );
    // 本人创建 → 个人任务。
    expect(
      find.descendant(
        of: rowOf('b'),
        matching: find.textContaining('个人 · 创建者 安管理'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: rowOf('a'),
        matching: find.textContaining('截止 2026.09.10 周四'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: rowOf('b'),
        matching: find.textContaining('完成 2026.09.03 周四'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('搜索提示只写名称与详情，查询按服务端条件过滤且不搜创建者', (WidgetTester tester) async {
    final FakeAdminTaskRepository repository = FakeAdminTaskRepository(
      actor: adminActor,
      tasks: <TaskView>[
        sampleTask(
          id: 'name',
          name: '季度复盘',
          creatorName: '张三',
          status: TaskStatus.ongoing,
        ),
        sampleTask(
          id: 'detail',
          name: '整理客户名单',
          detail: '补充复盘要点',
          creatorName: '李四',
          status: TaskStatus.ongoing,
        ),
        sampleTask(
          id: 'creator',
          name: '无关任务',
          detail: '普通详情',
          creatorName: '复盘负责人',
          status: TaskStatus.ongoing,
        ),
      ],
    );
    await pumpTaskPage(tester, repository: repository, actor: adminActor);

    expect(find.text('任务名称 / 详情'), findsOneWidget);
    expect(find.text('任务名称 / 详情 / 创建者'), findsNothing);

    await tester.enterText(find.byKey(const Key('task-keyword')), '复盘');
    await tapVisible(tester, find.widgetWithText(PaperButton, '查询'));
    await pumpFrames(tester);

    expect(rowOf('name'), findsOneWidget);
    expect(rowOf('detail'), findsOneWidget);
    expect(rowOf('creator'), findsNothing);
    expect(repository.lastQuery?.normalizedKeyword, '复盘');
    expect(repository.lastQuery?.status, TaskStatusFilter.all);
  });

  testWidgets('已关闭任务行不提供编辑入口，保留详情与逻辑删除', (WidgetTester tester) async {
    final FakeAdminTaskRepository repository = FakeAdminTaskRepository(
      actor: adminActor,
      tasks: <TaskView>[
        sampleTask(
          id: 'closed',
          name: '已关闭任务',
          creatorId: 'u-admin',
          creatorName: '安管理',
          creatorPosition: TaskPosition.admin,
          status: TaskStatus.closed,
          completedAt: DateTime(2026, 9, 3),
        ),
      ],
    );
    await pumpTaskPage(tester, repository: repository, actor: adminActor);

    expect(
      find.descendant(of: rowOf('closed'), matching: find.text('编辑')),
      findsNothing,
    );
    expect(
      find.descendant(of: rowOf('closed'), matching: find.text('详情')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: rowOf('closed'), matching: find.text('删除')),
      findsOneWidget,
    );
  });

  testWidgets('状态筛选先过滤再呈现，切回全部恢复', (WidgetTester tester) async {
    final FakeAdminTaskRepository repository = FakeAdminTaskRepository(
      actor: adminActor,
      tasks: <TaskView>[
        sampleTask(id: 'a', name: '进行中的任务', status: TaskStatus.ongoing),
        sampleTask(id: 'b', name: '待审核的任务', status: TaskStatus.pendingReview),
      ],
    );
    await pumpTaskPage(tester, repository: repository, actor: adminActor);
    expect(rowOf('a'), findsOneWidget);
    expect(rowOf('b'), findsOneWidget);

    await tester.tap(find.widgetWithText(AdminFilterChip, '待审核'));
    await tester.pumpAndSettle();

    expect(rowOf('b'), findsOneWidget);
    expect(rowOf('a'), findsNothing);
    expect(repository.calls.any((String c) => c.startsWith('list')), isTrue);

    await tester.tap(find.widgetWithText(AdminFilterChip, '全部'));
    await tester.pumpAndSettle();
    expect(rowOf('a'), findsOneWidget);
    expect(rowOf('b'), findsOneWidget);
  });

  testWidgets('新建任务：校验失败不提交，填写后创建成功并显示真实状态', (WidgetTester tester) async {
    // 管理端只对管理员/创始人/部门老总/团队长开放：用队长身份（有准入且默认需审核）。
    final FakeAdminTaskRepository repository = FakeAdminTaskRepository(
      actor: leadActor,
    );
    await pumpTaskPage(tester, repository: repository, actor: leadActor);

    await tapVisible(tester, find.widgetWithText(PaperButton, '新建任务').first);
    await pumpFrames(tester);
    expect(find.text('新建任务'), findsWidgets);

    // 名称为空 → 校验失败，未触达 repository。
    await tapVisible(tester, find.widgetWithText(PaperButton, '创建任务'));
    await pumpFrames(tester);
    // 字段级错误定位 + 表单级摘要，两处都说明同一原因。
    expect(find.text('任务名称不能为空。'), findsOneWidget);
    expect(find.textContaining('请先修正'), findsOneWidget);
    expect(repository.calls.contains('create'), isFalse);

    await tester.enterText(
      find.widgetWithText(PaperTextField, '任务名称（必填）'),
      '整理客户名单',
    );
    await tester.pump();
    await tester.enterText(
      find.widgetWithText(PaperTextField, '任务详情'),
      '按区域整理并标注负责人',
    );
    await tester.pump();
    await tapVisible(tester, find.widgetWithText(PaperButton, '创建任务'));
    await pumpFrames(tester);

    expect(repository.calls.contains('create'), isTrue);
    expect(find.textContaining('当前状态：待审核'), findsOneWidget);
    expect(find.text('整理客户名单'), findsOneWidget);
  });

  testWidgets('编辑已通过任务并改动关键内容：确认后按重新判定提交', (WidgetTester tester) async {
    final FakeAdminTaskRepository repository = FakeAdminTaskRepository(
      actor: adminActor,
      tasks: <TaskView>[sampleTask(id: 'a', name: '原名', creatorId: 'u-staff')],
    );
    repository.updateReturnsStatusChange = true;
    repository.updateStatusOverride = TaskStatus.pendingReview;
    await pumpTaskPage(tester, repository: repository, actor: adminActor);

    await tapVisible(tester, buttonIn(rowOf('a'), '编辑'));
    await pumpFrames(tester);
    expect(find.text('编辑任务'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(PaperTextField, '任务名称（必填）'),
      '改过的名字',
    );
    // 输入后先推一帧：动作名称随草稿变化重建，否则找到的还是旧标签。
    await tester.pump();
    expect(find.widgetWithText(PaperButton, '提交变更并重新审核'), findsOneWidget);
    await tapVisible(tester, find.widgetWithText(PaperButton, '提交变更并重新审核'));
    await pumpFrames(tester);

    // 状态可能变化 → 必须先确认。
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.textContaining('重新审核'), findsWidgets);
    await tapVisible(
      tester,
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(PaperButton, '提交变更并重新审核'),
      ),
    );
    await pumpFrames(tester);

    expect(repository.calls.contains('update'), isTrue);
    expect(repository.calls.contains('resubmit'), isFalse);
    expect(find.textContaining('当前状态：待审核'), findsOneWidget);
    expect(
      find.descendant(of: rowOf('a'), matching: find.text('待审核')),
      findsOneWidget,
    );
  });

  testWidgets('编辑待审核任务：一般编辑不改写状态，且不需要重审确认', (WidgetTester tester) async {
    final FakeAdminTaskRepository repository = FakeAdminTaskRepository(
      actor: adminActor,
      tasks: <TaskView>[
        sampleTask(id: 'a', name: '待审任务', status: TaskStatus.pendingReview),
      ],
    );
    await pumpTaskPage(tester, repository: repository, actor: adminActor);

    await tapVisible(tester, buttonIn(rowOf('a'), '编辑'));
    await pumpFrames(tester);

    await tester.enterText(
      find.widgetWithText(PaperTextField, '任务名称（必填）'),
      '补充说明后的名称',
    );
    await tester.pump();
    await tapVisible(tester, find.widgetWithText(PaperButton, '保存修改'));
    await pumpFrames(tester);

    expect(find.byType(AlertDialog), findsNothing);
    expect(repository.calls.contains('update'), isTrue);
    expect(repository.calls.contains('resubmit'), isFalse);
    expect(
      find.descendant(of: rowOf('a'), matching: find.text('待审核')),
      findsOneWidget,
    );
  });

  testWidgets('删除任务：确认后从列表移除', (WidgetTester tester) async {
    final FakeAdminTaskRepository repository = FakeAdminTaskRepository(
      actor: adminActor,
      tasks: <TaskView>[sampleTask(id: 'a', name: '将被删除')],
    );
    await pumpTaskPage(tester, repository: repository, actor: adminActor);

    await tapVisible(tester, buttonIn(rowOf('a'), '删除'));
    await pumpFrames(tester);
    expect(find.textContaining('确认删除'), findsWidgets);
    expect(find.textContaining('逻辑删除'), findsNothing);
    expect(find.textContaining('存储中移除'), findsNothing);

    await tapVisible(
      tester,
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(PaperButton, '删除'),
      ),
    );
    await pumpFrames(tester);

    expect(repository.calls.contains('delete'), isTrue);
    expect(rowOf('a'), findsNothing);
    expect(find.textContaining('已删除'), findsWidgets);
    // 取消确认时不删除。
    await tapVisible(tester, find.widgetWithText(PaperButton, '新建任务').first);
    await pumpFrames(tester);
    await tapVisible(tester, find.widgetWithText(PaperButton, '取消'));
    await pumpFrames(tester);
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('员工无法使用管理端：直接拒绝且不发起任何请求', (WidgetTester tester) async {
    final FakeAdminTaskRepository repository = FakeAdminTaskRepository(
      actor: staffActor,
      tasks: <TaskView>[sampleTask(id: 'a')],
    );
    await pumpTaskPage(tester, repository: repository, actor: staffActor);

    expect(find.text('无法使用管理端'), findsOneWidget);
    expect(find.textContaining('不能使用管理端，请联系管理员'), findsOneWidget);
    expect(repository.calls, isEmpty);
    expect(find.byType(AdminTaskRow), findsNothing);
  });

  testWidgets('未接入身份：读取照常，写操作全部停用', (WidgetTester tester) async {
    final FakeAdminTaskRepository repository = FakeAdminTaskRepository(
      tasks: <TaskView>[sampleTask(id: 'a', name: '只读任务')],
    );
    await pumpTaskPage(tester, repository: repository);

    expect(rowOf('a'), findsOneWidget);
    expect(find.textContaining('来源：尚未取得登录身份'), findsOneWidget);
    expect(repository.calls.contains('list'), isTrue);

    for (final String label in <String>['新建任务', '编辑', '删除']) {
      final Finder button = label == '新建任务'
          ? find.widgetWithText(PaperButton, label).first
          : buttonIn(rowOf('a'), label);
      expect(
        tester.widget<PaperButton>(button).onPressed,
        isNull,
        reason: label,
      );
    }
  });

  testWidgets('审核动作按严格上级判定：同级创建者不能审核，详情页给出原因', (WidgetTester tester) async {
    final FakeAdminTaskRepository repository = FakeAdminTaskRepository(
      actor: adminActor,
      tasks: <TaskView>[
        sampleTask(
          id: 'a',
          name: '创始人创建的任务',
          creatorId: 'u-founder',
          creatorName: '方创始',
          creatorPosition: TaskPosition.founder,
          status: TaskStatus.pendingReview,
        ),
      ],
    );
    await pumpTaskPage(tester, repository: repository, actor: adminActor);

    await tester.tap(buttonIn(rowOf('a'), '详情'));
    await tester.pumpAndSettle();

    // 列表→详情的实际交互：详情页呈现同一份内容与真实状态。
    expect(find.text('任务属性'), findsOneWidget);
    expect(find.text('创始人创建的任务'), findsWidgets);
    // 管理员与创始人同级：审核入口不接受操作，并写明原因。
    final PaperButton accept = tester.widget<PaperButton>(
      find.widgetWithText(PaperButton, '接受'),
    );
    expect(accept.onPressed, isNull);
    expect(find.textContaining('职位需要高于创建者'), findsWidgets);
  });

  testWidgets('长任务名：悬停给出完整原文浮层，Escape 关闭', (WidgetTester tester) async {
    const String longName = '这是一个非常长的任务名称用于验证管理端只读文本在超出列宽时仍然可以完整阅读到最后一个字';
    final FakeAdminTaskRepository repository = FakeAdminTaskRepository(
      actor: adminActor,
      tasks: <TaskView>[sampleTask(id: 'a', name: longName)],
    );
    await pumpTaskPage(tester, repository: repository, actor: adminActor);

    final Finder anchor = find.descendant(
      of: rowOf('a'),
      matching: find.text(longName),
    );
    expect(anchor, findsOneWidget);
    expect(find.byKey(AdminFullText.overlayKey), findsNothing);

    final TestGesture gesture = await tester.createGesture(
      kind: PointerDeviceKind.mouse,
    );
    await gesture.addPointer(location: Offset.zero);
    addTearDown(gesture.removePointer);
    await tester.pump();
    // 悬停到该行文本上：浮层在同一帧的 post-frame 里取得焦点（Escape 才能关闭）。
    await gesture.moveTo(tester.getCenter(anchor));
    await pumpFrames(tester, frames: 3);

    expect(find.byKey(AdminFullText.overlayKey), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(AdminFullText.overlayKey),
        matching: find.text(longName),
      ),
      findsOneWidget,
    );

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await pumpFrames(tester, frames: 3);
    expect(find.byKey(AdminFullText.overlayKey), findsNothing);
  });

  testWidgets('深色主题与放大文字下仍可渲染（无溢出）', (WidgetTester tester) async {
    final FakeAdminTaskRepository repository = FakeAdminTaskRepository(
      actor: adminActor,
      tasks: <TaskView>[
        sampleTask(
          id: 'a',
          name: '较长的任务名称用于检查文字缩放下的布局是否稳定',
          detail: '一段较长的任务详情，用于验证管理端在深色主题与放大文字下不出现溢出。',
        ),
      ],
    );
    await pumpTaskPage(
      tester,
      repository: repository,
      actor: adminActor,
      theme: AppTheme.dark(),
      textScale: 1.3,
    );

    expect(rowOf('a'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('分页列表按视口需要加载到末页并明确结束', (WidgetTester tester) async {
    final FakeAdminTaskRepository repository = FakeAdminTaskRepository(
      actor: adminActor,
      tasks: <TaskView>[
        for (int i = 1; i <= 25; i += 1)
          sampleTask(
            id: 't$i',
            name: '任务 $i',
            endAt: DateTime(2026, 9, 1).add(Duration(days: i)),
          ),
      ],
    );
    await pumpTaskPage(tester, repository: repository, actor: adminActor);

    // 首屏按视口可见需求加载（桌面视口可容纳多页）：每一页只请求一次。
    expect(repository.listOffsets, isNotEmpty);
    expect(
      repository.listOffsets.toSet().length,
      repository.listOffsets.length,
    );

    for (int i = 0; i < 8; i += 1) {
      await tester.drag(
        find.byType(PagedListView<TaskView>),
        const Offset(0, -1200),
      );
      await tester.pumpAndSettle();
    }

    // 25 条、每页 20 → 恰好两页；同一偏移不重复请求，到末页后不再请求。
    expect(repository.listOffsets.toSet(), <int>{0, 20});
    expect(repository.listOffsets.length, 2);
    expect(rowOf('t25'), findsOneWidget);
    expect(find.text('没有更多了'), findsOneWidget);
  });
}
