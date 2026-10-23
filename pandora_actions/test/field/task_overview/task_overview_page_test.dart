import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/task_detail/task_detail_models.dart';
import 'package:pandora_actions/field/features/task_overview/task_overview_page.dart';
import 'package:pandora_actions/field/features/task_overview/task_overview_repository.dart';

OverviewTask item(String id) => OverviewTask(
  id: id,
  name: '自营产品 · 秋季新品包装与生产跟进 $id',
  status: TaskStatus.ongoing,
  deadline: DateTime(2026, 11, 12),
  detail: TaskDetailView(
    id: id,
    name: '新品包装',
    status: TaskStatus.ongoing,
    detail: '首批样品已确认，正在协调供应商排期。\n本周完成包装打样，下周安排生产。',
    startAt: DateTime(2026, 10, 1),
    deadline: DateTime(2026, 11, 12),
    creator: const TaskPerson(id: '5', name: '产品负责人'),
    assignees: const [
      TaskPerson(id: '6', name: '设计组'),
      TaskPerson(id: '7', name: '采购组'),
    ],
    viewerRole: TaskViewerRole.other,
  ),
);

OverviewTask pendingItem(String id) {
  final OverviewTask base = item(id);
  return OverviewTask(
    id: id,
    name: '待审核任务 $id',
    status: TaskStatus.pendingReview,
    deadline: base.deadline,
    detail: base.detail!.copyWith(
      name: '待审核任务 $id',
      status: TaskStatus.pendingReview,
    ),
  );
}

class Repo implements TaskOverviewRepository {
  final calls = <int>[];
  final keywords = <String?>[];
  final statusCalls = <Set<TaskStatus>?>[];
  late Future<OverviewPage> Function(int) read;
  @override
  Future<OverviewPage> loadPage(
    int page, {
    Set<TaskStatus>? statuses,
    String? keyword,
  }) async {
    calls.add(page);
    keywords.add(keyword);
    statusCalls.add(statuses == null ? null : Set<TaskStatus>.of(statuses));
    if (statuses != null && statuses.isEmpty) {
      return const OverviewPage(items: [], total: 0, last: true);
    }
    final result = await read(page);
    if (statuses == null || statuses.length == TaskStatus.values.length) {
      return result;
    }
    final filtered = result.items
        .where((task) => statuses.contains(task.status))
        .toList();
    return OverviewPage(
      items: filtered,
      total: filtered.length,
      last: result.last,
    );
  }
}

void main() {
  testWidgets('切换待审核入口到总表时恢复所有状态并清除旧搜索', (tester) async {
    final repo = Repo()
      ..read = (_) async => OverviewPage(
        items: [pendingItem('1'), item('2')],
        total: 2,
        last: true,
      );
    Widget page(Set<TaskStatus>? statuses) => MaterialApp(
      theme: AppTheme.light(),
      home: TaskOverviewPage(repository: repo, initialStatuses: statuses),
    );
    await tester.pumpWidget(page({TaskStatus.pendingReview}));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '旧搜索');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    await tester.pumpWidget(page(null));
    await tester.pumpAndSettle();
    expect(repo.statusCalls.last, TaskStatus.values.toSet());
    expect(repo.keywords.last, '');
    expect(find.byKey(const ValueKey('1')), findsOneWidget);
    expect(find.byKey(const ValueKey('2')), findsOneWidget);
  });
  setUpAll(() async {
    final loader = FontLoader('NotoSansSC')
      ..addFont(rootBundle.load('assets/fonts/NotoSansSC-VF.ttf'));
    await loader.load();
  });
  Widget host(
    Repo repo, {
    Future<void> Function(String)? open,
    Key? boundary,
    Set<TaskStatus>? initialStatuses,
  }) => MaterialApp(
    theme: AppTheme.light(),
    home: RepaintBoundary(
      key: boundary,
      child: TaskOverviewPage(
        repository: repo,
        onOpenTask: open,
        initialStatuses: initialStatuses,
      ),
    ),
  );

  testWidgets('pendingPreset_selectsOnlyPending_firstRequestPending', (
    tester,
  ) async {
    final repo = Repo()
      ..read = (_) async =>
          OverviewPage(items: [pendingItem('p1')], total: 1, last: true);
    await tester.pumpWidget(
      host(repo, initialStatuses: <TaskStatus>{TaskStatus.pendingReview}),
    );
    await tester.pumpAndSettle();

    expect(repo.calls, <int>[0]);
    expect(repo.statusCalls.single, <TaskStatus>{TaskStatus.pendingReview});
    expect(repo.keywords.single, isEmpty);
    expect(find.byKey(const ValueKey('p1')), findsOneWidget);
    expect(
      tester
          .widget<FilterChip>(
            find.byKey(const ValueKey('filter-pendingReview')),
          )
          .selected,
      isTrue,
    );
    for (final TaskStatus status in TaskStatus.values.where(
      (TaskStatus value) => value != TaskStatus.pendingReview,
    )) {
      expect(
        tester
            .widget<FilterChip>(find.byKey(ValueKey('filter-${status.name}')))
            .selected,
        isFalse,
        reason: status.name,
      );
    }
  });

  testWidgets('pendingPreset_doesNotAddReviewActions', (tester) async {
    final repo = Repo()
      ..read = (_) async =>
          OverviewPage(items: [pendingItem('p1')], total: 1, last: true);
    await tester.pumpWidget(
      host(repo, initialStatuses: <TaskStatus>{TaskStatus.pendingReview}),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('p1')), findsOneWidget);
    expect(find.text('查看详情 →'), findsOneWidget);
    for (final String forbidden in <String>[
      '一键同意',
      '一键驳回',
      '审核队列',
      '同意',
      '驳回',
    ]) {
      expect(find.text(forbidden), findsNothing, reason: forbidden);
    }
  });

  testWidgets('pendingPreset_failureRetryKeepsFilter', (tester) async {
    var failed = false;
    final repo = Repo()
      ..read = (_) async {
        if (!failed) {
          failed = true;
          throw AppFailure.network(message: '网络中断');
        }
        return OverviewPage(items: [pendingItem('p1')], total: 1, last: true);
      };
    await tester.pumpWidget(
      host(repo, initialStatuses: <TaskStatus>{TaskStatus.pendingReview}),
    );
    await tester.pumpAndSettle();

    expect(find.text('网络中断'), findsOneWidget);
    expect(find.text('暂无符合筛选条件的任务。'), findsNothing);
    expect(
      tester
          .widget<FilterChip>(
            find.byKey(const ValueKey('filter-pendingReview')),
          )
          .selected,
      isTrue,
    );

    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();

    expect(repo.calls.last, 0);
    expect(repo.statusCalls.last, <TaskStatus>{TaskStatus.pendingReview});
    expect(
      tester
          .widget<FilterChip>(
            find.byKey(const ValueKey('filter-pendingReview')),
          )
          .selected,
      isTrue,
    );
    expect(find.byKey(const ValueKey('p1')), findsOneWidget);
  });

  testWidgets('卡片字段、窄屏长文本、详情返回刷新，并输出验收截图', (tester) async {
    tester.view.physicalSize = const Size(390, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repo = Repo()
      ..read = (_) async =>
          OverviewPage(items: [item('1')], total: 1, last: true);
    final boundary = GlobalKey();
    var opened = '';
    await tester.pumpWidget(
      host(
        repo,
        boundary: boundary,
        open: (id) async {
          opened = id;
        },
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('紧急程度'), findsNothing);
    expect(find.textContaining('进度备注'), findsNothing);
    expect(find.textContaining('负责人（关联人）'), findsNothing);
    expect(find.text('关联人'), findsOneWidget);
    expect(find.text('设计组、采购组'), findsOneWidget);
    expect(find.text('任务详情'), findsNothing);
    expect(find.text('截止日期'), findsNothing);
    expect(find.text('创建人'), findsNothing);
    expect(find.text('产品负责人'), findsNothing);
    expect(find.text('日期'), findsOneWidget);
    expect(find.text(AppDate.day(DateTime(2026, 11, 12))), findsOneWidget);
    expect(find.text('2026/11/12'), findsNothing);
    expect(find.text('任务内容'), findsOneWidget);
    expect(find.text('进行中'), findsNWidgets(2));
    expect(find.textContaining('任务状态 ·'), findsNothing);
    expect(find.text('任务列表'), findsOneWidget);
    expect(find.text('任务一览'), findsNothing);
    expect(find.textContaining('已加载'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.runAsync(() async {
      final image =
          await (boundary.currentContext!.findRenderObject()
                  as RenderRepaintBoundary)
              .toImage();
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final file = File('../.ci-artifacts/task-overview-mobile.png');
      await file.parent.create(recursive: true);
      await file.writeAsBytes(bytes!.buffer.asUint8List());
      image.dispose();
    });
    await tester.ensureVisible(find.text('查看详情 →'));
    await tester.tap(find.text('查看详情 →'));
    await tester.pumpAndSettle();
    expect(opened, '1');
    expect(repo.calls, [0, 0]);
  });

  testWidgets('生成三个不同任务的图标卡片示例', (tester) async {
    tester.view.physicalSize = const Size(390, 1500);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    OverviewTask example(
      String id,
      String name,
      TaskStatus status,
      String body,
      List<TaskPerson> people,
      int day,
    ) => OverviewTask(
      id: id,
      name: name,
      status: status,
      deadline: DateTime(2026, 11, day),
      detail: item(id).detail!.copyWith(
        name: name,
        status: status,
        detail: body,
        assignees: people,
      ),
    );
    final repo = Repo()
      ..read = (_) async => OverviewPage(
        items: [
          example(
            '1',
            '秋季新品包装与生产跟进',
            TaskStatus.ongoing,
            '首批样品已确认，正在协调供应商排期。\n本周完成包装打样，下周安排生产。',
            const [
              TaskPerson(id: '6', name: '林晓'),
              TaskPerson(id: '7', name: '陈默'),
            ],
            12,
          ),
          example(
            '2',
            '门店陈列方案确认',
            TaskStatus.pendingReview,
            '新版陈列方案已提交，待审核通过后安排物料制作。',
            const [TaskPerson(id: '8', name: '周宁')],
            15,
          ),
          example(
            '3',
            '第三季度客户回访整理',
            TaskStatus.closed,
            '回访记录已整理，重点反馈及后续建议已归档。',
            const [
              TaskPerson(id: '9', name: '许言'),
              TaskPerson(id: '10', name: '李然'),
            ],
            18,
          ),
        ],
        total: 3,
        last: true,
      );
    final boundary = GlobalKey();
    await tester.pumpWidget(host(repo, boundary: boundary));
    await tester.pumpAndSettle();
    expect(find.text('日期'), findsNWidgets(3));
    expect(find.text('任务内容'), findsNWidgets(3));
    expect(find.text('创建人'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.runAsync(() async {
      final image =
          await (boundary.currentContext!.findRenderObject()
                  as RenderRepaintBoundary)
              .toImage();
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await File('../.ci-artifacts/task-overview-multiple.png')
          .writeAsBytes(bytes!.buffer.asUint8List());
      image.dispose();
    });
    // Selected statuses form a union; switching tags resets the page.
    await tester.tap(find.byKey(const ValueKey('filter-ongoing')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('1')), findsNothing);
    expect(find.byKey(const ValueKey('2')), findsOneWidget);
    expect(find.byKey(const ValueKey('3')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('filter-pendingReview')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('2')), findsNothing);
    expect(find.byKey(const ValueKey('3')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('filter-rejected')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('filter-closed')));
    await tester.tap(find.byKey(const ValueKey('filter-closed')));
    await tester.pumpAndSettle();
    expect(find.text('请选择要展示的任务状态。'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('filter-ongoing')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('1')), findsOneWidget);
  });

  testWidgets('搜索防抖、分页重置、清空与迟到响应', (tester) async {
    final pending = Completer<OverviewPage>();
    final repo = Repo()
      ..read = (_) async =>
          OverviewPage(items: [item('1')], total: 1, last: true);
    await tester.pumpWidget(host(repo));
    await tester.pumpAndSettle();
    repo.read = (_) => pending.future;
    await tester.enterText(find.byType(TextField), ' 包装 ');
    await tester.pump(const Duration(milliseconds: 350));
    expect(repo.keywords.last, '包装');
    expect(find.byKey(const ValueKey('1')), findsNothing);
    repo.read = (_) async =>
        OverviewPage(items: [item('new')], total: 1, last: true);
    await tester.enterText(find.byType(TextField), '林晓');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    pending.complete(OverviewPage(items: [item('old')], total: 1, last: true));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('old')), findsNothing);
    expect(find.byKey(const ValueKey('new')), findsOneWidget);
    await tester.tap(find.byTooltip('清空搜索'));
    await tester.pumpAndSettle();
    expect(repo.keywords.last, '');
    expect(repo.calls.every((page) => page == 0), isTrue);
  });

  testWidgets('分页失败重试原页，去重并到达末页', (tester) async {
    var failed = false;
    final repo = Repo()
      ..read = (page) async {
        if (page == 0) {
          return OverviewPage(items: [item('1')], total: 2, last: false);
        }
        if (!failed) {
          failed = true;
          throw AppFailure.network(message: '网络中断');
        }
        return OverviewPage(
          items: [item('1'), item('2')],
          total: 2,
          last: true,
        );
      };
    await tester.pumpWidget(host(repo));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('加载更多任务'),
      250,
      scrollable: find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(find.text('加载更多任务'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('重试'),
      150,
      scrollable: find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    expect(repo.calls, [0, 1, 1]);
    expect(find.byKey(const ValueKey('1')), findsOneWidget);
    expect(find.byKey(const ValueKey('2')), findsOneWidget);
    expect(find.text('加载更多任务'), findsNothing);
  });

  testWidgets('失败与真正空态区分，销毁后迟到结果无异常', (tester) async {
    final repo = Repo()
      ..read = (_) async => throw AppFailure.network(message: '网络中断');
    await tester.pumpWidget(host(repo));
    await tester.pumpAndSettle();
    expect(find.text('网络中断'), findsOneWidget);
    expect(find.text('暂无符合筛选条件的任务。'), findsNothing);
    repo.read = (_) async =>
        const OverviewPage(items: [], total: 0, last: true);
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    expect(find.text('暂无符合筛选条件的任务。'), findsOneWidget);
    final pending = Completer<OverviewPage>();
    repo.read = (_) => pending.future;
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(host(repo));
    await tester.pump();
    await tester.pumpWidget(const SizedBox());
    pending.complete(const OverviewPage(items: [], total: 0, last: true));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('补充信息失败明确说明且保留摘要', (tester) async {
    final repo = Repo()
      ..read = (_) async => OverviewPage(
        items: [
          OverviewTask(
            id: '1',
            name: '仅有摘要的任务',
            status: TaskStatus.ongoing,
            deadline: DateTime(2026, 11, 12),
            detailError: '网络中断',
          ),
        ],
        total: 1,
        last: true,
      );
    await tester.pumpWidget(host(repo));
    await tester.pumpAndSettle();
    expect(find.text('仅有摘要的任务'), findsOneWidget);
    expect(find.text('读取未完成'), findsNWidgets(2));
    expect(find.textContaining('补充信息读取失败'), findsOneWidget);
    expect(find.textContaining('网络中断'), findsOneWidget);
  });

  testWidgets('后续页沿用同一关键词与状态选择', (tester) async {
    final repo = Repo()
      ..read = (page) async => OverviewPage(
        items: [item(page == 0 ? '1' : '2')],
        total: 2,
        last: page == 1,
      );
    await tester.pumpWidget(host(repo));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('filter-pendingReview')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '包装');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('加载更多任务'),
      250,
      scrollable: find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(find.text('加载更多任务'));
    await tester.pumpAndSettle();
    expect(repo.statusCalls.last, <TaskStatus>{
      TaskStatus.rejected,
      TaskStatus.ongoing,
      TaskStatus.closed,
    });
    expect(repo.keywords.last, '包装');
    expect(find.byKey(const ValueKey('2')), findsOneWidget);
  });

  testWidgets('刷新丢弃旧分页响应，窄屏放大字体无溢出', (tester) async {
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final first = Completer<OverviewPage>();
    final second = Completer<OverviewPage>();
    final repo = Repo()..read = (_) => first.future;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.6)),
          child: TaskOverviewPage(repository: repo),
        ),
      ),
    );
    await tester.pump();
    repo.read = (_) => second.future;
    final refresh = tester
        .widget<FieldPageFrame>(find.byType(FieldPageFrame))
        .onRefresh!();
    second.complete(OverviewPage(items: [item('new')], total: 1, last: true));
    await refresh;
    await tester.pumpAndSettle();
    first.complete(OverviewPage(items: [item('old')], total: 1, last: true));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('new')), findsOneWidget);
    expect(find.byKey(const ValueKey('old')), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
