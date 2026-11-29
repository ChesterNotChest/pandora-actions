import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/field/features/task_detail/task_detail_body.dart';
import 'package:pandora_actions/field/features/task_detail/task_detail_models.dart';

import 'fakes.dart';
import 'task_detail_handover_test.dart' show HandoverFake;

void main() {
  testWidgets('交接交互截图（模拟数据）', (tester) async {
    final font = FontLoader('NotoSansSC')
      ..addFont(rootBundle.load('assets/fonts/NotoSansSC-VF.ttf'));
    await font.load();
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    final repo = HandoverFake(
      buildView(
        name: '项目评审与跟进',
        responsible: const TaskPerson(id: 'u1', name: '张一'),
      ),
    );
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.fieldLight(),
          home: TaskDetailBody(
            taskId: 't1',
            repository: repo,
            assigneeDirectory: FakeAssigneeDirectory(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    Future<void> capture(String name) async {
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 2);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        final output = File('build/handover-review/$name.png');
        await output.parent.create(recursive: true);
        await output.writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }

    await tester.ensureVisible(find.text('申请交接'));
    await tester.pumpAndSettle();
    await capture('01-request');
    await tester.tap(find.text('申请交接'));
    await tester.pumpAndSettle();
    await capture('02-select');
    await tester.tap(find.text('李二'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('确认'));
    await tester.pumpAndSettle();
    await capture('03-confirm');
    await tester.tap(find.text('确认'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 700));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('交接审核中'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 220));
    await tester.pumpAndSettle();
    await capture('04-pending');
    repo.view = repo.view.copyWith(
      viewerRole: TaskViewerRole.strictSuperior,
      handover: const TaskHandover(
        id: 3,
        target: TaskPerson(id: 'u2', name: '李二'),
        reviewEligible: true,
      ),
    );
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.fieldLight(),
          home: TaskDetailBody(
            key: const ValueKey('review'),
            taskId: 't1',
            repository: repo,
            assigneeDirectory: FakeAssigneeDirectory(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('同意交接'));
    await tester.pumpAndSettle();
    await capture('05-review');
    await tester.tap(find.text('驳回交接'));
    await tester.pumpAndSettle();
    await capture('06-reject-confirm');
  });
}
