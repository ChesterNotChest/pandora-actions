import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pandora_actions/core/api/backend_api.dart';
import 'package:pandora_actions/core/auth/auth.dart';
import 'package:pandora_actions/core/runtime/client_endpoint.dart';
import 'package:pandora_actions/core/runtime/runtime_scope.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/api/backend_api_field_api.dart';
import 'package:pandora_actions/field/api/field_data_sources.dart';
import 'package:pandora_actions/field/features/task_overview/task_overview_page.dart';
import 'package:pandora_actions/field/features/notifications/notification_pages.dart';
import 'package:pandora_actions/field/features/notifications/notification_task_page.dart';
import 'package:pandora_actions/field/field_app.dart';
import 'package:pandora_actions/field/navigation/field_routes.dart';
import 'package:pandora_actions/field/pages/field_home_page.dart';
import 'package:pandora_actions/field/pages/field_task_detail_page.dart';

import '../../api_field/support.dart';
import '../navigation/support/field_auth_harness.dart';

/// 生产装配下通知入口、会话边界及原任务总表回归。
/// HTTP 替身不替换页面、路由或数据适配器。
void main() {
  testWidgets('通知实际返回链：列表、详情、任务、详情、列表、首页并更新已读', (tester) async {
    final backend = _ReviewBackend(pendingTotal: 1)
      ..notification = _notification();
    final app = _ReviewApp(backend);
    addTearDown(app.dispose);
    await app.pumpSignedIn(tester);
    await tester.tap(_bell);
    await _pumpUntil(tester, () => find.text('通知测试事件').evaluate().isNotEmpty);
    expect(
      backend.requests.where(
        (r) => r.method == 'PUT' && r.url.path.endsWith('/read'),
      ),
      isEmpty,
    );
    await tester.tap(find.text('通知测试事件'));
    await _pumpUntil(
      tester,
      () => find.byType(NotificationDetailPage).evaluate().isNotEmpty,
    );
    await _pumpUntil(tester, () => backend.notification?['readAt'] != null);
    await pumpFrames(tester, frames: 5);
    await tester.ensureVisible(find.text('查看任务'));
    await tester.tap(find.text('查看任务'));
    await _pumpUntil(
      tester,
      () => find.byType(NotificationTaskPage).evaluate().isNotEmpty,
    );
    await _pumpUntil(tester, () => find.text('待审核内容').evaluate().isNotEmpty);
    expect(find.text('同意'), findsNothing);
    expect(find.text('接受'), findsNothing);
    expect(find.text('驳回'), findsNothing);
    final router = GoRouter.of(
      tester.element(find.byType(NotificationTaskPage)),
    );
    router.pop();
    await pumpFrames(tester, frames: 8);
    expect(find.byType(NotificationDetailPage), findsOneWidget);
    expect(find.textContaining('已读 · 查看通知'), findsOneWidget);
    router.pop();
    await pumpFrames(tester, frames: 8);
    expect(find.byType(NotificationListPage), findsOneWidget);
    router.pop();
    await _pumpUntil(
      tester,
      () =>
          _bell.evaluate().isNotEmpty && _bellTooltip(tester).contains('0 条未读'),
    );
    expect(find.byType(FieldHomePage), findsOneWidget);
  });

  testWidgets('通知未知目标类型无跳转入口；退出清除详情', (tester) async {
    final backend = _ReviewBackend(pendingTotal: 1)
      ..notification = {..._notification(), 'targetType': 'UNKNOWN'};
    final app = _ReviewApp(backend);
    addTearDown(app.dispose);
    await app.pumpSignedIn(tester);
    final router = GoRouter.of(tester.element(find.byType(FieldHomePage)));
    router.go('/notifications/101');
    await _pumpUntil(tester, () => find.text('查看任务').evaluate().isNotEmpty);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    expect(backend.taskDetailRequests, isEmpty);
    await app.runtime.session.logout();
    await pumpFrames(tester, frames: 8);
    expect(find.text('通知测试事件'), findsNothing);
    expect(find.byType(NotificationDetailPage), findsNothing);
  });

  testWidgets('通知来源深链目标不匹配不能降级为普通详情', (tester) async {
    final backend = _ReviewBackend(pendingTotal: 1)
      ..notification = _notification();
    final app = _ReviewApp(backend);
    addTearDown(app.dispose);
    await app.pumpSignedIn(tester);
    final router = GoRouter.of(tester.element(find.byType(FieldHomePage)));
    router.go('${FieldRoutes.taskDetailPath('72')}?notificationId=101');
    await pumpFrames(tester, frames: 12);
    expect(backend.taskDetailRequests, isEmpty);
    expect(find.text('待审核内容'), findsNothing);
    expect(tester.takeException(), isNull);
  });
  testWidgets('首页读取本人未读数，铃铛打开通知列表而非任务总表', (tester) async {
    final backend = _ReviewBackend(pendingTotal: 3);
    final app = _ReviewApp(backend);
    addTearDown(app.dispose);
    await app.pumpSignedIn(tester);
    await _pumpUntil(tester, () => backend.probeCalls >= 1);
    expect(
      backend.probeRequests.last.url.path,
      '/api/notifications/unread-count',
    );
    expect(backend.taskDetailRequests, isEmpty);
    expect(_bellEnabled(tester), isTrue);
    expect(_bellTooltip(tester), contains('3 条未读'));
    await tester.tap(_bell);
    await _pumpUntil(tester, () => find.text('暂无通知').evaluate().isNotEmpty);
    expect(find.byType(TaskOverviewPage), findsNothing);
    expect(backend.listCalls, 0);
    expect(
      backend.requests.any(
        (r) =>
            r.url.path == '/api/tasks' && r.url.queryParameters['size'] == '1',
      ),
      isFalse,
    );
  });

  testWidgets('无未读时铃铛仍可进入通知历史或真实空态', (tester) async {
    final backend = _ReviewBackend(pendingTotal: 0);
    final app = _ReviewApp(backend);
    addTearDown(app.dispose);
    await app.pumpSignedIn(tester);
    await _pumpUntil(tester, () => backend.probeCalls >= 1);

    expect(_bellEnabled(tester), isTrue);
    expect(_bellTooltip(tester), contains('0 条未读'));
    await tester.tap(_bell);
    await _pumpUntil(tester, () => find.text('暂无通知').evaluate().isNotEmpty);

    expect(find.byType(NotificationListPage), findsOneWidget);
    expect(find.byType(TaskOverviewPage), findsNothing);
  });

  testWidgets('审核上下文预选请求状态并保留全部可见范围', (tester) async {
    final backend = _ReviewBackend(pendingTotal: 3);
    final app = _ReviewApp(backend);
    addTearDown(app.dispose);
    await app.pumpSignedIn(tester);
    final router = GoRouter.of(tester.element(find.byType(FieldHomePage)));
    router.go(
      '${FieldRoutes.taskOverview}?scope=visible&status=PENDING_REVIEW&status=TO_BE_CLOSED',
    );
    await _pumpUntil(tester, () => backend.listCalls >= 1);
    await pumpFrames(tester, frames: 4);
    final list = backend.listRequests.last;
    expect(list.url.queryParametersAll['status'], [
      'PENDING_REVIEW',
      'TO_BE_CLOSED',
    ]);
    expect(list.url.queryParameters['mineOnly'], 'false');
    expect(list.url.queryParameters['personalOrder'], 'true');
    expect(list.url.queryParameters.containsKey('associatedOnly'), isFalse);
    expect(list.url.queryParameters.keys.toSet(), {
      'status',
      'page',
      'size',
      'mineOnly',
      'personalOrder',
    });
    expect(find.byKey(const ValueKey('scope-dropdown')), findsOneWidget);
    for (final status in TaskStatus.values) {
      expect(
        _statusSelected(tester, status),
        status == TaskStatus.pendingReview || status == TaskStatus.toBeClosed,
      );
    }
  });

  testWidgets('普通打开任务总表仍默认全选，不携带 status 查询', (WidgetTester tester) async {
    final _ReviewBackend backend = _ReviewBackend(pendingTotal: 1);
    final _ReviewApp app = _ReviewApp(backend);
    addTearDown(app.dispose);

    await app.pumpSignedIn(tester);
    final GoRouter router = GoRouter.of(
      tester.element(find.byType(FieldHomePage, skipOffstage: false)),
    );
    router.go(FieldRoutes.taskOverview);
    await _pumpUntil(
      tester,
      () => backend.listCalls >= 1,
      reason: '普通打开总表应发起首次列表读取',
    );
    await pumpFrames(tester, frames: 4);

    expect(find.byType(TaskOverviewPage), findsOneWidget);
    for (final TaskStatus status in TaskStatus.values) {
      expect(_statusSelected(tester, status), isTrue, reason: status.name);
    }
    final http.Request list = backend.listRequests.last;
    expect(list.url.queryParameters.containsKey('status'), isFalse);
    expect(list.url.queryParameters['page'], '0');
    expect(
      list.url.queryParameters['mineOnly'],
      'true',
      reason: '日历入口默认我的任务，只显示我创建或我关联的任务',
    );
    expect(
      list.url.queryParameters.containsKey('eventType'),
      isFalse,
      reason: '现行任务契约已移除事件类型筛选，不追加该参数',
    );
    expect(
      find.byKey(const ValueKey('scope-dropdown')),
      findsNothing,
      reason: '普通任务列表固定我的任务，不提供扩大到全部可见的入口',
    );
    expect(find.textContaining('全部可见'), findsNothing);
  });

  testWidgets('pendingPreset_knownAndUnknown_keepsKnownOnly', (
    WidgetTester tester,
  ) async {
    final _ReviewBackend backend = _ReviewBackend(pendingTotal: 0);
    final _ReviewApp app = _ReviewApp(backend);
    addTearDown(app.dispose);

    await app.pumpSignedIn(tester);
    final GoRouter router = GoRouter.of(
      tester.element(find.byType(FieldHomePage, skipOffstage: false)),
    );
    router.go(
      '${FieldRoutes.taskOverview}?status=NOT_A_STATUS&status=PENDING_REVIEW',
    );
    await _pumpUntil(
      tester,
      () => backend.listCalls >= 1,
      reason: '已知状态与未知状态混合时仍应发起读取',
    );
    await pumpFrames(tester, frames: 4);

    expect(_statusSelected(tester, TaskStatus.pendingReview), isTrue);
    for (final TaskStatus other in TaskStatus.values.where(
      (TaskStatus status) => status != TaskStatus.pendingReview,
    )) {
      expect(_statusSelected(tester, other), isFalse, reason: other.name);
    }
    final http.Request list = backend.listRequests.last;
    expect(list.url.queryParametersAll['status'], <String>['PENDING_REVIEW']);
    expect(
      list.url.queryParameters['mineOnly'],
      'true',
      reason: '未知状态不改变默认范围，也不扩大或缩小授权集合',
    );
  });

  testWidgets('pendingPreset_unknownStatusFallsBackToAll', (
    WidgetTester tester,
  ) async {
    final _ReviewBackend backend = _ReviewBackend(pendingTotal: 0);
    final _ReviewApp app = _ReviewApp(backend);
    addTearDown(app.dispose);

    await app.pumpSignedIn(tester);
    final GoRouter router = GoRouter.of(
      tester.element(find.byType(FieldHomePage, skipOffstage: false)),
    );
    router.go('${FieldRoutes.taskOverview}?status=NOT_A_STATUS');
    await _pumpUntil(
      tester,
      () => backend.listCalls >= 1,
      reason: '未知状态也应发起首次全选读取',
    );
    await pumpFrames(tester, frames: 4);

    for (final TaskStatus status in TaskStatus.values) {
      expect(_statusSelected(tester, status), isTrue, reason: status.name);
    }
    final http.Request list = backend.listRequests.last;
    expect(list.url.queryParameters.containsKey('status'), isFalse);
  });

  testWidgets('加载中、真实空结果、失败三种状态可区分且失败不当成 0', (WidgetTester tester) async {
    final Completer<http.Response> loadingGate = Completer<http.Response>();
    final _ReviewBackend loading = _ReviewBackend(pendingTotal: 0)
      ..onProbe = (_) => loadingGate.future;
    final _ReviewApp loadingApp = _ReviewApp(loading);
    addTearDown(loadingApp.dispose);

    await loadingApp.pumpSignedIn(tester);
    await _pumpUntil(tester, () => loading.probeCalls >= 1);
    expect(_bellEnabled(tester), isTrue);
    expect(
      _bellTooltip(tester),
      contains('正在读取未读通知'),
      reason: '未返回时说明正在检查，不伪装成暂无或不可用',
    );
    loadingGate.complete(_probeResponse(0));
    await pumpFrames(tester, frames: 3);

    final _ReviewBackend empty = _ReviewBackend(pendingTotal: 0);
    final _ReviewApp emptyApp = _ReviewApp(empty);
    addTearDown(emptyApp.dispose);
    await emptyApp.pumpSignedIn(tester);
    await _pumpUntil(tester, () => empty.probeCalls >= 1);
    expect(_bellEnabled(tester), isTrue);
    expect(_bellTooltip(tester), contains('0 条未读'));

    final _ReviewBackend failed = _ReviewBackend(pendingTotal: 0)
      ..onProbe = (_) async =>
          errorResponse(503, code: 'FAILED', message: '服务暂时不可用，请稍后重试。');
    final _ReviewApp failedApp = _ReviewApp(failed);
    addTearDown(failedApp.dispose);
    await failedApp.pumpSignedIn(tester);
    await _pumpUntil(tester, () => failed.probeCalls >= 1);
    expect(_bellEnabled(tester), isTrue);
    expect(_bellTooltip(tester), contains('暂未更新'));
    expect(_bellTooltip(tester), contains('刷新'), reason: '失败应给普通用户简洁的重试提示');
    expect(
      _bellTooltip(tester),
      isNot(contains('0 条未读')),
      reason: '失败不是 0 条待审核',
    );
  });

  testWidgets('下拉刷新重新读取通知未读数', (tester) async {
    final backend = _ReviewBackend(pendingTotal: 3);
    final app = _ReviewApp(backend);
    addTearDown(app.dispose);
    await app.pumpSignedIn(tester);
    await _pumpUntil(tester, () => _bellTooltip(tester).contains('3 条未读'));
    backend.pendingTotal = 0;
    final frame = tester.widget<FieldPageFrame>(find.byType(FieldPageFrame));
    await frame.onRefresh!();
    await _pumpUntil(tester, () => _bellTooltip(tester).contains('0 条未读'));
    expect(backend.probeCalls, greaterThanOrEqualTo(2));
    expect(_bellEnabled(tester), isTrue);
  });

  testWidgets('pendingPreset_visibleList_returnsHome', (
    WidgetTester tester,
  ) async {
    final _ReviewBackend backend = _ReviewBackend(pendingTotal: 2);
    final _ReviewApp app = _ReviewApp(backend);
    addTearDown(app.dispose);

    await app.pumpSignedIn(tester);
    await _pumpUntil(tester, () => backend.probeCalls >= 1);
    expect(_bellEnabled(tester), isTrue);

    GoRouter.of(tester.element(find.byType(FieldHomePage))).push(
      '${FieldRoutes.taskOverview}?scope=visible&status=PENDING_REVIEW&status=TO_BE_CLOSED',
    );
    await _pumpUntil(tester, () => backend.listCalls >= 1);
    await pumpFrames(tester, frames: 4);
    expect(find.byType(TaskOverviewPage), findsOneWidget);
    expect(find.text('待审核任务 71'), findsOneWidget);
    expect(find.text('搜索任务、关联人姓名/账号/拼音/电话'), findsOneWidget);
    expect(_statusSelected(tester, TaskStatus.pendingReview), isTrue);

    expect(backend.listRequests.last.url.queryParameters['page'], '0');
    expect(backend.listRequests.last.url.queryParameters['mineOnly'], 'false');
    for (final label in ['首页', '视图', '日志', 'AI 分析', '我的']) {
      expect(find.text(label), findsNothing);
    }

    // 详情返回总表：总表按当前筛选重新读取，再返回首页时首页也重新探针。
    await tester.ensureVisible(find.byKey(const ValueKey('71')));
    await tester.tap(find.byKey(const ValueKey('71')));
    await _pumpUntil(
      tester,
      () => find.byType(FieldTaskDetailPage).evaluate().isNotEmpty,
      reason: '应打开既有任务详情页',
    );
    await _pumpUntil(
      tester,
      () => find.text('待审核内容').evaluate().isNotEmpty,
      reason: '详情应显示真实任务内容',
    );
    GoRouter.of(tester.element(find.byType(FieldTaskDetailPage))).pop();
    await _pumpUntil(
      tester,
      () => backend.listCalls >= 2,
      reason: '详情返回总表应重新读取',
    );
    expect(find.byType(TaskOverviewPage), findsOneWidget);

    backend.pendingTotal = 0;
    await tester.tap(find.byTooltip('返回上一页'));
    await _pumpUntil(
      tester,
      () => backend.probeCalls >= 2,
      reason: '从总表返回后应重新判定待审核资格',
    );
    await _pumpUntil(tester, () => _bellTooltip(tester).contains('0 条未读'));
    expect(find.byType(FieldHomePage), findsOneWidget);
    expect(_bellTooltip(tester), contains('0 条未读'));
    for (final label in ['首页', '视图', '日志', 'AI 分析', '我的']) {
      expect(find.text(label), findsOneWidget);
    }
  });

  testWidgets('账号切换后旧账号迟到响应不能启用新账号铃铛', (WidgetTester tester) async {
    final Completer<http.Response> accountAProbe = Completer<http.Response>();
    final _ReviewBackend backend = _ReviewBackend(pendingTotal: 0);
    backend.onProbe = (http.Request request) {
      if (request.headers['Authorization'] == 'Bearer token-a-1') {
        return accountAProbe.future;
      }
      return Future<http.Response>.value(_probeResponse(0));
    };
    final _ReviewApp app = _ReviewApp(
      backend,
      authRepository: _TwoAccountAuthRepository(),
    );
    addTearDown(app.dispose);

    await app.pumpSignedOut(tester);
    await app.runtime.session.login(username: 'a', password: 'secret');
    await _pumpUntil(
      tester,
      () => backend.hasProbeFor('Bearer token-a-1'),
      reason: '账号 A 登录后应读取自己的待审核资格',
    );

    await app.runtime.session.logout();
    await pumpFrames(tester, frames: 4);
    await app.runtime.session.login(username: 'b', password: 'secret');
    await _pumpUntil(
      tester,
      () => backend.hasProbeFor('Bearer token-b-2'),
      reason: '账号 B 登录后应读取自己的待审核资格',
    );
    expect(_bellEnabled(tester), isTrue);

    accountAProbe.complete(_probeResponse(9));
    await pumpFrames(tester, frames: 4);
    expect(_bellTooltip(tester), contains('0 条未读'), reason: 'A 的迟到数字不能覆盖 B');
    expect(tester.takeException(), isNull);
  });

  testWidgets('bell_visibleButNotReviewable_doesNotGrantReviewActions', (
    WidgetTester tester,
  ) async {
    final _ReviewBackend backend = _ReviewBackend(pendingTotal: 1);
    final _ReviewApp app = _ReviewApp(backend);
    addTearDown(app.dispose);

    await app.pumpSignedIn(tester);
    await _pumpUntil(tester, () => backend.probeCalls >= 1);
    expect(_bellEnabled(tester), isTrue);
    GoRouter.of(tester.element(find.byType(FieldHomePage)))
        .push('${FieldRoutes.taskOverview}?status=PENDING_REVIEW');
    await _pumpUntil(tester, () => backend.listCalls >= 1);
    await pumpFrames(tester, frames: 4);

    // 总表复用既有列表和筛选，不因资格探针为正数就新增审核控件。
    expect(find.text('一键同意'), findsNothing);
    expect(find.text('驳回'), findsNothing);
    await tester.ensureVisible(find.byKey(const ValueKey('71')));
    await tester.tap(find.byKey(const ValueKey('71')));
    await _pumpUntil(
      tester,
      () => find.text('待审核内容').evaluate().isNotEmpty,
      reason: '详情应显示真实任务内容',
    );
    // 当前用户不是创建者也不是严格上级；详情按既有权限只显示合法动作。
    expect(find.text('接受'), findsNothing);
    expect(find.text('驳回'), findsNothing);
  });

  testWidgets('兼容审核上下文审核通过后返回总表移除记录并保留真实空态', (tester) async {
    tester.view.physicalSize = const Size(1000, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final backend = _ReviewBackend(pendingTotal: 1)..reviewEligible = true;
    final app = _ReviewApp(
      backend,
      authRepository: _TwoAccountAuthRepository(userId: '42'),
    );
    addTearDown(app.dispose);
    await app.pumpSignedIn(tester);
    GoRouter.of(tester.element(find.byType(FieldHomePage))).push(
      '${FieldRoutes.taskOverview}?scope=visible&status=PENDING_REVIEW&status=TO_BE_CLOSED',
    );
    await _pumpUntil(tester, () => backend.listCalls >= 1);
    await pumpFrames(tester, frames: 4);
    await tester.tap(find.byKey(const ValueKey('71')));
    await _pumpUntil(tester, () => find.text('接受').evaluate().isNotEmpty);
    await tester.tap(find.text('接受'));
    await _pumpUntil(tester, () => backend.listEmpty);
    await pumpFrames(tester, frames: 5);
    GoRouter.of(tester.element(find.byType(FieldTaskDetailPage))).pop();
    await _pumpUntil(tester, () => backend.listCalls >= 2);
    await pumpFrames(tester, frames: 5);
    expect(find.text('暂无符合筛选条件的任务。'), findsOneWidget);
    final frame = tester.widget<FieldPageFrame>(find.byType(FieldPageFrame));
    expect(frame.onRefresh, isNotNull);
    await frame.onRefresh!();
    expect(backend.listCalls, 3);
    expect(find.text('重试'), findsNothing);
    expect(find.byKey(const ValueKey('71')), findsNothing);
    expect(backend.listRequests.last.url.queryParametersAll['status'], [
      'PENDING_REVIEW',
      'TO_BE_CLOSED',
    ]);
    expect(backend.listRequests.last.url.queryParameters['mineOnly'], 'false');
    expect(backend.listRequests.last.url.queryParameters['page'], '0');
  });

  testWidgets('预选待审核后真实为空仍显示空态，失败可重试且保留筛选', (WidgetTester tester) async {
    final _ReviewBackend emptyBackend = _ReviewBackend(pendingTotal: 1)
      ..listEmpty = true;
    final _ReviewApp emptyApp = _ReviewApp(emptyBackend);
    addTearDown(emptyApp.dispose);

    await emptyApp.pumpSignedIn(tester);
    await _pumpUntil(tester, () => emptyBackend.probeCalls >= 1);
    GoRouter.of(tester.element(find.byType(FieldHomePage)))
        .push('${FieldRoutes.taskOverview}?status=PENDING_REVIEW');
    await _pumpUntil(tester, () => emptyBackend.listCalls >= 1);
    await pumpFrames(tester, frames: 3);
    expect(find.text('暂无符合筛选条件的任务。'), findsOneWidget);
    expect(_statusSelected(tester, TaskStatus.pendingReview), isTrue);
    GoRouter.of(tester.element(find.byType(TaskOverviewPage))).pop();
    await pumpFrames(tester, frames: 3);

    final _ReviewBackend retryBackend = _ReviewBackend(pendingTotal: 1)
      ..failNextList = true;
    final _ReviewApp retryApp = _ReviewApp(retryBackend);
    addTearDown(retryApp.dispose);

    await retryApp.pumpSignedIn(tester);
    await _pumpUntil(tester, () => retryBackend.probeCalls >= 1);
    GoRouter.of(tester.element(find.byType(FieldHomePage)))
        .push('${FieldRoutes.taskOverview}?status=PENDING_REVIEW');
    await _pumpUntil(tester, () => retryBackend.listCalls >= 1);
    await pumpFrames(tester, frames: 3);
    expect(find.text('暂无符合筛选条件的任务。'), findsNothing);
    expect(find.text('重试'), findsOneWidget);
    expect(_statusSelected(tester, TaskStatus.pendingReview), isTrue);

    await tester.tap(find.text('重试'));
    await _pumpUntil(tester, () => retryBackend.listCalls >= 2);
    final http.Request retry = retryBackend.listRequests.last;
    expect(retry.url.queryParametersAll['status'], <String>['PENDING_REVIEW']);
    expect(_statusSelected(tester, TaskStatus.pendingReview), isTrue);
  });
}

// ------------------------------------------------------------------ 测试装配

class _ReviewApp {
  _ReviewApp(this.backend, {this.authRepository});

  final _ReviewBackend backend;
  final AuthRepository? authRepository;

  late final RuntimeHandle runtime;
  late final MockClient client = MockClient(backend.handle);
  late final BackendApi api = BackendApi(
    baseUrl: Uri.parse('http://api.test.local'),
    token: () => runtime.session.session?.token,
    httpClient: client,
  );
  late final BackendApiFieldApi fieldApi = BackendApiFieldApi(
    runtime,
    backend: api,
  );

  Future<void> pumpSignedIn(WidgetTester tester) async {
    runtime = await FieldAuthHarness.signedInRuntime(
      repository: authRepository,
    );
    await _pumpApp(tester);
  }

  Future<void> pumpSignedOut(WidgetTester tester) async {
    runtime = await FieldAuthHarness.signedOutRuntime(
      repository: authRepository,
    );
    await _pumpApp(tester);
  }

  Future<void> _pumpApp(WidgetTester tester) async {
    final Size logical =
        tester.view.physicalSize / tester.view.devicePixelRatio;
    if (logical == const Size(800, 600)) {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
    }
    await tester.pumpWidget(
      RuntimeScope(
        handle: runtime,
        child: FieldApp(
          dataSourcesFactory: (_) => FieldDataSources.fromApi(fieldApi),
        ),
      ),
    );
    await pumpFrames(tester, frames: 8);
  }

  void dispose() {
    client.close();
    runtime.dispose();
  }
}

/// 可观察的 HTTP 边界：只替换传输层，页面、适配器与路由均为生产实现。
class _ReviewBackend {
  _ReviewBackend({required this.pendingTotal});

  int pendingTotal;
  Map<String, Object?>? notification;
  bool listEmpty = false;
  bool reviewEligible = false;
  bool failNextList = false;
  Future<http.Response> Function(http.Request request)? onProbe;

  final List<http.Request> requests = <http.Request>[];
  int probeCalls = 0;
  int listCalls = 0;

  List<http.Request> get probeRequests =>
      requests.where((http.Request request) => _isProbe(request)).toList();

  List<http.Request> get listRequests =>
      requests.where((http.Request request) => _isList(request)).toList();

  List<http.Request> get taskDetailRequests => requests
      .where(
        (http.Request request) =>
            RegExp(r'^/api/tasks/\d+$').hasMatch(request.url.path),
      )
      .toList();

  bool hasProbeFor(String authorization) => requests.any(
    (http.Request request) =>
        _isProbe(request) && request.headers['Authorization'] == authorization,
  );

  Future<http.Response> handle(http.Request request) async {
    requests.add(request);
    final String path = request.url.path;
    if (path == '/api/goals/home') {
      return jsonResponse(<String, Object?>{
        'revision': 1,
        'goals': <Object?>[],
      });
    }
    if (path == '/api/tasks/assigned/upcoming-home' ||
        path == '/api/tasks/assigned/personal-top' ||
        path == '/api/tasks/assigned/home') {
      return jsonResponse(<Object?>[]);
    }
    if (path == '/api/journals') {
      return jsonResponse(<String, Object?>{
        'items': <Object?>[],
        'page': 0,
        'size': 1,
        'total': 0,
        'last': true,
      });
    }
    if (path == '/api/notifications/unread-count') {
      probeCalls++;
      if (onProbe != null) return onProbe!(request);
      return _probeResponse(pendingTotal);
    }
    if (path == '/api/notifications') {
      return jsonResponse({
        'items': [if (notification != null) notification],
        'total': notification == null ? 0 : 1,
        'last': true,
      });
    }
    if (path == '/api/notifications/101' && notification != null) {
      return jsonResponse(notification);
    }
    if (path == '/api/notifications/101/read' && notification != null) {
      notification = {...notification!, 'readAt': '2026-11-03T02:00:00Z'};
      pendingTotal = 0;
      return jsonResponse({
        'readAt': notification!['readAt'],
        'unreadCount': 0,
      });
    }
    if (path == '/api/tasks') {
      if (request.url.queryParameters['size'] == '1') {
        probeCalls++;
        final Future<http.Response> Function(http.Request)? handler = onProbe;
        if (handler != null) return handler(request);
        return _probeResponse(pendingTotal);
      }
      listCalls++;
      if (failNextList) {
        failNextList = false;
        return errorResponse(503, code: 'UNAVAILABLE', message: '任务读取失败，请重试。');
      }
      if (listEmpty || pendingTotal == 0) {
        return jsonResponse(<String, Object?>{
          'items': <Object?>[],
          'total': 0,
          'last': true,
        });
      }
      return jsonResponse(<String, Object?>{
        'items': <Object?>[_taskSummary()],
        'total': 1,
        'last': true,
      });
    }
    if (path == '/api/tasks/71/review' && request.method == 'POST') {
      listEmpty = true;
      return jsonResponse({
        ..._taskDetail(71),
        'status': 'IN_PROGRESS',
        'reviewEligible': false,
      });
    }
    final RegExpMatch? detail = RegExp(r'^/api/tasks/(\d+)$').firstMatch(path);
    if (detail != null) {
      return jsonResponse({
        ..._taskDetail(int.parse(detail.group(1)!)),
        'reviewEligible': reviewEligible,
        if (listEmpty) 'status': 'IN_PROGRESS',
      });
    }
    final RegExpMatch? user = RegExp(r'^/api/users/(\d+)$').firstMatch(path);
    if (user != null) {
      final int id = int.parse(user.group(1)!);
      return jsonResponse(<String, Object?>{
        'userId': id,
        'realName': '用户 $id',
        'position': '员工',
      });
    }
    return errorResponse(404, code: 'NOT_FOUND', message: 'unexpected request');
  }

  static bool _isProbe(http.Request request) =>
      request.url.path == '/api/notifications/unread-count';

  static bool _isList(http.Request request) =>
      request.url.path == '/api/tasks' &&
      request.url.queryParameters['size'] == '20';
}

Map<String, Object?> _notification() => {
  'id': 101,
  'eventType': 'TASK_CONTENT_UPDATED',
  'title': '通知测试事件',
  'summary': '通知说明',
  'occurredAt': '2026-11-03T01:00:00Z',
  'readAt': null,
  'resolutionState': 'NOT_REQUIRED',
  'targetAvailability': 'AVAILABLE',
  'targetType': 'TASK',
  'targetId': 71,
  'targetName': '待审核任务 71',
  'canVisitTarget': true,
  'canProcess': false,
};

http.Response _probeResponse(int total) => jsonResponse({'unreadCount': total});

Map<String, Object?> _taskSummary({int id = 71}) => <String, Object?>{
  'id': id,
  'name': '待审核任务 $id',
  'status': 'PENDING_REVIEW',
  'creatorId': 5,
  'responsibleUserId': 5,
  'departmentId': 10,
  'startTime': '2026-10-01T00:00:00Z',
  'endTime': '2026-11-12T00:00:00Z',
};

Map<String, Object?> _taskDetail(int id) => <String, Object?>{
  ..._taskSummary(id: id),
  'detail': '待审核内容',
  'assigneeIds': <int>[],
};

class _TwoAccountAuthRepository implements AuthRepository {
  _TwoAccountAuthRepository({this.userId});
  final String? userId;
  int _sequence = 0;

  @override
  ClientEndpoint get endpoint => ClientEndpoint.field;

  @override
  Future<AuthSession> login({
    required String username,
    required String password,
  }) async {
    _sequence++;
    return AuthSession(
      endpoint: endpoint,
      token: 'token-$username-$_sequence',
      user: SessionUser(
        id: userId ?? username.toUpperCase(),
        username: username,
        displayName: '用户 $username',
        positionName: '员工',
      ),
      issuedAt: DateTime.utc(2026, 10, 18, 1),
      expiresAt: DateTime.utc(2026, 10, 19, 1),
    );
  }

  @override
  Future<void> logout(AuthSession session) async {}

  @override
  Future<AuthSession> refreshSession(AuthSession session) async => session;
}

// ------------------------------------------------------------------ 断言辅助

Finder get _bell => find.byKey(FieldHomePage.notificationBellKey);

bool _bellEnabled(WidgetTester tester) {
  final IconButton ink = tester.widget<IconButton>(
    find.descendant(of: _bell, matching: find.byType(IconButton)),
  );
  return ink.onPressed != null;
}

String _bellTooltip(WidgetTester tester) {
  final Tooltip tooltip = tester.widget<Tooltip>(
    find.descendant(of: _bell, matching: find.byType(Tooltip)),
  );
  return tooltip.message ?? '';
}

bool _statusSelected(WidgetTester tester, TaskStatus status) {
  final finder = find.byKey(const ValueKey('status-dropdown'));
  final menu = tester.widget<MenuAnchor>(
    find.ancestor(of: finder, matching: find.byType(MenuAnchor)),
  );
  final item = menu.menuChildren.whereType<Semantics>().singleWhere((item) {
    final child = item.child;
    return child is MenuItemButton &&
        child.key == ValueKey('filter-${status.name}');
  });
  return item.properties.checked ?? false;
}

Future<void> _pumpUntil(
  WidgetTester tester,
  bool Function() condition, {
  String? reason,
  int frames = 40,
}) async {
  for (int i = 0; i < frames; i++) {
    if (condition()) return;
    await tester.pump(const Duration(milliseconds: 50));
  }
  expect(condition(), isTrue, reason: reason ?? '等待条件超时');
}
