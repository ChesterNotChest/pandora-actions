import 'package:pandora_actions/core/people_lookup/people_lookup_page.dart';
import 'package:pandora_actions/core/people_lookup/people_lookup_repository.dart';
import 'package:pandora_actions/field/features/task_detail/task_detail_models.dart';

import '../task_detail/fakes.dart' as detail;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/notifications/notification_pages.dart';
import 'package:pandora_actions/field/features/notifications/notification_repository.dart';
import 'package:pandora_actions/field/style/field_visual_style.dart';

import 'style_preview_support.dart';

Future<void> mountNotifications(
  WidgetTester tester,
  PreviewFixture f,
  ValueNotifier<FieldVisualStyle> style,
) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  await tester.pumpWidget(
    ValueListenableBuilder<FieldVisualStyle>(
      valueListenable: style,
      child: RepaintBoundary(
        key: previewBoundary,
        child: NotificationListPage(repository: f.notifications),
      ),
      builder: (context, value, child) =>
          MaterialApp(theme: value.theme(Brightness.light), home: child),
    ),
  );
  await tester.pumpAndSettle();
}

class _PermissionPeople implements PeopleLookupRepository {
  @override
  Future<List<PeopleLookupRow>> load(
    PeopleLookupLocation location, {
    required String keyword,
    required PeopleLookupScope scope,
  }) async => [
    PeopleLookupRow.person(
      const LookupPerson(
        id: 'allowed',
        name: '可查看员工',
        username: 'allowed',
        position: '员工',
      ),
    ),
    PeopleLookupRow.person(
      const LookupPerson(
        id: 'gray',
        name: '灰显员工',
        username: 'gray',
        position: '员工',
        canViewBusiness: false,
      ),
    ),
  ];
  @override
  void invalidate() {}
}

void main() {
  testWidgets('双风格首页任务保留真实栏目标签顺序状态与权限', (tester) async {
    for (final style in FieldVisualStyle.values) {
      final f = PreviewFixture();
      addTearDown(f.dispose);
      await pumpPreview(
        tester,
        f,
        'home',
        theme: style.theme(Brightness.light),
      );
      expect(find.text('小林，早上好'), findsOneWidget);
      expect(find.text('每日事项'), findsOneWidget);
      expect(find.text('事件纪'), findsOneWidget);
      expect(find.text('任务看板'), findsOneWidget);
      expect(find.text('今日安排'), findsNothing);
      expect(find.text('今日日志'), findsNothing);
      expect(f.home.goalsCalls, 1);
      expect(f.home.companyTaskCalls, 1);
      await pumpPreview(
        tester,
        f,
        'tasks',
        theme: style.theme(Brightness.light),
      );
      expect(f.tasks.scopeCalls.last.name, 'mine');
      expect(f.tasks.statusCalls.last, TaskStatus.values.toSet());
      final rows = await f.tasks.read(0);
      expect(rows.items.first.tags.map((e) => e.id), [1, 2]);
      expect(rows.items.first.tags.first.hex, '#73A985');
      expect(rows.items[1].status, TaskStatus.pendingReview);
      expect(find.text('待审核任务 2'), findsOneWidget);
      // 风格变化不扩大详情编辑权限。
      await pumpPreview(
        tester,
        f,
        'detail',
        theme: style.theme(Brightness.light),
      );
      await tester.scrollUntilVisible(
        find.text('编辑任务'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('编辑任务'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      f.detailRepo.view = detail.buildView(viewerRole: TaskViewerRole.other);
      await pumpPreview(
        tester,
        f,
        'detail',
        theme: style.theme(Brightness.light),
      );
      expect(find.text('编辑任务'), findsNothing);
      expect(find.text('删除任务'), findsNothing);
      var opened = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: style.theme(Brightness.light),
          home: PeopleLookupPage(
            repository: _PermissionPeople(),
            onPersonTap: (_) => opened++,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final gray = find.byKey(const ValueKey('people-lookup-person:gray'));
      final allowed = find.byKey(
        const ValueKey('people-lookup-person:allowed'),
      );
      expect(tester.widget<ListTile>(gray).onTap, isNull);
      expect(tester.widget<ListTile>(allowed).onTap, isNotNull);
      final graySurface = tester.widget<Material>(
        find.ancestor(of: gray, matching: find.byType(Material)).first,
      );
      expect(graySurface.color, const Color(0xFFF0F0F0));
      expect(
        tester.widget<Text>(find.text('灰显员工')).style!.color,
        style == FieldVisualStyle.classic
            ? const Color(0xFF757575)
            : style.theme(Brightness.light).extension<AppColors>()!.inkMuted,
      );
      await tester.tap(find.text('灰显员工'));
      await tester.pump();
      expect(opened, 0);
      await tester.tap(find.text('可查看员工'));
      await tester.pump();
      expect(opened, 1);
      expect(find.textContaining('无权限'), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
    }
    addTearDown(tester.view.reset);
  });
  testWidgets('双风格通知保留后端读状态处理灰显与滑动动作', (tester) async {
    addTearDown(tester.view.reset);
    final f = PreviewFixture();
    addTearDown(f.dispose);
    // 模拟他人已处理，本人尚未读；红点仍必须存在。
    f.notifications.read.remove(4);
    final style = ValueNotifier(FieldVisualStyle.cheerful);
    addTearDown(style.dispose);
    await mountNotifications(tester, f, style);
    for (final next in [FieldVisualStyle.classic, FieldVisualStyle.cheerful]) {
      final loads = f.notifications.loads, writes = f.notifications.writes;
      style.value = next;
      await tester.pumpAndSettle();
      expect(f.notifications.loads, loads);
      expect(f.notifications.writes, writes);
      expect(
        find.byKey(const ValueKey('notification-unread-1')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('notification-unread-2')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('notification-unread-3')), findsNothing);
      expect(
        find.byKey(const ValueKey('notification-unread-4')),
        findsOneWidget,
      );
      final title = tester.widget<Text>(find.text('任务验收申请已处理'));
      final colors = next.theme(Brightness.light).extension<AppColors>()!;
      expect(
        title.style!.color,
        next == FieldVisualStyle.classic ? Colors.grey : colors.inkMuted,
      );
      expect(find.text('5分钟前'), findsOneWidget);
      expect(find.text('全部'), findsOneWidget);
      expect(find.text('未读'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('notification-filter-pending')),
        findsOneWidget,
      );
    }
    final row = find.byKey(const ValueKey('notification-3'));
    await tester.drag(row, const Offset(-240, 0));
    await tester.pumpAndSettle();
    final unread = find.widgetWithText(TextButton, '设为未读');
    final delete = find.widgetWithText(TextButton, '删除');
    expect(unread, findsOneWidget);
    expect(delete, findsOneWidget);
    expect(find.byType(VerticalDivider), findsOneWidget);
    final button = tester.widget<TextButton>(unread);
    final bg = button.style!.backgroundColor!.resolve({});
    expect(
      bg,
      FieldVisualStyle.cheerful.theme(Brightness.light).colorScheme.surface,
    );
    await savePreview(tester, 'notifications-swipe', folder: 'current');
    await tester.tap(unread);
    await tester.pumpAndSettle();
    expect(f.notifications.writes, 1);
    expect(find.byKey(const ValueKey('notification-unread-3')), findsOneWidget);
    await tester.drag(row, const Offset(-240, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, '删除'));
    await tester.pumpAndSettle();
    expect(f.notifications.writes, 2);
    expect(find.byKey(const ValueKey('notification-3')), findsNothing);
    expect(f.notifications.hidden, {3});
    await tester.tap(find.byKey(const ValueKey('notification-filter-unread')));
    await tester.pumpAndSettle();
    expect(f.notifications.filter, NotificationInboxFilter.unread);
    expect(f.notifications.writes, 2);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
