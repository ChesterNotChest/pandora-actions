import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pandora_actions/core/runtime/runtime_scope.dart';
import 'package:pandora_actions/field/field_app.dart';
import 'package:pandora_actions/field/navigation/field_shell.dart';
import 'package:pandora_actions/field/style/field_visual_style.dart';

import 'style_preview_support.dart';

const routeCases = <String, String>{
  'login': '/login',
  'home': '/',
  'calendar': '/calendar',
  'journal': '/journal',
  'ai': '/ai',
  'profile': '/profile',
  'notifications': '/notifications',
  'notificationDetail': '/notifications/1',
  'taskOverview': '/calendar/tasks',
  'taskCreate': '/task/new',
  'taskDetail': '/task/t1',
  'journalHistory': '/journal/history',
  'journalSubordinates': '/journal/subordinates',
  'journalHistoryDetail': '/journal/history/j1',
  'profileEdit': '/profile/edit',
  'profilePassword': '/profile/password',
  'calendarPersonalTopTasks': '/calendar/personal-top-tasks',
  'legacyJournalPersonalTopTasks': '/journal/personal-top-tasks',
  'personCalendar': '/people/p1/calendar',
  'taskOverviewPendingReview':
      '/calendar/tasks?status=PENDING_REVIEW&scope=visible',
  'customers': '/customers',
  'customerDetail': '/customers/1',
};
Future<void> pumpActualApp(
  WidgetTester tester,
  PreviewFixture f,
  String route, {
  String mode = 'light',
  FieldVisualStyle style = FieldVisualStyle.cheerful,
}) async {
  tester.view.physicalSize = mode == 'narrow'
      ? const Size(320, 844)
      : const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.platformBrightnessTestValue = mode == 'dark'
      ? Brightness.dark
      : Brightness.light;
  tester.platformDispatcher.textScaleFactorTestValue = mode == 'narrow'
      ? 1.5
      : 1;
  tester.view.padding = const FakeViewPadding(top: 24, bottom: 16);
  if (route == '/login') {
    await f.runtime.session.restore();
  } else {
    await f.runtime.session.login(username: 'preview', password: 'preview');
  }
  final controller = FieldVisualStyleController(style);
  addTearDown(controller.dispose);
  await tester.pumpWidget(
    RepaintBoundary(
      key: previewBoundary,
      child: RuntimeScope(
        handle: f.runtime,
        child: FieldApp(visualStyle: controller, dataSources: f.sources),
      ),
    ),
  );
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
  if (route != '/login' && route != '/') {
    final router = GoRouter.of(tester.element(find.byType(FieldShell)));
    router.go(route);
    for (var i = 0; i < 14; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }
}

void resetPreviewView(WidgetTester tester) {
  tester.view.reset();
  tester.platformDispatcher.clearPlatformBrightnessTestValue();
  tester.platformDispatcher.clearTextScaleFactorTestValue();
}
