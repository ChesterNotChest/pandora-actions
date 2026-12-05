import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/field/features/notifications/notification_pages.dart';
import 'package:pandora_actions/field/features/notifications/notification_repository.dart';

NotificationItem _item({
  required int id,
  required String title,
  required String summary,
  required String event,
  required String resolution,
  required DateTime occurredAt,
  DateTime? readAt,
  bool canVisit = true,
  bool canProcess = false,
  String availability = 'AVAILABLE',
  String? targetName,
  String? processorName,
  DateTime? processedAt,
  String? reason,
}) => NotificationItem(
  id: id,
  title: title,
  summary: summary,
  occurredAt: occurredAt,
  eventType: event,
  resolution: resolution,
  readAt: readAt,
  canVisit: canVisit,
  canProcess: canProcess,
  availability: availability,
  targetId: canVisit ? 71 : null,
  targetType: canVisit ? 'TASK' : null,
  targetName: targetName,
  processorName: processorName,
  processedAt: processedAt,
  reason: reason,
);

void main() {
  testWidgets('交接处理返回列表后重新读取待处理集合', (tester) async {
    final repo = _ListRepository([
      _item(
        id: 1,
        title: '交接请求',
        summary: '请处理',
        event: 'TASK_HANDOVER_REQUESTED',
        resolution: 'OPEN',
        occurredAt: DateTime.utc(2026),
        canProcess: true,
      ),
    ]);
    addTearDown(repo.dispose);
    final router = GoRouter(
      initialLocation: '/notifications',
      routes: [
        GoRoute(
          path: '/notifications',
          builder: (_, _) => NotificationListPage(repository: repo),
        ),
        GoRoute(
          path: '/notifications/:notificationId',
          builder: (context, _) => Scaffold(
            body: TextButton(
              onPressed: () {
                repo.items.clear();
                context.pop();
              },
              child: const Text('处理完成'),
            ),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();
    expect(find.text('交接请求'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('notification-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('处理完成'));
    await tester.pumpAndSettle();
    expect(find.text('交接请求'), findsNothing);
    expect(repo.pageCalls, greaterThan(1));
    expect(await repo.unreadCount(), 0);
  });
  testWidgets('请求、关闭请求与结果按服务端时间混排且不使用旧任务三列表格', (tester) async {
    final repo = _ListRepository(<NotificationItem>[
      _item(
        id: 1,
        title: '审核请求',
        summary: '请处理这条审核请求',
        event: 'TASK_REVIEW_REQUESTED',
        resolution: 'OPEN',
        occurredAt: DateTime.utc(2026, 11, 3, 3),
        canProcess: true,
      ),
      _item(
        id: 2,
        title: '关闭请求',
        summary: '请确认这条关闭请求',
        event: 'TASK_CLOSE_REQUESTED',
        resolution: 'OPEN',
        occurredAt: DateTime.utc(2026, 11, 3, 2),
      ),
      _item(
        id: 3,
        title: '审核结果',
        summary: '这条任务审核通过了',
        event: 'TASK_REVIEW_APPROVED',
        resolution: 'APPROVED',
        occurredAt: DateTime.utc(2026, 11, 3, 1),
        processorName: '甲',
        processedAt: DateTime.utc(2026, 11, 3, 1),
        reason: '同意',
      ),
    ]);
    addTearDown(repo.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.fieldLight(),
        home: NotificationListPage(repository: repo),
      ),
    );
    await tester.pumpAndSettle();

    for (final title in <String>['审核请求', '关闭请求', '审核结果']) {
      expect(find.text(title), findsOneWidget, reason: title);
    }
    for (final summary in <String>['请处理这条审核请求', '请确认这条关闭请求', '这条任务审核通过了']) {
      expect(find.text(summary), findsOneWidget, reason: summary);
    }
    final double requestY = tester.getTopLeft(find.text('审核请求')).dy;
    final double closeY = tester.getTopLeft(find.text('关闭请求')).dy;
    final double resultY = tester.getTopLeft(find.text('审核结果')).dy;
    expect(requestY, lessThan(closeY), reason: '列表必须沿用仓库返回的服务端时间顺序，不按未读或待处理重排');
    expect(closeY, lessThan(resultY), reason: '列表必须沿用仓库返回的服务端时间顺序，不按未读或待处理重排');
    // 顶部筛选胶囊也有一个「待处理」，另两个是请求/关闭请求的状态。
    expect(find.text('待处理'), findsNWidgets(3));
    expect(find.text('已处理 · 同意'), findsOneWidget);
    expect(find.text('名字'), findsNothing);
    expect(find.text('标签'), findsNothing);
    expect(find.text('关联人'), findsNothing);
    expect(repo.reads, 0);
    expect(repo.pageCalls, 1);
    expect(repo.detailCalls, 0, reason: '列表不逐项请求详情或额外补入通知');
    expect(tester.takeException(), isNull);
  });

  testWidgets('本人已读的开放请求仍显示待处理且阅读不写处理状态', (tester) async {
    final repo = _ListRepository(<NotificationItem>[
      _item(
        id: 1,
        title: '已读但未处理的请求',
        summary: '正文仍可阅读',
        event: 'TASK_REVIEW_REQUESTED',
        resolution: 'OPEN',
        occurredAt: DateTime.utc(2026, 11, 3, 1),
        readAt: DateTime.utc(2026, 11, 3, 2),
        canProcess: true,
      ),
    ]);
    addTearDown(repo.dispose);
    final router = GoRouter(
      initialLocation: '/notifications',
      routes: <RouteBase>[
        GoRoute(
          path: '/notifications',
          builder: (_, _) => NotificationListPage(repository: repo),
        ),
        GoRoute(
          path: '/notifications/:notificationId',
          builder: (_, GoRouterState state) => NotificationDetailPage(
            repository: repo,
            id: int.parse(state.pathParameters['notificationId']!),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      MaterialApp.router(theme: AppTheme.fieldLight(), routerConfig: router),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('notification-unread-1')), findsNothing);
    // 顶部筛选胶囊 + 该条自己的待处理状态。
    expect(find.text('待处理'), findsNWidgets(2));

    await tester.tap(find.byKey(const ValueKey('notification-1')));
    await tester.pumpAndSettle();

    expect(find.byType(NotificationDetailPage), findsOneWidget);
    expect(find.textContaining('已读 · 待处理'), findsOneWidget);
    expect(find.textContaining('已处理'), findsNothing);
    expect(find.text('接受'), findsNothing);
    expect(find.text('驳回'), findsNothing);
    expect(find.text('前往处理'), findsOneWidget);
    expect(repo.reads, 0);

    router.pop();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('notification-unread-1')), findsNothing);
    expect(find.text('待处理'), findsNWidgets(2));
    expect(repo.reads, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('请求刷新只显示当前集合并保留结果读态', (tester) async {
    NotificationItem request(int id) => _item(
      id: id,
      title: '请求$id',
      summary: '开放审核请求$id',
      event: 'TASK_REVIEW_REQUESTED',
      resolution: 'OPEN',
      occurredAt: DateTime.utc(2026, 11, 3, 3),
      canProcess: true,
    );
    final result = _item(
      id: 2,
      title: '已读的历史结果',
      summary: '仍作为有效关联人可见的结果',
      event: 'TASK_REVIEW_APPROVED',
      resolution: 'APPROVED',
      occurredAt: DateTime.utc(2026, 11, 3, 1),
      readAt: DateTime.utc(2026, 11, 3, 2),
    );
    final repo = _ListRepository([request(1), result]);
    addTearDown(repo.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.fieldLight(),
        home: NotificationListPage(repository: repo),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('notification-unread-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('notification-unread-2')), findsNothing);

    // 后端已排除旧审核请求；结果仍在本人的当前可见集合。
    repo.items.removeWhere((item) => item.id == 1);
    await tester.drag(find.byType(ListView), const Offset(0, 500));
    await tester.pumpAndSettle();
    expect(find.text('请求1'), findsNothing);
    expect(find.text('已读的历史结果'), findsOneWidget);
    expect(find.byKey(const ValueKey('notification-unread-2')), findsNothing);

    // 后续已有开放请求关系时，下一次请求即可出现，无额外投递通道。
    repo.items.insert(0, request(3));
    await tester.drag(find.byType(ListView), const Offset(0, 500));
    await tester.pumpAndSettle();
    expect(find.text('请求3'), findsOneWidget);
    expect(find.text('请求1'), findsNothing);
    expect(find.text('已读的历史结果'), findsOneWidget);
    expect(find.byKey(const ValueKey('notification-unread-3')), findsOneWidget);
    expect(find.byKey(const ValueKey('notification-unread-2')), findsNothing);
    expect(repo.reads, 0);
    expect(repo.detailCalls, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('切换账号后旧列表迟到响应不能恢复旧通知', (tester) async {
    NotificationItem notice(int id, String title) => _item(
      id: id,
      title: title,
      summary: title,
      event: 'TASK_COMMENT_CREATED',
      resolution: 'NOT_REQUIRED',
      occurredAt: DateTime.utc(2026, 11, 3),
    );
    final pending = Completer<NotificationPageData>();
    final oldRepo = _ListRepository([], pendingPage: pending.future);
    final newRepo = _ListRepository([notice(2, '新账号通知')]);
    addTearDown(oldRepo.dispose);
    addTearDown(newRepo.dispose);
    Widget page(NotificationRepository repository) =>
        MaterialApp(home: NotificationListPage(repository: repository));
    await tester.pumpWidget(page(oldRepo));
    await tester.pump();
    expect(oldRepo.pageCalls, 1);
    await tester.pumpWidget(page(newRepo));
    await tester.pumpAndSettle();
    expect(find.text('新账号通知'), findsWidgets);
    pending.complete(NotificationPageData([notice(1, '旧账号私密通知')], true));
    await tester.pumpAndSettle();
    expect(find.text('旧账号私密通知'), findsNothing);
    expect(find.text('新账号通知'), findsWidgets);
    expect(oldRepo.reads, 0);
    expect(newRepo.reads, 0);
    expect(newRepo.pageCalls, 1);
    expect(tester.takeException(), isNull);
  });

  for (final cause in <String>['权限撤销', '部门归档']) {
    testWidgets('$cause 后通知列表清除旧条目且详情拒绝访问', (tester) async {
      final repo = _ListRepository(<NotificationItem>[
        _item(
          id: 1,
          title: '旧任务结果通知',
          summary: '旧任务结果正文',
          event: 'TASK_REVIEW_APPROVED',
          resolution: 'APPROVED',
          occurredAt: DateTime.utc(2026, 11, 3, 1),
          targetName: '原任务名称',
        ),
      ]);
      addTearDown(repo.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.fieldLight(),
          home: NotificationDetailPage(repository: repo, id: 1),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('旧任务结果正文'), findsOneWidget);
      expect(find.text('相关任务：原任务名称'), findsOneWidget);
      expect(repo.reads, 1);

      // 请求式接口在失权/归档后返回拒绝，不返回脱敏通知 DTO。
      repo.items.clear();
      repo.detailFailure = AppFailure.forbidden();
      await tester.drag(find.byType(ListView), const Offset(0, 500));
      await tester.pumpAndSettle();
      expect(find.text('旧任务结果通知'), findsNothing);
      expect(find.text('旧任务结果正文'), findsNothing);
      expect(find.textContaining('原任务名称'), findsNothing);
      expect(find.text('相关内容已不可用'), findsNothing);
      expect(find.textContaining('已读 ·'), findsNothing);
      expect(find.text('查看任务'), findsNothing);
      expect(find.text('前往处理'), findsNothing);
      expect(find.text('重试'), findsOneWidget);
      expect(repo.reads, 1, reason: '拒绝读取时不能继续标读');

      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          theme: AppTheme.fieldLight(),
          home: NotificationListPage(repository: repo),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('暂无通知'), findsOneWidget);
      expect(find.text('旧任务结果通知'), findsNothing);
      expect(await repo.unreadCount(), 0);
      expect(tester.takeException(), isNull);
    });
  }
}

class _ListRepository extends NotificationRepository {
  _ListRepository(this.items, {this.pendingPage});

  final Future<NotificationPageData>? pendingPage;

  final List<NotificationItem> items;
  int reads = 0;
  int pageCalls = 0, detailCalls = 0;
  AppFailure? detailFailure;

  @override
  Future<NotificationPageData> page(
    int page, {
    NotificationInboxFilter filter = NotificationInboxFilter.all,
    NotificationCategory category = NotificationCategory.all,
    bool conditional = false,
  }) async {
    pageCalls++;
    if (pendingPage != null) return pendingPage!;
    return NotificationPageData(List.of(items), true);
  }

  @override
  Future<NotificationItem> detail(int id) async {
    detailCalls++;
    if (detailFailure != null) throw detailFailure!;
    return items.singleWhere((NotificationItem item) => item.id == id);
  }

  @override
  Future<int> unreadCount() async =>
      items.where((NotificationItem item) => item.unread).length;

  @override
  Future<void> markRead(int id) async {
    reads++;
  }

  @override
  Future<void> markUnread(int id) async {}

  @override
  Future<void> delete(int id) async {}
}
