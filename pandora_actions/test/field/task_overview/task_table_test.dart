import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/annotations/annotation_repository.dart';
import 'package:pandora_actions/field/features/task_detail/task_detail_models.dart';
import 'package:pandora_actions/field/features/task_overview/task_overview_repository.dart';
import 'package:pandora_actions/field/features/task_overview/task_table/task_table.dart';
import 'package:pandora_actions/field/features/task_overview/task_table/task_table_tokens.dart';

OverviewTask task(
  String id, {
  TaskStatus status = TaskStatus.ongoing,
  List<String> people = const ['林晓'],
  String note = '首批样品已确认，正在协调供应商排期。',
}) => OverviewTask(
  id: id,
  name: '任务 $id',
  status: status,
  deadline: DateTime(2026, 11, 12),
  tags: const [TagLabel(1, '产品', '#73A985')],
  detail: TaskDetailView(
    id: id,
    name: '任务 $id',
    status: status,
    detail: note,
    startAt: DateTime(2026, 10, 1),
    deadline: DateTime(2026, 11, 12),
    creator: const TaskPerson(id: '5', name: '产品负责人'),
    assignees: [
      for (var index = 0; index < people.length; index++)
        TaskPerson(id: '$index', name: people[index]),
    ],
    viewerRole: TaskViewerRole.other,
  ),
);

void main() {
  Widget host(List<OverviewTask> tasks, {double textScale = 1}) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.fieldLight(),
    home: Scaffold(
      body: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
        child: SingleChildScrollView(
          child: TaskOverviewTable(tasks: tasks, onOpen: (_) {}),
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

  testWidgets('表头与数据行共用同一组列宽令牌', (tester) async {
    viewport(tester, const Size(390, 844));
    await tester.pumpWidget(host([task('1')]));
    await tester.pumpAndSettle();

    expect(
      TaskTableColumn.values.fold<double>(0, (sum, c) => sum + c.width),
      TaskTableColumn.totalWidth,
    );
    // 每一列的表头与数据行左边界一致、宽度等于令牌：列宽只能来自同一组令牌。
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
    final table = tester.widget<Table>(
      find.byKey(const ValueKey('task-table')),
    );
    expect(
      (table.children.first.decoration as BoxDecoration?)?.color,
      TaskTableSkin.headerFill(colors),
      reason: '表头底色取令牌，不在页面另写字面色',
    );
    final rowColor =
        (table.children[1].decoration as BoxDecoration?)?.color ??
        const Color(0x00000000);
    expect(
      rowColor,
      isNot(const Color(0xFF73A985)),
      reason: '行底色是低饱和叠加，不直接铺标签原色',
    );
    expect(rowColor.computeLuminance(), greaterThan(0.6), reason: '正文仍可读');
    expect(
      (table.border as TableBorder).horizontalInside.width,
      greaterThan(0),
      reason: '行与行之间保留网格线',
    );
    expect(
      tester.getSize(find.byKey(const ValueKey('task-cell-1-name'))).height,
      greaterThanOrEqualTo(TaskTableSkin.cellMinHeight),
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
    expect(tester.getRect(find.text('陈默')).right, lessThanOrEqualTo(320));
    expect(tester.takeException(), isNull);
  });
}
