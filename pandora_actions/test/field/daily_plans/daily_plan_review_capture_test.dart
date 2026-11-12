import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/field/features/daily_plans/daily_plan_editor_sheet.dart';
import 'package:pandora_actions/field/features/daily_plans/daily_plan_models.dart';

import 'support.dart';

void main() {
  setUpAll(() async {
    final font = FontLoader('NotoSansSC')
      ..addFont(rootBundle.load('assets/fonts/NotoSansSC-VF.ttf'));
    await font.load();
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
  });
  testWidgets('记录跨天事项编辑界面', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final controller = testController();
    addTearDown(controller.dispose);
    final plan = DailyPlan(
      id: 1,
      content: '项目评审与跟进',
      startInstant: testBusinessTime.toInstant(
        DateTime.utc(2026, 11, 5, 14, 30),
      ),
      endInstant: testBusinessTime.toInstant(DateTime.utc(2026, 11, 7, 17, 45)),
    );
    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          theme: AppTheme.fieldLight(),
          home: Scaffold(
            body: Center(
              child: DailyPlanEditorSheet(
                controller: controller,
                businessTime: testBusinessTime,
                plan: plan,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await boundary.toImage();
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final output = File('build/daily-task-log-review/editor.png');
      await output.parent.create(recursive: true);
      await output.writeAsBytes(bytes!.buffer.asUint8List());
      image.dispose();
    });
  });
}
