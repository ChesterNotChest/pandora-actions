import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/field/features/daily_plans/daily_plans_controller.dart';
import 'package:pandora_actions/field/features/daily_plans/daily_plans_section.dart';
import 'package:pandora_actions/field/features/holiday/holiday_store.dart';

import 'support.dart';

Future<DailyPlansController> pumpDailySection(
  WidgetTester tester, {
  FakeDailyPlansRepository? repository,
  Size viewport = const Size(390, 844),
  double textScale = 1.0,
  ValueListenable<bool>? visibility,
  ValueListenable<int>? sessionGeneration,
  DateTime Function()? now,
  HolidayCalendarStore? holidayCalendarStore,
}) async {
  tester.view.physicalSize = viewport;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final controller = testController(
    repository: repository ?? FakeDailyPlansRepository(),
    now: now,
  );
  addTearDown(controller.dispose);
  Widget section() => DailyPlansSection(
    key: ValueKey<int>(sessionGeneration?.value ?? 0),
    controller: controller,
    businessTime: testBusinessTime,
    isVisible: visibility?.value ?? true,
    holidayCalendarStore: holidayCalendarStore,
  );
  Widget body = section();
  final List<Listenable> listenables = <Listenable>[
    ?visibility,
    ?sessionGeneration,
  ];
  if (listenables.isNotEmpty) {
    body = AnimatedBuilder(
      animation: Listenable.merge(listenables),
      builder: (BuildContext context, Widget? child) => section(),
    );
  }
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.fieldLight(),
      builder: (BuildContext context, Widget? child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child ?? const SizedBox.shrink(),
      ),
      home: Scaffold(
        body: SafeArea(
          child: Padding(padding: const EdgeInsets.all(8), child: body),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump(const Duration(milliseconds: 100));
  return controller;
}
