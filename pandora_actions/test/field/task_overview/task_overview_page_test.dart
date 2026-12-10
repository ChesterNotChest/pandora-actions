import '../../api_field/support.dart';

import 'package:pandora_actions/core/time/business_time.dart';
import 'package:pandora_actions/field/features/task_overview/api/task_overview_api_repository.dart';

import '../task_detail/fakes.dart' show FakeAssigneeDirectory;

import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/people_lookup/people_lookup_repository.dart';
import 'package:pandora_actions/field/features/annotations/annotation_repository.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/task_detail/task_detail_models.dart';
import 'package:pandora_actions/field/features/task_overview/task_overview_page.dart';
import 'package:pandora_actions/field/features/task_overview/task_overview_repository.dart';
import 'package:pandora_actions/field/features/task_overview/task_table/task_table_tokens.dart';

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
    responsible: const TaskPerson(id: 'owner', name: '设计组'),
    departmentId: 10,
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
  @override
  Future<void> setPinned(String taskId, bool pinned) async {}

  final calls = <int>[];
  final creatorCalls = <int?>[];
  final responsibleCalls = <int?>[];
  final keywords = <String?>[];
  final scopeCalls = <OverviewScope>[];
  final periodCalls = <OverviewPeriod>[];
  final statusCalls = <Set<TaskStatus>?>[];
  bool ignoreStatusFilter = false;
  late Future<OverviewPage> Function(int) read;
  @override
  Future<OverviewPage> loadPage(
    int page, {
    Set<TaskStatus>? statuses,
    String? keyword,
    OverviewScope scope = OverviewScope.mine,
    OverviewPeriod period = OverviewPeriod.all,
    int? creatorId,
    int? responsibleUserId,
  }) async {
    calls.add(page);
    creatorCalls.add(creatorId);
    responsibleCalls.add(responsibleUserId);
    scopeCalls.add(scope);
    periodCalls.add(period);
    keywords.add(keyword);
    statusCalls.add(statuses == null ? null : Set<TaskStatus>.of(statuses));
    if (statuses != null && statuses.isEmpty) {
      return const OverviewPage(items: [], total: 0, last: true);
    }
    final result = await read(page);
    if (ignoreStatusFilter ||
        statuses == null ||
        statuses.length == TaskStatus.values.length) {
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
    final file = File('../.cache/ui-review/$name.png');
    await file.parent.create(recursive: true);
    await file.writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

void main() {
  testWidgets('创建人与负责人组合筛选沿用分页条件，返回详情和重置不丢失基线', (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repo = Repo()
      ..read = (page) async => OverviewPage(
        items: [
          for (var i = page * 20; i < (page == 0 ? 20 : 21); i++) item('$i'),
        ],
        total: 21,
        last: page > 0,
      );
    final directory = FakeAssigneeDirectory()
      ..people = const [
        TaskPerson(id: '5', name: '历史创建人'),
        TaskPerson(id: '6', name: '当前负责人'),
      ];
    var opened = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: TaskOverviewPage(
          repository: repo,
          peopleDirectory: directory,
          onOpenTask: (_) async {
            opened++;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    Future<void> choose(String key, String name) async {
      final filter = find.byKey(ValueKey(key));
      await tester.ensureVisible(filter);
      await tester.tap(filter);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text(name));
      await tester.pump();
      await tester.tap(find.text('确认'));
      await tester.pump();
      await tester.pumpAndSettle();
    }

    await choose('creator-filter', '历史创建人');
    await choose('responsible-filter', '当前负责人');
    expect(repo.creatorCalls.last, 5);
    expect(repo.responsibleCalls.last, 6);
    expect(repo.calls.last, 0);
    expect(repo.scopeCalls.last, OverviewScope.mine);
    await tester.drag(find.byType(ListView).first, const Offset(0, -7000));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('加载更多任务'));
    await tester.tap(find.text('加载更多任务'));
    await tester.pumpAndSettle();
    expect(repo.calls.last, 1);
    expect(repo.creatorCalls.last, 5);
    expect(repo.responsibleCalls.last, 6);
    await tester.ensureVisible(find.byKey(const ValueKey('20')));
    await tester.tap(find.byKey(const ValueKey('20')));
    await tester.pumpAndSettle();
    expect(opened, 1);
    expect(repo.calls.last, 0);
    expect(repo.creatorCalls.last, 5);
    expect(repo.responsibleCalls.last, 6);
    await tester.drag(find.byType(ListView).first, const Offset(0, 7000));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('重置筛选'));
    await tester.tap(find.text('重置筛选'));
    await tester.pumpAndSettle();
    expect(repo.creatorCalls.last, isNull);
    expect(repo.responsibleCalls.last, isNull);
    expect(repo.scopeCalls.last, OverviewScope.mine);
    expect(tester.takeException(), isNull);
  });

  testWidgets('普通总表刷新遵守部门归档而团队停用不隐藏任务', (tester) async {
    var archived = false;
    final task = <String, Object?>{
      'id': 1,
      'name': '部门任务',
      'status': 'IN_PROGRESS',
      'creatorId': 5,
      'responsibleUserId': 6,
      'departmentId': 10,
      'startTime': '2026-10-01T00:00:00Z',
      'endTime': '2026-12-01T00:00:00Z',
      'assigneeIds': <int>[],
    };
    final harness = FieldApiTestHarness((request) async {
      if (request.url.path == '/api/tasks') {
        return jsonResponse({
          'items': archived ? [] : [task],
          'total': archived ? 0 : 1,
          'last': true,
        });
      }
      if (request.url.path == '/api/tasks/1') return jsonResponse(task);
      if (request.url.path == '/api/users/6') {
        return jsonResponse({'userId': 6, 'realName': '当前负责人'});
      }
      fail('unexpected request: ${request.url}');
    });
    final api = await harness.build();
    addTearDown(harness.dispose);
    final repo = TaskOverviewApiRepository(api, BusinessTime.defaults);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: TaskOverviewPage(repository: repo),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('部门任务'), findsOneWidget);
    // 团队停用后的普通 getter 仍返回同一任务；页面不得按人员变化自行隐藏。
    await tester.drag(find.byType(ListView).first, const Offset(0, 400));
    await tester.pumpAndSettle();
    expect(find.text('部门任务'), findsOneWidget);
    expect(
      harness.requests.where((r) => r.url.path == '/api/tasks'),
      hasLength(2),
    );
    archived = true;
    await tester.drag(find.byType(ListView).first, const Offset(0, 400));
    await tester.pumpAndSettle();
    expect(find.text('部门任务'), findsNothing);
    expect(find.text('暂无符合筛选条件的任务。'), findsOneWidget);
    final fresh = await repo.loadPage(0);
    expect(fresh.total, 0);
    expect(fresh.items, isEmpty);
    expect(
      harness.requests.any((r) => r.url.path.contains('/archive')),
      isFalse,
    );
    expect(harness.requests.where((r) => r.method != 'GET'), isEmpty);
    expect(tester.takeException(), isNull);
  });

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
    OverviewScope initialScope = OverviewScope.mine,
    bool allowScopeChange = false,
    Future<void> Function(String)? open,
    double textScale = 1,
    PeopleLookupRepository? peopleDirectory,
  }) => RepaintBoundary(
    key: boundary,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.fieldLight(),
      home: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
        child: TaskOverviewPage(
          repository: repo,
          peopleDirectory: peopleDirectory,
          initialStatuses: initialStatuses,
          initialScope: initialScope,
          allowScopeChange: allowScopeChange,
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
          responsible: names.isEmpty
              ? const TaskPerson(id: 'empty', name: '未设置')
              : TaskPerson(id: 'owner', name: names.first),
          assignees: [
            for (var i = 0; i < names.length; i++)
              TaskPerson(id: '$i', name: names[i]),
          ],
        ),
      );

  testWidgets('飞书五列表格：表头、字段映射与左右滑动，输出审核截图', (tester) async {
    viewport(tester, const Size(390, 844));
    final repo = Repo()
      ..read = (_) async => OverviewPage(
        items: [
          example('1', '秋季新品包装与生产跟进', 2, ['设计组', '采购组']),
          example('2', '门店陈列方案确认', 0, []),
        ],
        total: 2,
        last: true,
      );
    final key = GlobalKey();
    var opened = '';
    await tester.pumpWidget(
      host(
        repo,
        boundary: key,
        open: (id) async {
          opened = id;
        },
      ),
    );
    await tester.pumpAndSettle();

    for (final label in ['任务名称', '截止日期', '完成情况', '进度备注', '负责人']) {
      expect(find.text(label), findsOneWidget);
    }
    for (final label in ['名字', '标签', '关联人', '紧急程度']) {
      expect(find.text(label), findsNothing);
    }
    expect(find.text('2026.11.12 周四'), findsNWidgets(2));
    expect(find.textContaining('首批样品已确认'), findsNWidgets(2));
    expect(find.textContaining('左右滑动'), findsNothing);
    final progress = tester.widget<Text>(find.textContaining('首批样品已确认').first);
    expect(progress.maxLines, 2, reason: '进度备注是列表预览，最多两行');
    expect(progress.overflow, TextOverflow.ellipsis);
    expect(find.text('设计组'), findsOneWidget);
    expect(find.text('采购组'), findsNothing);
    expect(find.text('未设置'), findsOneWidget, reason: '无标签不显示占位；只有负责人空值仍显示未设置');
    expect(
      tester.getSize(find.byKey(const ValueKey('task-data-head'))).width,
      TaskTableColumn.totalWidth,
      reason: '置顶操作区在五列数据表外，不改变数据列总宽',
    );
    expect(tester.takeException(), isNull);
    await capture(tester, key, 'task-overview-feishu-table-v4');

    // 名字列提供详情入口。
    await tester.tap(find.byKey(const ValueKey('1')));
    await tester.pumpAndSettle();
    expect(opened, '1');

    // 窄屏默认看不全负责人列；横向滑动后该列进入可视范围。
    expect(tester.getRect(find.text('设计组')).left, greaterThan(390));
    await tester.drag(
      find.byKey(const ValueKey('task-table-scroll')),
      const Offset(-500, 0),
    );
    await tester.pumpAndSettle();
    expect(tester.getRect(find.text('设计组')).right, lessThanOrEqualTo(390));
    await capture(tester, key, 'task-overview-feishu-table-scrolled-v4');
  });

  testWidgets('宽屏一次显示五列，输出审核截图', (tester) async {
    viewport(tester, const Size(900, 700));
    final repo = Repo()
      ..read = (_) async => OverviewPage(
        items: [
          example('1', '秋季新品包装与生产跟进', 2, ['设计组', '采购组']),
          example('2', '门店陈列方案确认', 1, ['周宁']),
        ],
        total: 2,
        last: true,
      );
    final key = GlobalKey();
    await tester.pumpWidget(host(repo, boundary: key));
    await tester.pumpAndSettle();
    for (final label in ['任务名称', '截止日期', '完成情况', '进度备注', '负责人']) {
      expect(find.text(label), findsOneWidget);
      expect(tester.getRect(find.text(label)).right, lessThanOrEqualTo(900));
    }
    expect(find.text('设计组'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await capture(tester, key, 'task-overview-feishu-table-wide-v4');
  });

  testWidgets('标签余量与负责人单值准确显示', (tester) async {
    final repo = Repo()
      ..read = (_) async => OverviewPage(
        items: [
          example('1', '五个标签的任务', 5, ['林晓', '陈默', '第三位成员']),
          example('2', '单标签任务', 1, ['周宁']),
        ],
        total: 2,
        last: true,
      );
    await tester.pumpWidget(host(repo));
    await tester.pumpAndSettle();
    expect(find.text('+3'), findsOneWidget);
    expect(find.text('+1'), findsNothing);
    expect(find.text('+0'), findsNothing);
    expect(find.text('周宁'), findsOneWidget);
    expect(find.textContaining('隐藏标签三', findRichText: true), findsNothing);
    expect(find.text('第三位成员'), findsNothing);
    expect(find.text('林晓'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('完成情况显示真实状态，待验收与已完成按任务区分', (tester) async {
    final repo = Repo()
      ..read = (_) async => OverviewPage(
        items: [
          for (final status in TaskStatus.values)
            OverviewTask(
              id: status.name,
              name: '任务 ${status.label}',
              status: status,
              deadline: DateTime(2026, 11, 12),
              detail: item(status.name).detail!.copyWith(status: status),
            ),
        ],
        total: TaskStatus.values.length,
        last: true,
      );
    await tester.pumpWidget(host(repo));
    await tester.pumpAndSettle();
    expect(find.byType(TaskStatusChip), findsNWidgets(5));
    for (final status in TaskStatus.values) {
      expect(find.text(status.label), findsOneWidget);
    }
    for (final status in [TaskStatus.toBeClosed, TaskStatus.closed]) {
      final chip = find.byWidgetPredicate(
        (widget) => widget is TaskStatusChip && widget.status == status,
      );
      expect(
        find.descendant(of: chip, matching: find.text(status.label)),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: chip,
          matching: find.text(status == TaskStatus.toBeClosed ? '已完成' : '待验收'),
        ),
        findsNothing,
      );
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('筛选行保持同一行，普通列表不提供扩大范围，可横滑访问时间与重置', (tester) async {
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
    final period = tester.getRect(
      find.byKey(const ValueKey('period-dropdown')),
    );
    expect(period.top, status.top);
    expect(status.bottom, period.bottom);
    expect(
      find.byKey(const ValueKey('event-type-dropdown')),
      findsNothing,
      reason: '事件类型分类已从现行契约移除',
    );
    expect(find.textContaining('事件类型'), findsNothing);
    expect(
      find.byKey(const ValueKey('scope-dropdown')),
      findsNothing,
      reason: '普通任务列表固定为我的任务，不提供扩大到无关任务的入口',
    );
    expect(find.textContaining('全部可见'), findsNothing);

    final strip = find.byKey(const ValueKey('filter-strip'));
    // 滑到最右；右侧还留有页面 16 的内边距，故以 390+16 为界。
    await tester.drag(strip, const Offset(-2000, 0));
    await tester.pumpAndSettle();
    final reset = tester.getRect(find.text('重置筛选'));
    expect(reset.left, lessThan(390));
    expect(reset.right, lessThanOrEqualTo(406));
    // 精简呈现：不显示已加载计数、冗余总数或左右滑动提示。
    expect(find.textContaining('已加载'), findsNothing);
    expect(find.textContaining('共 '), findsNothing);
    expect(find.textContaining('左右滑动'), findsNothing);
    await capture(tester, key, 'task-overview-filter-strip-v4');
    await tester.ensureVisible(find.byKey(const ValueKey('period-dropdown')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('period-dropdown')));
    await tester.pumpAndSettle();
    expect(find.text('今天'), findsOneWidget);
    expect(find.text('本周'), findsOneWidget);
    expect(find.text('本月'), findsOneWidget);
    await tester.tapAt(const Offset(4, 4));
    await tester.pumpAndSettle();
  });

  testWidgets('人物筛选复用下拉外观且保留选择、清空与请求', (tester) async {
    final semantics = tester.ensureSemantics();
    viewport(tester, const Size(1200, 900));
    final repo = Repo()
      ..read = (_) async =>
          OverviewPage(items: [item('1')], total: 1, last: true);
    final directory = FakeAssigneeDirectory()
      ..people = const [TaskPerson(id: '5', name: '历史创建人')];
    final key = GlobalKey();
    await tester.pumpWidget(
      host(repo, boundary: key, peopleDirectory: directory),
    );
    await tester.pumpAndSettle();

    final creator = find.byKey(const ValueKey('creator-filter'));
    final responsible = find.byKey(const ValueKey('responsible-filter'));
    final status = find.byKey(const ValueKey('status-dropdown'));
    expect(creator, findsOneWidget);
    expect(responsible, findsOneWidget);
    expect(status, findsOneWidget);
    for (final filter in [creator, responsible]) {
      expect(
        find.descendant(
          of: filter,
          matching: find.byWidgetPredicate(
            (widget) => widget is ButtonStyleButton || widget is PaperButton,
          ),
        ),
        findsNothing,
      );
      expect(
        find.descendant(of: filter, matching: find.byType(PaperIcon)),
        findsOneWidget,
      );
    }

    final creatorLabel = find.text('创建人 · 不限');
    final responsibleLabel = find.text('负责人 · 不限');
    final statusLabel = find.text('状态 · 全部状态');
    expect(creatorLabel, findsOneWidget);
    expect(responsibleLabel, findsOneWidget);
    expect(statusLabel, findsOneWidget);
    expect(
      tester.widget<Text>(creatorLabel).style,
      tester.widget<Text>(statusLabel).style,
    );
    expect(
      tester.widget<Text>(responsibleLabel).style,
      tester.widget<Text>(statusLabel).style,
    );

    final creatorBox = find.byKey(const ValueKey('creator-filter-label'));
    final statusBox = find
        .ancestor(of: statusLabel, matching: find.byType(Container))
        .first;
    expect(tester.getSize(creatorBox).height, tester.getSize(statusBox).height);
    expect(tester.getSize(creatorBox).height, 48);
    expect(
      tester.widget<Container>(creatorBox).decoration,
      tester.widget<Container>(statusBox).decoration,
    );
    final creatorArrow = tester.widget<PaperIcon>(
      find.descendant(of: creator, matching: find.byType(PaperIcon)),
    );
    expect(creatorArrow.glyph, PaperGlyph.chevronDown);
    expect(creatorArrow.size, 16);

    final semanticsData = tester
        .getSemantics(find.bySemanticsLabel('创建人筛选，当前 不限'))
        .getSemanticsData();
    expect(semanticsData.flagsCollection.isButton, isTrue);
    expect(semanticsData.hasAction(ui.SemanticsAction.tap), isTrue);

    await tester.ensureVisible(creator);
    await tester.tap(creator);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('历史创建人'));
    await tester.pump();
    await tester.tap(find.text('确认'));
    await tester.pump();
    await tester.pumpAndSettle();
    expect(find.text('创建人 · 历史创建人'), findsOneWidget);
    expect(repo.creatorCalls.last, 5);
    await capture(tester, key, 'task-overview-person-filter');

    await tester.tap(find.byKey(const ValueKey('creator-filter-clear')));
    await tester.pumpAndSettle();
    expect(find.text('创建人 · 不限'), findsOneWidget);
    expect(repo.creatorCalls.last, isNull);
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });

  testWidgets('状态菜单连续切换保持展开，完成与点外部才收起', (tester) async {
    final repo = Repo()
      ..read = (_) async => const OverviewPage(items: [], total: 0, last: true);
    await tester.pumpWidget(host(repo));
    await tester.pumpAndSettle();
    final dropdown = find.byKey(const ValueKey('status-dropdown'));
    await tester.tap(dropdown);
    await tester.pumpAndSettle();
    for (final status in [
      TaskStatus.pendingReview,
      TaskStatus.rejected,
      TaskStatus.ongoing,
    ]) {
      await tester.tap(find.byKey(ValueKey('filter-${status.name}')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('status-done')), findsOneWidget);
      expect(repo.statusCalls.last, isNot(contains(status)));
    }
    await tester.tap(find.byKey(const ValueKey('status-done')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('filter-pendingReview')), findsNothing);
    await tester.tap(dropdown);
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(4, 4));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('status-done')), findsNothing);
  });

  testWidgets('普通列表固定我的任务，不提供范围或事件类型分类切换', (tester) async {
    final repo = Repo()
      ..read = (_) async =>
          OverviewPage(items: [item('1')], total: 1, last: true);
    await tester.pumpWidget(host(repo));
    await tester.pumpAndSettle();
    expect(repo.scopeCalls.single, OverviewScope.mine);
    expect(find.byKey(const ValueKey('scope-dropdown')), findsNothing);
    expect(find.byKey(const ValueKey('event-type-dropdown')), findsNothing);
    expect(find.textContaining('全部可见'), findsNothing);
    expect(find.textContaining('事件类型'), findsNothing);

    // 普通入口重置仍回到我的任务，不因重置扩大范围。
    await tester.ensureVisible(find.text('重置筛选'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('重置筛选'));
    await tester.pumpAndSettle();
    expect(repo.scopeCalls.last, OverviewScope.mine);
    expect(repo.calls.last, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('待审核入口以全部可见打开，不按我的任务收窄', (tester) async {
    final repo = Repo()
      ..read = (_) async => OverviewPage(
        items: [pendingItem('1'), item('2')],
        total: 2,
        last: true,
      );
    await tester.pumpWidget(
      host(
        repo,
        initialStatuses: {TaskStatus.pendingReview},
        initialScope: OverviewScope.visible,
        allowScopeChange: true,
      ),
    );
    await tester.pumpAndSettle();
    expect(repo.statusCalls.single, {TaskStatus.pendingReview});
    expect(repo.scopeCalls.single, OverviewScope.visible);
    expect(find.byKey(const ValueKey('1')), findsOneWidget);
    expect(find.byKey(const ValueKey('2')), findsNothing);
    expect(find.byKey(const ValueKey('scope-dropdown')), findsOneWidget);

    // 审核上下文允许切回我的任务收窄；状态与关键词保持不变。
    await selectMenu(tester, 'scope-dropdown', '我的任务');
    expect(repo.scopeCalls.last, OverviewScope.mine);
    expect(repo.statusCalls.last, {TaskStatus.pendingReview});
    expect(repo.calls.last, 0);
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

  testWidgets('详情状态与摘要不一致时按已选状态复核，不显示在错误筛选结果中', (tester) async {
    final repo = Repo()
      ..ignoreStatusFilter = true
      ..read = (_) async => OverviewPage(
        // 模拟仓储按摘要请求“待审核”，详情回来时任务已被他人通过。
        items: [
          OverviewTask(
            id: '1',
            name: '已被通过的待审核任务',
            status: TaskStatus.ongoing,
            deadline: DateTime(2026, 11, 12),
          ),
        ],
        total: 1,
        last: true,
      );
    await tester.pumpWidget(
      host(repo, initialStatuses: {TaskStatus.pendingReview}),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('1')), findsNothing);
    expect(find.text('暂无符合筛选条件的任务。'), findsOneWidget);
    expect(repo.statusCalls.last, {TaskStatus.pendingReview});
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
    expect(repo.scopeCalls.last, OverviewScope.mine);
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
    // 页面清空走 300ms 防抖：显式推进假时钟，不依赖加载条动画带动 pumpAndSettle。
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    expect(repo.keywords.last, '');
  });

  testWidgets('审核上下文组合筛选保持到后续页与详情返回，重置恢复初始范围', (tester) async {
    viewport(tester, const Size(390, 844));
    final repo = Repo()
      ..read = (page) async =>
          OverviewPage(items: [item('$page')], total: 2, last: page == 1);
    var opened = '';
    await tester.pumpWidget(
      host(
        repo,
        initialScope: OverviewScope.visible,
        allowScopeChange: true,
        open: (id) async {
          opened = id;
        },
      ),
    );
    await tester.pumpAndSettle();
    await selectMenu(tester, 'scope-dropdown', '我的任务');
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
    expect(repo.scopeCalls.last, OverviewScope.mine);
    expect(repo.periodCalls.last, OverviewPeriod.thisWeek);
    expect(repo.keywords.last, '包装');
    expect(repo.statusCalls.last, isNot(contains(TaskStatus.pendingReview)));

    await tester.ensureVisible(find.byKey(const ValueKey('0')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('0')));
    await tester.pumpAndSettle();
    expect(opened, '0');
    expect(repo.calls.last, 0);
    expect(repo.scopeCalls.last, OverviewScope.mine);
    expect(repo.periodCalls.last, OverviewPeriod.thisWeek);

    expect(repo.keywords.last, '包装');
    expect(repo.statusCalls.last, isNot(contains(TaskStatus.pendingReview)));
    await tester.ensureVisible(find.text('重置筛选'));
    await tester.pumpAndSettle();
    final beforeReset = repo.calls.length;
    await tester.enterText(find.byType(TextField), '取消这个请求');
    await tester.tap(find.text('重置筛选'));
    await tester.pumpAndSettle();
    final count = repo.calls.length;
    expect(count, beforeReset + 1);
    await tester.pump(const Duration(milliseconds: 400));
    expect(repo.calls.length, count);
    expect(repo.calls.last, 0);
    expect(repo.statusCalls.last, TaskStatus.values.toSet());
    expect(repo.scopeCalls.last, OverviewScope.visible);
    expect(repo.periodCalls.last, OverviewPeriod.all);
    expect(repo.keywords.last, '');
    expect(tester.takeException(), isNull);
  });

  testWidgets('重置筛选作废搜索中的旧响应且只读取第一页', (tester) async {
    final repo = Repo()
      ..read = (_) async =>
          OverviewPage(items: [item('initial')], total: 1, last: true);
    await tester.pumpWidget(host(repo));
    await tester.pumpAndSettle();
    final old = Completer<OverviewPage>();
    repo.read = (_) => old.future;
    await tester.enterText(find.byType(TextField), '旧关键词');
    await tester.pump(const Duration(milliseconds: 350));
    final beforeReset = repo.calls.length;
    repo.read = (_) async =>
        OverviewPage(items: [item('current')], total: 1, last: true);
    await tester.ensureVisible(find.text('重置筛选'));
    await tester.tap(find.text('重置筛选'));
    await tester.pumpAndSettle();
    expect(repo.calls.length, beforeReset + 1);
    expect(repo.calls.last, 0);
    expect(repo.keywords.last, '');
    old.complete(OverviewPage(items: [item('stale')], total: 1, last: true));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('current')), findsOneWidget);
    expect(find.byKey(const ValueKey('stale')), findsNothing);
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
    expect(repo.scopeCalls.last, OverviewScope.mine);
    expect(find.byKey(const ValueKey('1')), findsOneWidget);
    expect(find.byKey(const ValueKey('2')), findsOneWidget);
    expect(find.text('加载更多任务'), findsNothing);
  });

  testWidgets('读取失败与空态区分，待审核重试保留条件', (tester) async {
    final repo = Repo()
      ..read = (_) async => throw AppFailure.network(message: '网络中断');
    await tester.pumpWidget(
      host(
        repo,
        initialStatuses: {TaskStatus.pendingReview},
        initialScope: OverviewScope.visible,
        allowScopeChange: true,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('网络中断'), findsOneWidget);
    expect(find.text('暂无符合筛选条件的任务。'), findsNothing);
    await tester.enterText(find.byType(TextField), '包装');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    repo.read = (_) async =>
        const OverviewPage(items: [], total: 0, last: true);
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    expect(repo.statusCalls.last, {TaskStatus.pendingReview});
    expect(repo.scopeCalls.last, OverviewScope.visible);
    expect(repo.keywords.last, '包装');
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
          OverviewTask(
            id: '2',
            name: '没有正文的任务',
            status: TaskStatus.ongoing,
            deadline: DateTime(2026, 11, 12),
            detail: item('2').detail!.copyWith(detail: '', assignees: const []),
          ),
        ],
        total: 2,
        last: true,
      );
    await tester.pumpWidget(host(repo));
    await tester.pumpAndSettle();
    expect(find.text('仅有摘要的任务'), findsOneWidget);
    expect(find.textContaining('补充信息读取失败'), findsOneWidget);
    expect(find.text('读取未完成'), findsNWidgets(2));
    expect(find.textContaining('产品', findRichText: true), findsOneWidget);
    // 空值不是读取失败：没有正文显示未填写，没有关联人显示未设置；
    // 标签为空不再显示「未设置」占位。
    expect(find.text('未填写'), findsOneWidget);
    expect(find.text('设计组'), findsOneWidget);
    expect(find.text('未设置'), findsNothing);
  });

  testWidgets('窄屏放大字体不横向溢出，刷新旧响应和销毁后响应不回填', (tester) async {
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
    expect(
      tester.getSize(find.byKey(const ValueKey('task-data-head'))).width,
      TaskTableColumn.totalWidth,
      reason: '置顶操作区在五列数据表外，不改变数据列总宽',
    );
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
