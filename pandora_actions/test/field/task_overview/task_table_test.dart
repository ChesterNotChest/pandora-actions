import 'dart:ui' show SemanticsAction, Tristate;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/annotations/annotation_repository.dart';
import 'package:pandora_actions/field/features/annotations/tag_labels.dart';
import 'package:pandora_actions/field/features/task_detail/task_detail_models.dart';
import 'package:pandora_actions/field/features/task_overview/task_overview_repository.dart';
import 'package:pandora_actions/field/features/task_overview/task_table/task_table.dart';
import 'package:pandora_actions/field/features/task_overview/task_table/task_table_tokens.dart';

OverviewTask task(
  String id, {
  TaskStatus status = TaskStatus.ongoing,
  List<String> people = const ['林晓'],
  String note = '首批样品已确认，正在协调供应商排期。',
  List<TagLabel> tags = const [TagLabel(1, '产品', '#73A985')],
  String? detailError,
  bool withDetail = true,
  bool pinned = false,
  String? name,
}) => OverviewTask(
  id: id,
  name: name ?? '任务 $id',
  status: status,
  deadline: DateTime(2026, 11, 12),
  tags: tags,
  detailError: detailError,
  pinned: pinned,
  detail: withDetail
      ? TaskDetailView(
          id: id,
          name: name ?? '任务 $id',
          status: status,
          detail: note,
          startAt: DateTime(2026, 10, 1),
          deadline: DateTime(2026, 11, 12),
          creator: const TaskPerson(id: '5', name: '产品负责人'),
          responsible: people.isEmpty
              ? null
              : TaskPerson(id: 'owner', name: people.first),
          departmentId: 10,
          assignees: [
            for (var index = 0; index < people.length; index++)
              TaskPerson(id: '$index', name: people[index]),
          ],
          viewerRole: TaskViewerRole.other,
        )
      : null,
);

void main() {
  Widget host(
    List<OverviewTask> tasks, {
    double textScale = 1,
    ValueChanged<OverviewTask>? onPin,
    Set<String> pinBusy = const {},
    ValueChanged<OverviewTask>? onOpen,
  }) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.fieldLight(),
    home: Scaffold(
      body: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
        child: SingleChildScrollView(
          child: TaskOverviewTable(
            tasks: tasks,
            onOpen: onOpen ?? (_) {},
            onPin: onPin,
            pinBusy: pinBusy,
          ),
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

  testWidgets('表头与数据行共用同一组五列列宽令牌', (tester) async {
    viewport(tester, const Size(390, 844));
    await tester.pumpWidget(host([task('1')], onPin: (_) {}));
    await tester.pumpAndSettle();

    expect(TaskTableColumn.values.length, 5, reason: '数据字段恰好五列');
    expect(
      TaskTableColumn.values.fold<double>(0, (sum, c) => sum + c.width),
      TaskTableColumn.totalWidth,
    );
    // 五列数据面板与表头左边界一致、宽度等于令牌：列宽只能来自同一组令牌。
    final headPanel = tester.getRect(
      find.byKey(const ValueKey('task-data-head')),
    );
    final rowPanel = tester.getRect(find.byKey(const ValueKey('task-data-1')));
    expect(headPanel.left, TaskTableSkin.pinRailWidth, reason: '数据表在操作区右侧');
    expect(rowPanel.left, headPanel.left, reason: '表头与数据行共用同一条布局行起点');
    expect(headPanel.width, TaskTableColumn.totalWidth);
    expect(rowPanel.width, TaskTableColumn.totalWidth);
    for (final column in TaskTableColumn.values) {
      final head = tester.getRect(
        find.byKey(ValueKey('task-head-${column.name}')),
      );
      final cell = tester.getRect(
        find.byKey(ValueKey('task-cell-1-${column.name}')),
      );
      expect(cell.left, head.left, reason: '${column.label} 列左边界不一致');
      expect(cell.width, column.width, reason: '${column.label} 列宽必须等于令牌值');
    }

    final colors = AppTheme.colors(
      tester.element(find.byType(TaskOverviewTable)),
    );
    expect(
      tester.getSize(find.byKey(const ValueKey('task-table'))).width,
      TaskTableColumn.totalWidth + TaskTableSkin.pinRailWidth,
      reason: '横滚内容 = 五列数据表 + 行首操作区',
    );
    final headPanelWidget = tester.widget<DecoratedBox>(
      find.byKey(const ValueKey('task-data-head')),
    );
    expect(
      (headPanelWidget.decoration as BoxDecoration).color,
      TaskTableSkin.headerFill(colors),
      reason: '表头底色取令牌，不在页面另写字面色',
    );
    final rowPanelWidget = tester.widget<DecoratedBox>(
      find.byKey(const ValueKey('task-data-1')),
    );
    final rowDecoration = rowPanelWidget.decoration as BoxDecoration;
    final rowColor = rowDecoration.color ?? const Color(0x00000000);
    expect(
      rowColor,
      isNot(const Color(0xFF73A985)),
      reason: '行底色是低饱和叠加，不直接铺标签原色',
    );
    expect(rowColor.computeLuminance(), greaterThan(0.6), reason: '正文仍可读');
    expect(
      rowDecoration.border!.bottom.width,
      greaterThan(0),
      reason: '行与行之间保留网格线',
    );
    expect(
      tester.getSize(find.byKey(const ValueKey('task-cell-1-name'))).height,
      greaterThanOrEqualTo(TaskTableSkin.cellMinHeight),
    );

    // 置顶按钮在名称格之外，操作区没有铺成数据单元格。
    final pinFinder = find.byKey(const ValueKey('task-pin-1'));
    final pin = tester.getRect(pinFinder);
    final nameCell = find.byKey(const ValueKey('task-cell-1-name'));
    expect(
      TaskTableSkin.pinRailWidth,
      TaskTableSkin.pinHitSize + TaskTableSkin.pinRailGap,
      reason: '行首区总宽只由命中范围和间隔组成',
    );
    expect(
      pin.width,
      TaskTableSkin.pinHitSize,
      reason: '图标按钮按 44 命中范围渲染，不挤压数据表',
    );
    expect(pin.height, TaskTableSkin.pinHitSize);
    expect(pin.right, lessThanOrEqualTo(rowPanel.left));
    expect(find.byTooltip('置顶'), findsOneWidget);
    expect(find.text('置顶'), findsNothing, reason: '行首区不显示可见文字');
    expect(find.descendant(of: nameCell, matching: pinFinder), findsNothing);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('task-data-head')),
        matching: pinFinder,
      ),
      findsNothing,
      reason: '操作区不属于表头数据列',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('置顶操作在行首独立区，不同高度行对齐且不触发详情', (tester) async {
    viewport(tester, const Size(390, 844));
    var opened = '';
    final pinned = <String>[];
    await tester.pumpWidget(
      host(
        [
          task(
            'tall',
            pinned: true,
            name: '很长的任务名称用于验证置顶操作区与多行任务对齐，标签与标题都不被按钮挤压，同时保持五列数据宽度不变。',
            tags: const [
              TagLabel(1, '产品', '#73A985'),
              TagLabel(2, '协作', '#739BC1'),
            ],
          ),
          task('short', tags: const [], people: const []),
        ],
        onPin: (task) => pinned.add(task.id),
        onOpen: (task) => opened = task.id,
      ),
    );
    await tester.pumpAndSettle();

    final tallPanel = tester.getRect(
      find.byKey(const ValueKey('task-data-tall')),
    );
    final shortPanel = tester.getRect(
      find.byKey(const ValueKey('task-data-short')),
    );
    expect(
      tallPanel.height,
      greaterThan(shortPanel.height),
      reason: '长标题行必须形成不同高度的数据行',
    );

    for (final entry in {'tall': tallPanel, 'short': shortPanel}.entries) {
      final pin = tester.getRect(find.byKey(ValueKey('task-pin-${entry.key}')));
      final panel = entry.value;
      expect(
        pin.width,
        greaterThanOrEqualTo(TaskTableSkin.pinHitSize),
        reason: '每个行的 pin 图标保留完整命中范围',
      );
      expect(pin.right, lessThanOrEqualTo(panel.left), reason: '按钮在数据表左侧');
      expect(
        pin.center.dy,
        closeTo(panel.center.dy, 0.5),
        reason: '不同高度行的置顶按钮仍与该行垂直对齐',
      );
      expect(
        find.descendant(
          of: find.byKey(ValueKey('task-cell-${entry.key}-name')),
          matching: find.byKey(ValueKey('task-pin-${entry.key}')),
        ),
        findsNothing,
        reason: '按钮不藏在名称格内',
      );
      for (final column in TaskTableColumn.values) {
        expect(
          find.byKey(ValueKey('task-cell-${entry.key}-${column.name}')),
          findsOneWidget,
          reason: '每行仍恰好五列数据',
        );
      }
    }
    expect(find.byIcon(Icons.push_pin), findsOneWidget);
    expect(find.byIcon(Icons.push_pin_outlined), findsOneWidget);

    final beforeScroll = tester.getRect(
      find.byKey(const ValueKey('task-pin-tall')),
    );
    await tester.tap(find.byKey(const ValueKey('task-pin-tall')));
    await tester.pumpAndSettle();
    expect(pinned, ['tall']);
    expect(opened, isEmpty, reason: '点置顶按钮不能触发详情');

    await tester.tap(find.byKey(const ValueKey('tall')));
    await tester.pumpAndSettle();
    expect(opened, 'tall');

    await tester.drag(
      find.byKey(const ValueKey('task-table-scroll')),
      const Offset(-120, 0),
    );
    await tester.pumpAndSettle();
    expect(
      tester.getRect(find.byKey(const ValueKey('task-pin-tall'))).left,
      lessThan(beforeScroll.left),
      reason: '操作区与表头、数据行一起保留现有横向滚动',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('行首操作区只显示 pin 图标并保留保存中/取消置顶语义', (tester) async {
    viewport(tester, const Size(390, 844));
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      host(
        [task('pinned', pinned: true), task('busy')],
        onPin: (_) {},
        pinBusy: const {'busy'},
      ),
    );
    await tester.pumpAndSettle();

    final pinnedButton = find.byKey(const ValueKey('task-pin-pinned'));
    final busyButton = find.byKey(const ValueKey('task-pin-busy'));
    expect(find.byTooltip('取消置顶'), findsOneWidget);
    expect(find.byTooltip('保存中'), findsOneWidget);
    expect(find.byTooltip('置顶'), findsNothing);
    expect(find.text('取消置顶'), findsNothing);
    expect(find.text('保存中'), findsNothing);
    expect(find.text('置顶'), findsNothing);
    expect(tester.widget<IconButton>(pinnedButton).onPressed, isNotNull);
    expect(tester.widget<IconButton>(busyButton).onPressed, isNull);
    expect(
      tester.getSize(pinnedButton).width,
      greaterThanOrEqualTo(TaskTableSkin.pinHitSize),
    );
    expect(
      tester.getSize(busyButton).width,
      greaterThanOrEqualTo(TaskTableSkin.pinHitSize),
    );
    expect(find.byIcon(Icons.push_pin), findsOneWidget);
    expect(find.byIcon(Icons.push_pin_outlined), findsOneWidget);

    final pinnedData = tester
        .getSemantics(find.bySemanticsLabel('取消置顶'))
        .getSemanticsData();
    expect(pinnedData.flagsCollection.isButton, isTrue);
    expect(pinnedData.flagsCollection.isEnabled, Tristate.isTrue);
    expect(pinnedData.hasAction(SemanticsAction.tap), isTrue);
    final busyData = tester
        .getSemantics(find.bySemanticsLabel('保存中'))
        .getSemanticsData();
    expect(busyData.flagsCollection.isButton, isTrue);
    expect(busyData.flagsCollection.isEnabled, Tristate.isFalse);
    expect(busyData.hasAction(SemanticsAction.tap), isFalse);

    // 悬停/长按提示仍是完整状态文字，只是默认不占行内宽度。
    await tester.longPress(pinnedButton);
    await tester.pumpAndSettle();
    expect(find.text('取消置顶'), findsOneWidget);
    semantics.dispose();
    expect(tester.takeException(), isNull);
  });

  testWidgets('无 onPin 时不保留行首操作区', (tester) async {
    viewport(tester, const Size(390, 844));
    await tester.pumpWidget(host([task('1')]));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('task-pin-1')), findsNothing);
    expect(
      tester.getRect(find.byKey(const ValueKey('task-data-1'))).left,
      0,
      reason: '没有置顶动作时数据表从左边缘开始，不预留空白操作列',
    );
    expect(
      tester.getSize(find.byKey(const ValueKey('task-table'))).width,
      TaskTableColumn.totalWidth,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('空标签不占位，负责人空值与详情失败保留，已有标签收紧', (tester) async {
    viewport(tester, const Size(420, 900));
    await tester.pumpWidget(
      host([
        task(
          'tagged',
          tags: const [
            TagLabel(1, '产品', '#73A985'),
            TagLabel(2, '协作', '#739BC1'),
          ],
        ),
        task('empty', tags: const [], people: const []),
        task(
          'failed',
          tags: const [TagLabel(3, '客户', '#739BC1')],
          withDetail: false,
          detailError: '网络中断',
        ),
      ]),
    );
    await tester.pumpAndSettle();

    expect(find.text('未设置'), findsOneWidget, reason: '删除空标签占位，只保留负责人空值');
    expect(find.textContaining('补充信息读取失败'), findsOneWidget);
    expect(find.text('读取未完成'), findsNWidgets(2));
    expect(find.byType(TagLabels), findsNWidgets(2));

    final emptyCell = find.byKey(const ValueKey('task-cell-empty-name'));
    expect(
      find.descendant(of: emptyCell, matching: find.byType(TagLabels)),
      findsNothing,
    );
    expect(
      find.descendant(of: emptyCell, matching: find.text('未设置')),
      findsNothing,
    );
    expect(
      tester.getTopLeft(find.text('任务 empty')).dy -
          tester.getTopLeft(emptyCell).dy,
      TaskTableSkin.cellPaddingV,
      reason: '无标签时任务名紧贴单元格顶部，不保留标签占位',
    );

    final tagLabels = tester.widget<TagLabels>(find.byType(TagLabels).first);
    expect(tagLabels.compact, isTrue);
    final tagText = tester.widget<Text>(
      find
          .descendant(
            of: find.byType(TagLabels).first,
            matching: find.byType(Text),
          )
          .first,
    );
    expect(tagText.style?.fontSize, 12, reason: '已有标签字号缩小');
    expect(tagText.style?.height, 1.3, reason: '标签行高同步收紧');
    final chip = tester.widget<Container>(
      find
          .descendant(
            of: find.byType(TagLabels).first,
            matching: find.byType(Container),
          )
          .first,
    );
    expect(
      chip.padding,
      const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      reason: '已有标签内边距收紧',
    );
    expect(
      tester.getSize(find.byType(TagLabels).first).height,
      lessThan(24),
      reason: '紧凑标签占位明显小于原默认标签',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('完成情况复用统一状态胶囊并显示完整状态名称', (tester) async {
    viewport(tester, const Size(390, 844));
    await tester.pumpWidget(
      host([
        for (final status in TaskStatus.values)
          task(status.name, status: status),
      ], textScale: 1.6),
    );
    await tester.pumpAndSettle();

    expect(
      find.byType(TaskStatusChip),
      findsNWidgets(TaskStatus.values.length),
    );
    for (final status in TaskStatus.values) {
      expect(find.text(status.label), findsOneWidget);
    }
    final chip = tester.widget<TaskStatusChip>(
      find.byType(TaskStatusChip).first,
    );
    expect(chip.dense, isTrue, reason: '密集数据使用统一密集字号档');
    expect(tester.takeException(), isNull);
  });

  testWidgets('窄屏下表格保持固定列宽并可横向滚动', (tester) async {
    viewport(tester, const Size(320, 900));
    await tester.pumpWidget(
      host([
        task('1', people: const ['林晓', '陈默']),
      ]),
    );
    await tester.pumpAndSettle();

    expect(TaskTableColumn.totalWidth, greaterThan(320));
    expect(
      tester.getSize(find.byKey(const ValueKey('task-table'))).width,
      TaskTableColumn.totalWidth,
    );
    expect(tester.getRect(find.text('负责人')).right, greaterThan(320));

    await tester.drag(
      find.byKey(const ValueKey('task-table-scroll')),
      const Offset(-600, 0),
    );
    await tester.pumpAndSettle();
    expect(tester.getRect(find.text('负责人')).right, lessThanOrEqualTo(320));
    expect(tester.getRect(find.text('林晓')).right, lessThanOrEqualTo(320));
    expect(find.text('陈默'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
