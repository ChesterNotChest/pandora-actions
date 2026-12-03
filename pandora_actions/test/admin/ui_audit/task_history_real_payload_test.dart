import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:pandora_actions/admin/features/task_history/api/backend_task_history_repository.dart';
import 'package:pandora_actions/admin/pages/admin_task_history_page.dart';
import 'package:pandora_actions/admin/shell/admin_routes.dart';
import 'package:pandora_actions/core/theme/app_theme.dart' show AppDate;
import 'package:pandora_actions/core/time/business_time.dart' show BusinessTime;

import '../../api_admin/support/test_admin_api.dart';
import 'web_ui_audit_support.dart';

Map<String, dynamic> _fixture(String name) {
  final dynamic decoded = jsonDecode(
    File('test/fixtures/task_history/$name').readAsStringSync(),
  );
  return (decoded as Map<dynamic, dynamic>).cast<String, dynamic>();
}

Map<String, dynamic> _copy(Map<String, dynamic> source) =>
    (jsonDecode(jsonEncode(source)) as Map<dynamic, dynamic>)
        .cast<String, dynamic>();

class _Server {
  _Server() {
    (detail['snapshot'] as Map<String, dynamic>)['completedTime'] = completedAt;
    backend.handler = _handle;
  }

  static const String completedAt = '2026-11-11T02:30:00Z';

  final MockBackend backend = MockBackend();
  final Map<String, dynamic> list = _fixture('list_current.json');
  final Map<String, dynamic> versions = _fixture('versions_current.json');
  final Map<String, dynamic> detail = _fixture('detail_current.json');
  bool malformedList = false;
  bool malformedDetail = false;

  Future<http.Response> _handle(http.Request request) async {
    switch (request.url.path) {
      case '/api/admin/task-history':
        final Map<String, dynamic> payload = _copy(list);
        if (malformedList) {
          final Map<String, dynamic> item =
              (payload['items'] as List<dynamic>).first as Map<String, dynamic>;
          item.remove('status');
        }
        return ok(payload);
      case '/api/admin/task-history/128/versions':
        return ok(_copy(versions));
      case '/api/admin/task-history/128/versions/502':
        final Map<String, dynamic> payload = _copy(detail);
        if (malformedDetail) {
          final Map<String, dynamic> snapshot =
              payload['snapshot'] as Map<String, dynamic>;
          snapshot.remove('startTime');
        }
        return ok(payload);
    }
    return apiFail('NOT_FOUND', '没有为测试注册该请求', status: 404);
  }

  void close() => backend.api.close();
}

Future<void> _pump(WidgetTester tester, _Server server) => pumpAuditPage(
  tester,
  viewport: const Size(1800, 1400),
  location: AdminRoutes.taskHistory,
  page: AdminTaskHistoryPage(
    repository: BackendTaskHistoryRepository(server.backend.api),
  ),
);

Future<void> _openDetail(WidgetTester tester) async {
  await tester.tap(find.text('历史任务甲'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('V2 · 管理员甲'));
  await tester.pumpAndSettle();
}

String _completedText() =>
    AppDate.dateTime(BusinessTime.defaults.parseInstant(_Server.completedAt));

void _expectCompletionLine(WidgetTester tester, String expected) {
  final Element label = tester.element(find.text('完成时间'));
  final Column? column = label.findAncestorWidgetOfExactType<Column>();
  expect(column, isNotNull);
  final List<Widget> children = column!.children;
  expect(children, hasLength(3));
  expect((children.first as Text).data, '完成时间');
  expect((children.last as Text).data, expected);
}

void main() {
  testWidgets('realListPayloadWithoutDisabledRendersTaskStatus', (
    WidgetTester tester,
  ) async {
    final _Server server = _Server();
    addTearDown(server.close);
    await _pump(tester, server);

    expect(find.textContaining('#128 · 已完成'), findsOneWidget);
    expect(find.textContaining('1 个版本'), findsOneWidget);
    expect(find.textContaining('已删除'), findsNothing);
    expect(find.text('服务返回的数据无法识别，请联系管理员。'), findsNothing);
  });

  testWidgets('realDetailPayloadWithoutDisabledRendersStatusAndCompletedTime', (
    WidgetTester tester,
  ) async {
    final _Server server = _Server();
    addTearDown(server.close);
    await _pump(tester, server);
    await _openDetail(tester);

    expect(find.text('版本当时状态'), findsOneWidget);
    expect(find.text('已完成'), findsOneWidget);
    expect(find.text('完成时间'), findsOneWidget);
    _expectCompletionLine(tester, _completedText());
    expect(find.text('关联人甲 (#12)'), findsOneWidget);
    expect(find.text('标签甲 (#3)'), findsOneWidget);
    expect(find.text('版本当时是否已删除'), findsNothing);
    expect(find.textContaining('已删除'), findsNothing);
  });

  testWidgets('closedTaskRendersCompletedNotDeleted', (
    WidgetTester tester,
  ) async {
    final _Server server = _Server();
    addTearDown(server.close);
    await _pump(tester, server);

    expect(find.textContaining('#128 · 已完成'), findsOneWidget);
    expect(find.textContaining('1 个版本'), findsOneWidget);
    expect(find.text('完成时间'), findsNothing);

    await _openDetail(tester);
    expect(find.text('版本当时状态'), findsOneWidget);
    expect(find.text('已完成'), findsOneWidget);
    expect(find.text('完成时间'), findsOneWidget);
    _expectCompletionLine(tester, _completedText());
    expect(find.textContaining('已删除'), findsNothing);
  });

  testWidgets('malformedListMissingStatusShowsErrorAndRetry', (
    WidgetTester tester,
  ) async {
    final _Server server = _Server()..malformedList = true;
    addTearDown(server.close);
    await _pump(tester, server);

    expect(find.text('服务返回的数据无法识别，请联系管理员。'), findsOneWidget);
    expect(find.text('重试'), findsOneWidget);
    expect(find.textContaining('#128 · 已完成'), findsNothing);

    server.malformedList = false;
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();

    expect(find.textContaining('#128 · 已完成'), findsOneWidget);
    expect(find.text('服务返回的数据无法识别，请联系管理员。'), findsNothing);
  });

  testWidgets('malformedDetailMissingStartTimeShowsErrorAndRetry', (
    WidgetTester tester,
  ) async {
    final _Server server = _Server()..malformedDetail = true;
    addTearDown(server.close);
    await _pump(tester, server);
    await _openDetail(tester);

    expect(find.text('服务返回的数据无法识别，请联系管理员。'), findsOneWidget);
    expect(find.text('重试'), findsOneWidget);
    expect(find.text('版本当时状态'), findsNothing);
    expect(find.text('完成时间'), findsNothing);

    server.malformedDetail = false;
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();

    expect(find.text('版本当时状态'), findsOneWidget);
    expect(find.text('已完成'), findsOneWidget);
    expect(find.text('完成时间'), findsOneWidget);
    _expectCompletionLine(tester, _completedText());
    expect(find.text('服务返回的数据无法识别，请联系管理员。'), findsNothing);
  });
}
