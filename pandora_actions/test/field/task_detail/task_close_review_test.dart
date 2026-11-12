import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/task_status.dart';
import 'package:pandora_actions/field/features/task_detail/task_detail_body.dart';
import 'package:pandora_actions/field/features/task_detail/task_detail_models.dart';
import 'package:pandora_actions/field/features/ai/ai_objective_stats.dart';
import 'package:pandora_actions/field/features/ai/ai_month.dart';

import 'fakes.dart';

void main() {
  test('待验收计入执行阶段分母且不计完成', () {
    final stats = AiTaskMonthStats(
      month: const AiMonth(2026, 10),
      statusCounts: {TaskStatus.toBeClosed: 2, TaskStatus.closed: 1},
      dueInMonth: 3,
      nearestOngoingDue: null,
    );
    expect(stats.denominator, 3);
    expect(stats.closed, 1);
  });

  testWidgets('待验收仅上级可审核，通过关闭、驳回恢复进行中', (tester) async {
    final font = FontLoader('NotoSansSC')
      ..addFont(rootBundle.load('assets/fonts/NotoSansSC-VF.ttf'));
    await font.load();
    tester.view.physicalSize = const Size(390, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const boundaryKey = Key('task-close-review-capture');
    var index = 0;
    Future<void> pump(FakeTaskDetailRepository repo) async {
      await tester.pumpWidget(
        MaterialApp(
          key: ValueKey(index++),
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          builder: (context, child) =>
              RepaintBoundary(key: boundaryKey, child: child!),
          home: TaskDetailBody(
            taskId: 't1',
            repository: repo,
            assigneeDirectory: FakeAssigneeDirectory(),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> capture(String name) async {
      await tester.runAsync(() async {
        final image = await tester
            .renderObject<RenderRepaintBoundary>(find.byKey(boundaryKey))
            .toImage(pixelRatio: 1.5);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        image.dispose();
        final dir = Directory('../.cache/task-close-review')
          ..createSync(recursive: true);
        await File('${dir.path}/$name.png')
            .writeAsBytes(data!.buffer.asUint8List());
      });
    }

    final creator = FakeTaskDetailRepository(
      view: buildView(status: TaskStatus.toBeClosed),
    );
    await pump(creator);
    expect(find.text('待验收'), findsWidgets);
    expect(find.text('接受'), findsNothing);
    expect(find.text('删除任务'), findsNothing);
    expect(find.text('编辑任务'), findsNothing);
    expect(find.text('申请验收'), findsNothing);
    expect(find.text('完成时间'), findsNothing);
    await capture('pending-creator');

    for (final accept in [true, false]) {
      final repo = FakeTaskDetailRepository(
        view: buildView(
          status: TaskStatus.toBeClosed,
          viewerRole: TaskViewerRole.strictSuperior,
        ),
      );
      await pump(repo);
      expect(find.text('接受'), findsOneWidget);
      expect(find.text('驳回'), findsOneWidget);
      await tester.ensureVisible(find.text('接受'));
      await tester.pumpAndSettle();
      if (accept) await capture('pending-reviewer');
      await tester.tap(find.text(accept ? '接受' : '驳回'));
      await tester.pumpAndSettle();
      expect(repo.view.status, accept ? TaskStatus.closed : TaskStatus.ongoing);
      expect(repo.view.completedAt != null, accept);
      expect(
        find.text(accept ? '已通过，任务已完成。' : '验收申请已驳回，任务恢复进行中。'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      if (accept) await capture('approved-closed');
    }
  });
}
