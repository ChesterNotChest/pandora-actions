import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:pandora_actions/admin/features/api/admin_api_context.dart';
import 'package:pandora_actions/admin/features/goal/api/backend_goal_repository.dart';
import 'package:pandora_actions/admin/features/goal_archive/api/backend_goal_archive_repository.dart';
import 'package:pandora_actions/admin/pages/admin_goal_archive_page.dart';
import 'package:pandora_actions/admin/pages/admin_goal_page.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import '../../api_admin/support/test_admin_api.dart';

/// 端到端业务流程：真实 `BackendAdminGoalRepository` + 真实 HTTP 请求边界
/// （共享 `BackendApi` + 生成客户端）驱动真实目标页 Widget。
///
/// 覆盖：读取→新建→编辑→候选分页→保存配置→版本冲突恢复→归档→
/// 归档页读取与返回。测试只在 HTTP 层替身服务端，不在页面端口层塞假数据。
void main() {
  testWidgets('目标管理真实适配器全流程：分页、冲突恢复、归档与返回', (WidgetTester tester) async {
    final MockBackend backend = MockBackend();
    final _GoalServer server = _GoalServer();
    backend.handler = server.handle;

    final AdminActor actor = const AdminActor(
      userId: '1',
      displayName: '管理员甲',
      positionName: '管理员',
    );
    final AdminApiContext context = AdminApiContext(
      api: backend.api,
      actor: actor,
    );
    final BackendAdminGoalRepository repository = BackendAdminGoalRepository(
      context,
    );
    final BackendGoalArchiveRepository archiveRepository =
        BackendGoalArchiveRepository(context);

    tester.view.physicalSize = const Size(1493, 722);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Builder(
          builder: (BuildContext context) {
            return AdminGoalPage(
              repository: repository,
              onOpenArchive: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (BuildContext routeContext) =>
                        AdminGoalArchivePage(
                          repository: archiveRepository,
                          onBack: () => Navigator.of(routeContext).pop(),
                        ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 读取：目标池首屏 20 条，配置为 1、2。
    expect(
      find.byKey(const ValueKey<String>('goal-pool-row-1')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('goal-config-row-1')),
      findsOneWidget,
    );
    expect(find.text('加载更多'), findsOneWidget);

    // 新建。
    await tester.tap(find.text('新建目标'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), '端到端新目标');
    await tester.tap(find.text('创建'));
    await tester.pumpAndSettle();
    expect(find.text('端到端新目标'), findsOneWidget);
    expect(
      server.requests.where((r) => r.$1 == 'POST /api/goals'),
      hasLength(1),
    );

    // 编辑原文。
    await tester.tap(find.byKey(const ValueKey<String>('goal-pool-edit-100')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), '端到端新目标（改）');
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(find.text('端到端新目标（改）'), findsOneWidget);
    expect(
      server.requests.where((r) => r.$1 == 'PUT /api/goals/100'),
      hasLength(1),
    );

    // 候选分页：第 21 条在第二页，选择器必须能到达。
    await tester.tap(find.text('选择目标…'));
    await tester.pumpAndSettle();
    final Finder dialog = find.byType(AlertDialog);
    expect(
      find.descendant(of: dialog, matching: find.text('已选 2/10')),
      findsOneWidget,
    );
    await tester.dragUntilVisible(
      find.descendant(of: dialog, matching: find.text('目标二十一')),
      find.descendant(of: dialog, matching: find.byType(Scrollable)).first,
      const Offset(0, -180),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.ancestor(
          of: find.descendant(of: dialog, matching: find.text('目标二十一')),
          matching: find.byType(PaperCheckboxField),
        ),
        matching: find.byType(Checkbox),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('确认选择'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('保存配置'));
    await tester.pumpAndSettle();

    Map<String, dynamic> lastHomePut() =>
        server.requests.lastWhere((r) => r.$1 == 'PUT /api/goals/home').$2;
    expect(lastHomePut()['goalIds'], <int>[1, 2, 21]);
    expect(lastHomePut()['revision'], 1);
    expect(server.revision, 2);

    // 版本冲突：先移除 1，再让服务端推进版本，保存必须显式失败并保留草稿。
    await tester.tap(
      find.byKey(const ValueKey<String>('goal-config-remove-1')),
    );
    await tester.pumpAndSettle();
    server.conflictOnce = true;
    await tester.tap(find.text('保存配置'));
    await tester.pumpAndSettle();

    expect(find.textContaining('保存失败'), findsOneWidget);
    expect(find.text('重新读取配置'), findsOneWidget);
    expect(find.text('有未保存的修改'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('goal-config-row-1')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey<String>('goal-config-row-21')),
      findsOneWidget,
    );

    // 重新读取取得新 revision；草稿保持不变，再次保存成功。
    await tester.tap(find.text('重新读取配置'));
    await tester.pumpAndSettle();
    expect(find.text('重新读取配置'), findsNothing);
    expect(
      find.byKey(const ValueKey<String>('goal-config-row-21')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('goal-config-row-1')),
      findsNothing,
    );
    await tester.tap(find.text('保存配置'));
    await tester.pumpAndSettle();

    expect(lastHomePut()['goalIds'], <int>[2, 21]);
    expect(lastHomePut()['revision'], 3);
    expect(server.revision, 4);

    // 归档：目标池与展示配置同步移除，随后归档页读取到该目标。
    await tester.tap(find.byKey(const ValueKey<String>('goal-pool-archive-2')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(PaperButton, '归档'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey<String>('goal-pool-row-2')), findsNothing);
    expect(
      find.byKey(const ValueKey<String>('goal-config-row-2')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey<String>('goal-config-row-21')),
      findsOneWidget,
    );

    await tester.tap(find.text('查看归档目标'));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey<String>('goal-archive-row-2')),
      findsOneWidget,
    );
    expect(find.text('目标二'), findsOneWidget);

    await tester.tap(find.byTooltip('返回上一页'));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey<String>('goal-pool-column')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey<String>('goal-pool-row-2')), findsNothing);
    expect(tester.takeException(), isNull);
  });
}

/// 有状态的最小 HTTP 服务端，只实现目标相关现有端点。
class _GoalServer {
  final List<Map<String, dynamic>> _ongoing = <Map<String, dynamic>>[
    for (int id = 1; id <= 22; id++) _goal(id, '目标${_chineseNumber(id)}'),
  ];
  final List<Map<String, dynamic>> _archived = <Map<String, dynamic>>[];
  final List<(String, Map<String, dynamic>)> requests =
      <(String, Map<String, dynamic>)>[];

  List<int> _configIds = <int>[1, 2];
  int revision = 1;
  int _nextId = 100;
  bool conflictOnce = false;

  Future<http.Response> handle(http.Request request) async {
    final String path = request.url.path;
    final String method = request.method;
    final Map<String, dynamic> body = method == 'GET'
        ? const <String, dynamic>{}
        : request.body.trim().isEmpty
        ? const <String, dynamic>{}
        : requestJson(request);
    requests.add(('$method $path', body));

    if (path == '/api/users') return _users(request);
    if (path == '/api/goals' && method == 'GET') return _list(request);
    if (path == '/api/goals/home' && method == 'GET') {
      return ok(_homeJson());
    }
    if (path == '/api/goals/home' && method == 'PUT') {
      return _saveHome(body);
    }
    if (path == '/api/goals' && method == 'POST') {
      final int id = _nextId++;
      final Map<String, dynamic> created = _goal(id, body['content'] as String);
      _ongoing.insert(0, created);
      return ok(created);
    }
    final RegExp archive = RegExp(r'^/api/goals/(\d+)/archive$');
    final RegExpMatch? archiveMatch = archive.firstMatch(path);
    if (archiveMatch != null && method == 'POST') {
      return _archive(
        int.parse(archiveMatch.group(1)!),
        request.url.queryParameters['revision'],
      );
    }
    final RegExp update = RegExp(r'^/api/goals/(\d+)$');
    final RegExpMatch? updateMatch = update.firstMatch(path);
    if (updateMatch != null && method == 'PUT') {
      final int id = int.parse(updateMatch.group(1)!);
      final int index = _ongoing.indexWhere((g) => g['id'] == id);
      if (index < 0) {
        return apiFail('NOT_FOUND', '目标不存在', status: 404);
      }
      final Map<String, dynamic> updated = <String, dynamic>{
        ..._ongoing[index],
        'content': body['content'],
      };
      _ongoing[index] = updated;
      return ok(updated);
    }
    return apiFail('NOT_FOUND', 'unexpected $method $path', status: 404);
  }

  http.Response _users(http.Request request) {
    final bool enabled = request.url.queryParameters['status'] == 'ENABLED';
    final List<Map<String, dynamic>> items = <Map<String, dynamic>>[
      if (enabled)
        for (int id = 1; id <= 30; id++)
          <String, dynamic>{
            'userId': id,
            'username': 'user$id',
            'realName': '创建者$id',
            'position': '员工',
            'status': 'ENABLED',
          },
    ];
    return ok(<String, dynamic>{
      'items': items,
      'page': 0,
      'size': 100,
      'total': items.length,
      'last': true,
    });
  }

  http.Response _list(http.Request request) {
    final bool archived = request.url.queryParameters['state'] == 'ARCHIVED';
    final List<Map<String, dynamic>> source = archived ? _archived : _ongoing;
    final int page = int.parse(request.url.queryParameters['page'] ?? '0');
    final int size = int.parse(request.url.queryParameters['size'] ?? '20');
    final int start = page * size;
    final List<Map<String, dynamic>> items = start >= source.length
        ? const <Map<String, dynamic>>[]
        : source.sublist(start, (start + size).clamp(0, source.length));
    return ok(<String, dynamic>{
      'items': items,
      'page': page,
      'size': size,
      'total': source.length,
      'last': start + items.length >= source.length,
    });
  }

  Map<String, dynamic> _homeJson() {
    return <String, dynamic>{
      'revision': revision,
      'goals': <Map<String, dynamic>>[
        for (final int id in _configIds) ...<Map<String, dynamic>>[
          ..._ongoing.where((g) => g['id'] == id),
          ..._archived.where((g) => g['id'] == id),
        ],
      ],
    };
  }

  http.Response _saveHome(Map<String, dynamic> body) {
    if (conflictOnce) {
      conflictOnce = false;
      revision += 1;
      if (!_configIds.contains(3)) {
        _configIds = <int>[3, ..._configIds];
      }
      return apiFail('STATE_CONFLICT', '配置已在别处更新', status: 409);
    }
    if (body['revision'] != revision) {
      return apiFail('STATE_CONFLICT', '配置版本已变化', status: 409);
    }
    _configIds = <int>[
      for (final Object? id in body['goalIds'] as List<dynamic>) id! as int,
    ];
    revision += 1;
    return ok(_homeJson());
  }

  http.Response _archive(int id, String? rawRevision) {
    if (int.tryParse(rawRevision ?? '') != revision) {
      return apiFail('STATE_CONFLICT', '配置版本已变化', status: 409);
    }
    final int index = _ongoing.indexWhere((g) => g['id'] == id);
    if (index < 0) {
      return apiFail('INVALID_STATE', '目标不在进行中', status: 400);
    }
    final Map<String, dynamic> archived = <String, dynamic>{
      ..._ongoing.removeAt(index),
      'state': 'ARCHIVED',
    };
    _archived.insert(0, archived);
    _configIds = <int>[
      for (final int configId in _configIds)
        if (configId != id) configId,
    ];
    revision += 1;
    return ok(archived);
  }

  static Map<String, dynamic> _goal(int id, String content) {
    return <String, dynamic>{
      'id': id,
      'content': content,
      'creatorId': 1,
      'editedAt': '2026-10-01T10:00:00Z',
      'state': 'IN_PROGRESS',
    };
  }

  static String _chineseNumber(int value) {
    const List<String> digits = <String>[
      '零',
      '一',
      '二',
      '三',
      '四',
      '五',
      '六',
      '七',
      '八',
      '九',
    ];
    if (value <= 10) {
      return value == 10 ? '十' : digits[value];
    }
    if (value < 20) return '十${digits[value - 10]}';
    return '${digits[value ~/ 10]}十${value % 10 == 0 ? '' : digits[value % 10]}';
  }
}
