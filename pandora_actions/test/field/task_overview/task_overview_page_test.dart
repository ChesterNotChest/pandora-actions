import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/field/features/annotations/annotation_repository.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/task_detail/task_detail_models.dart';
import 'package:pandora_actions/field/features/task_overview/task_overview_page.dart';
import 'package:pandora_actions/field/features/task_overview/task_overview_repository.dart';

OverviewTask item(String id) => OverviewTask(
  tags: const [TagLabel(1, '产品', '#73A985'), TagLabel(2, '协作', '#739BC1')],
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
  final scopeCalls = <bool>[];
  final periodCalls = <OverviewPeriod>[];
  final statusCalls = <Set<TaskStatus>?>[];
  late Future<OverviewPage> Function(int) read;
  @override
  Future<OverviewPage> loadPage(
    int page, {
    Set<TaskStatus>? statuses,
    String? keyword,
    bool associatedOnly = false,
    OverviewPeriod period = OverviewPeriod.all,
  }) async {
    calls.add(page);
    scopeCalls.add(associatedOnly);
    periodCalls.add(period);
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

Future<void> toggleStatus(WidgetTester tester, TaskStatus status) async {
  await tester.ensureVisible(find.byKey(const ValueKey('status-dropdown')));
  await tester.tap(find.byKey(const ValueKey('status-dropdown')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(ValueKey('filter-${status.name}')));
  await tester.pumpAndSettle();
}

Future<void> expectStatus(
  WidgetTester tester,
  TaskStatus status,
  bool checked,
) async {
  await tester.tap(find.byKey(const ValueKey('status-dropdown')));
  await tester.pumpAndSettle();
  expect(
    tester
        .widget<CheckedPopupMenuItem<TaskStatus>>(
          find.byKey(ValueKey('filter-${status.name}')),
        )
        .checked,
    checked,
  );
  await tester.tapAt(const Offset(4, 4));
  await tester.pumpAndSettle();
}

Future<void> selectMenu(WidgetTester tester, String key, String option) async {
  final menu = find.byKey(ValueKey(key));
  await tester.ensureVisible(menu);
  await tester.pumpAndSettle();
  await tester.tap(menu);
  await tester.pumpAndSettle();
  final item = find.ancestor(
    of: find.text(option),
    matching: find.byWidgetPredicate((w) => w is PopupMenuItem),
  );
  await tester.tap(item);
  await tester.pumpAndSettle();
}

Future<void> capture(WidgetTester tester, GlobalKey key, String name) async {
  await tester.runAsync(() async {
    final image =
        await (key.currentContext!.findRenderObject() as RenderRepaintBoundary)
            .toImage();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File('../.ci-artifacts/$name.png');
    await file.parent.create(recursive: true);
    await file.writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

void main() {
  setUpAll(() async {
    final font = FontLoader('NotoSansSC')
      ..addFont(rootBundle.load('assets/fonts/NotoSansSC-VF.ttf'));
    await font.load();
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
  });

  Widget host(
    Repo repo, {
    GlobalKey? boundary,
    Set<TaskStatus>? initialStatuses,
    Future<void> Function(String)? open,
    double textScale = 1,
  }) => RepaintBoundary(
    key: boundary,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      home: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
        child: TaskOverviewPage(
          repository: repo,
          initialStatuses: initialStatuses,
          onOpenTask: open,
        ),
      ),
    ),
  );

  void viewport(WidgetTester tester, Size size) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  OverviewTask example(String id, String name, int tags, List<String> names) =>
      OverviewTask(
        id: id,
        name: name,
        status: TaskStatus.ongoing,
        deadline: DateTime(2026, 11, 12),
        tags: [
          for (var i = 0; i < tags; i++)
            TagLabel(
              i,
              ['产品', '协作', '隐藏标签三', '隐藏标签四', '隐藏标签五'][i],
              ['#73A985', '#739BC1', '#D29273', '#AB85B5', '#9EA875'][i],
            ),
        ],
        detail: item(id).detail!.copyWith(
          assignees: [
            for (var i = 0; i < names.length; i++)
              TaskPerson(id: '$i', name: names[i]),
          ],
        ),
      );

  testWidgets('三列表格限制标签和关联人数量并准确显示+n，输出审核截图', (tester) async {
    viewport(tester, const Size(390, 844));
    final repo = Repo()
      ..read = (_) async => OverviewPage(
        items: [
          example('1', '秋季新品包装与生产跟进', 5, [
            '林晓',
            '陈默',
            '隐藏人员三',
            '隐藏人员四',
            '隐藏人员五',
          ]),
          example('2', '门店陈列方案确认', 2, ['周宁', '许言']),
          example('3', '第三季度客户回访整理', 1, ['李然']),
          example('4', '新员工培训资料归档', 0, []),
        ],
        total: 4,
        last: true,
      );
    final key = GlobalKey();
    await tester.pumpWidget(host(repo, boundary: key));
    await tester.pumpAndSettle();
    expect(find.text('名字'), findsOneWidget);
    expect(find.text('标签'), findsOneWidget);
    expect(find.text('关联人'), findsOneWidget);
    expect(find.text('+3'), findsNWidgets(2));
    expect(find.textContaining('隐藏标签三', findRichText: true), findsNothing);
    expect(find.text('隐藏人员三'), findsNothing);
    expect(find.text('林晓'), findsOneWidget);
    expect(find.text('陈默'), findsOneWidget);
    expect(find.text('未设置'), findsNWidgets(2));
    for (final label in ['任务内容', '开始日期', '截止日期', '状态', '查看详情 →']) {
      expect(find.text(label), findsNothing);
    }
    final table = tester.widget<Table>(find.byType(Table));
    expect(table.children.every((row) => row.children.length == 3), isTrue);
    expect(tester.getRect(find.byType(Table)).right, lessThanOrEqualTo(390));
    expect(tester.takeException(), isNull);
    await capture(tester, key, 'task-overview-three-columns-v3');
  });

  testWidgets('恰有三个标签和关联人时各显示+1并隐藏第三项', (tester) async {
    final repo = Repo()
      ..read = (_) async => OverviewPage(
        items: [
          example('1', '三个条目的任务', 3, ['林晓', '陈默', '第三位成员']),
        ],
        total: 1,
        last: true,
      );
    await tester.pumpWidget(host(repo));
    await tester.pumpAndSettle();
    expect(find.text('+1'), findsNWidgets(2));
    expect(find.textContaining('隐藏标签三', findRichText: true), findsNothing);
    expect(find.text('第三位成员'), findsNothing);
    expect(find.text('林晓'), findsOneWidget);
    expect(find.text('陈默'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('筛选在同一行，可横向滑到时间与重置并打开下拉选项', (tester) async {
    viewport(tester, const Size(390, 844));
    final repo = Repo()
      ..read = (_) async =>
          OverviewPage(items: [item('1')], total: 1, last: true);
    final key = GlobalKey();
    await tester.pumpWidget(host(repo, boundary: key));
    await tester.pumpAndSettle();
    final status = tester.getRect(
      find.byKey(const ValueKey('status-dropdown')),
    );
    final scope = tester.getRect(find.byKey(const ValueKey('scope-dropdown')));
    final period = tester.getRect(
      find.byKey(const ValueKey('period-dropdown')),
    );
    expect(scope.top, status.top);
    expect(period.top, status.top);
    expect(period.right, greaterThan(390));
    final strip = find.byKey(const ValueKey('filter-strip'));
    await tester.drag(strip, const Offset(-300, 0));
    await tester.pumpAndSettle();
    expect(
      tester.getRect(find.byKey(const ValueKey('period-dropdown'))).right,
      lessThanOrEqualTo(390),
    );
    await capture(tester, key, 'task-overview-filter-strip-v3');
    await tester.tap(find.byKey(const ValueKey('period-dropdown')));
    await tester.pumpAndSettle();
    expect(find.text('今天'), findsOneWidget);
    expect(find.text('本周'), findsOneWidget);
    expect(find.text('本月'), findsOneWidget);
    await capture(tester, key, 'task-overview-dropdown-v3');
    await tester.tapAt(const Offset(4, 4));
    await tester.pumpAndSettle();
  });

  testWidgets('待审核入口仅预选待审核，切换入口恢复默认条件', (tester) async {
    final repo = Repo()
      ..read = (_) async => OverviewPage(
        items: [pendingItem('1'), item('2')],
        total: 2,
        last: true,
      );
    await tester.pumpWidget(
      host(repo, initialStatuses: {TaskStatus.pendingReview}),
    );
    await tester.pumpAndSettle();
    expect(repo.statusCalls.single, {TaskStatus.pendingReview});
    expect(repo.scopeCalls.single, isFalse);
    expect(repo.periodCalls.single, OverviewPeriod.all);
    await expectStatus(tester, TaskStatus.pendingReview, true);
    await expectStatus(tester, TaskStatus.ongoing, false);
    expect(find.byKey(const ValueKey('1')), findsOneWidget);
    expect(find.byKey(const ValueKey('2')), findsNothing);
    await tester.enterText(find.byType(TextField), '旧搜索');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    await tester.pumpWidget(host(repo));
    await tester.pumpAndSettle();
    expect(repo.statusCalls.last, TaskStatus.values.toSet());
    expect(repo.keywords.last, '');
    expect(find.byKey(const ValueKey('2')), findsOneWidget);
  });

  testWidgets('状态多选并集，全灭不请求并提示，重新选中从第一页读', (tester) async {
    final repo = Repo()
      ..read = (_) async => OverviewPage(
        items: [item('1'), pendingItem('2')],
        total: 2,
        last: true,
      );
    await tester.pumpWidget(host(repo));
    await tester.pumpAndSettle();
    await toggleStatus(tester, TaskStatus.ongoing);
    expect(find.byKey(const ValueKey('1')), findsNothing);
    expect(find.byKey(const ValueKey('2')), findsOneWidget);
    await toggleStatus(tester, TaskStatus.pendingReview);
    await toggleStatus(tester, TaskStatus.rejected);
    await toggleStatus(tester, TaskStatus.toBeClosed);
    final calls = repo.calls.length;
    await toggleStatus(tester, TaskStatus.closed);
    expect(repo.calls.length, calls);
    expect(find.text('请选择要展示的任务状态。'), findsOneWidget);
    await toggleStatus(tester, TaskStatus.ongoing);
    expect(repo.calls.last, 0);
    expect(repo.statusCalls.last, {TaskStatus.ongoing});
    expect(find.byKey(const ValueKey('1')), findsOneWidget);
  });

  testWidgets('关键词防抖、旧响应隔离、清空重查', (tester) async {
    final repo = Repo()
      ..read = (_) async =>
          OverviewPage(items: [item('1')], total: 1, last: true);
    await tester.pumpWidget(host(repo));
    await tester.pumpAndSettle();
    final old = Completer<OverviewPage>();
    repo.read = (_) => old.future;
    await tester.enterText(find.byType(TextField), ' 包装 ');
    await tester.pump(const Duration(milliseconds: 350));
    expect(repo.keywords.last, '包装');
    expect(find.byKey(const ValueKey('1')), findsNothing);
    repo.read = (_) async =>
        OverviewPage(items: [item('new')], total: 1, last: true);
    await tester.enterText(find.byType(TextField), '林晓');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    old.complete(OverviewPage(items: [item('old')], total: 1, last: true));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('new')), findsOneWidget);
    expect(find.byKey(const ValueKey('old')), findsNothing);
    await tester.tap(find.byTooltip('清空搜索'));
    await tester.pumpAndSettle();
    expect(repo.keywords.last, '');
  });

  testWidgets('组合筛选保持到后续页与详情返回，重置取消防抖并恢复全部条件', (tester) async {
    viewport(tester, const Size(390, 844));
    final repo = Repo()
      ..read = (page) async =>
          OverviewPage(items: [item('$page')], total: 2, last: page == 1);
    var opened = '';
    await tester.pumpWidget(
      host(
        repo,
        open: (id) async {
          opened = id;
        },
      ),
    );
    await tester.pumpAndSettle();
    await selectMenu(tester, 'scope-dropdown', '与我关联');
    await selectMenu(tester, 'period-dropdown', '本周');
    await toggleStatus(tester, TaskStatus.pendingReview);
    await tester.enterText(find.byType(TextField), '包装');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('加载更多任务'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('加载更多任务'));
    await tester.pumpAndSettle();
    expect(repo.calls.last, 1);
    expect(repo.scopeCalls.last, isTrue);
    expect(repo.periodCalls.last, OverviewPeriod.thisWeek);
    expect(repo.keywords.last, '包装');
    expect(repo.statusCalls.last, isNot(contains(TaskStatus.pendingReview)));
    await tester.tap(find.byKey(const ValueKey('0')));
    await tester.pumpAndSettle();
    expect(opened, '0');
    expect(repo.calls.last, 0);
    expect(repo.scopeCalls.last, isTrue);
    expect(repo.periodCalls.last, OverviewPeriod.thisWeek);
    await tester.enterText(find.byType(TextField), '取消这个请求');
    await tester.ensureVisible(find.text('重置筛选'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('重置筛选'));
    await tester.pumpAndSettle();
    final count = repo.calls.length;
    await tester.pump(const Duration(milliseconds: 400));
    expect(repo.calls.length, count);
    expect(repo.statusCalls.last, TaskStatus.values.toSet());
    expect(repo.scopeCalls.last, isFalse);
    expect(repo.periodCalls.last, OverviewPeriod.all);
    expect(repo.keywords.last, '');
    expect(tester.takeException(), isNull);
  });

  testWidgets('分页失败重试原页，追加任务去重直至末页', (tester) async {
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
    await tester.ensureVisible(find.text('加载更多任务'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('加载更多任务'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('重试'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    expect(repo.calls, [0, 1, 1]);
    expect(find.byKey(const ValueKey('1')), findsOneWidget);
    expect(find.byKey(const ValueKey('2')), findsOneWidget);
    expect(find.text('加载更多任务'), findsNothing);
  });

  testWidgets('读取失败与空态区分，待审核重试保留条件', (tester) async {
    final repo = Repo()
      ..read = (_) async => throw AppFailure.network(message: '网络中断');
    await tester.pumpWidget(
      host(repo, initialStatuses: {TaskStatus.pendingReview}),
    );
    await tester.pumpAndSettle();
    expect(find.text('网络中断'), findsOneWidget);
    expect(find.text('暂无符合筛选条件的任务。'), findsNothing);
    repo.read = (_) async =>
        const OverviewPage(items: [], total: 0, last: true);
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    expect(repo.statusCalls.last, {TaskStatus.pendingReview});
    expect(repo.calls.last, 0);
    expect(find.text('暂无符合筛选条件的任务。'), findsOneWidget);
  });

  testWidgets('补充信息失败保留名字和标签并明确提示', (tester) async {
    final repo = Repo()
      ..read = (_) async => OverviewPage(
        items: [
          OverviewTask(
            id: '1',
            name: '仅有摘要的任务',
            status: TaskStatus.ongoing,
            deadline: DateTime(2026, 11, 12),
            tags: const [TagLabel(1, '产品', '#73A985')],
            detailError: '网络中断',
          ),
        ],
        total: 1,
        last: true,
      );
    await tester.pumpWidget(host(repo));
    await tester.pumpAndSettle();
    expect(find.text('仅有摘要的任务'), findsOneWidget);
    expect(find.textContaining('补充信息读取失败'), findsOneWidget);
    expect(find.text('读取未完成'), findsOneWidget);
    expect(find.textContaining('产品', findRichText: true), findsOneWidget);
  });

  testWidgets('窄屏放大字体不溢出，刷新旧响应和销毁后响应不回填', (tester) async {
    viewport(tester, const Size(320, 900));
    final first = Completer<OverviewPage>();
    final second = Completer<OverviewPage>();
    final repo = Repo()..read = (_) => first.future;
    await tester.pumpWidget(host(repo, textScale: 1.6));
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
    expect(tester.getRect(find.byType(Table)).right, lessThanOrEqualTo(320));
    expect(tester.takeException(), isNull);
    final late = Completer<OverviewPage>();
    repo.read = (_) => late.future;
    final pending = tester
        .widget<FieldPageFrame>(find.byType(FieldPageFrame))
        .onRefresh!();
    await tester.pumpWidget(const SizedBox());
    late.complete(const OverviewPage(items: [], total: 0, last: true));
    await pending;
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
