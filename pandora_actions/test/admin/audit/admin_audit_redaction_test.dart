import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pandora_actions/admin/features/audit/api/backend_audit_repository.dart';
import 'package:pandora_actions/admin/features/audit/audit_models.dart';
import 'package:pandora_actions/admin/features/audit/audit_texts.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';

import 'audit_test_support.dart';

const Map<String, String> _jsonHeaders = <String, String>{
  'content-type': 'application/json; charset=utf-8',
};

Map<String, Object?> _sensitiveRowJson() => <String, Object?>{
  // 允许字段（用户可见）。
  'id': 21,
  'occurredAt': '2026-10-25T02:15:00.000Z',
  'actorUserId': 7,
  'actorName': '管理员甲',
  'actorPosition': '管理员',
  'action': 'USER_PASSWORD_RESET',
  'targetType': 'USER',
  'targetId': 42,
  'relatedType': null,
  'relatedId': null,
  'success': true,
  'errorCode': null,
  'errorReason': null,
  'beforeJson': <String, Object?>{'username': 'reset.user'},
  'afterJson': null,
  'beforeTruncated': false,
  'afterTruncated': false,
  // 以下字段即使后端误带，也不得进入模型或页面。
  'newPassword': 'New-Pass-9911',
  'initialPassword': 'Init-Pass-7711',
  'password': 'Plain-Pass-5511',
  'passwordHash': 'hash-secret-3311',
  'token': 'token-secret-2211',
  'idCard': '110101199001011234',
  'phone': '13800138000',
  'journalBody': '日志正文-秘密',
  'taskName': '任务名称-秘密',
  'commentBody': '评论正文-秘密',
  'tagName': '标签名称-秘密',
  'requestBody': '{"password":"请求体-秘密"}',
  'fieldDiff': '字段差异-秘密',
  'before': '修改前-秘密',
  'after': '修改后-秘密',
  'stackTrace': '堆栈-秘密',
  'metadata': <String, Object?>{'freeText': '自由文本-秘密'},
};

BackendAdminAuditRepository _repositoryWithRow(Map<String, Object?> row) {
  return BackendAdminAuditRepository(
    baseUrl: Uri.parse('http://backend.test'),
    authorization: () => 'Bearer test-token',
    httpClient: MockClient((http.Request request) async {
      if (request.url.path == '/api/audit-logs/stats') {
        return http.Response(
          jsonEncode(auditStatsJson()),
          200,
          headers: _jsonHeaders,
        );
      }
      return http.Response(
        jsonEncode(<String, Object?>{
          'success': true,
          'data': <String, Object?>{
            'items': <Object?>[row],
            'page': 0,
            'size': int.parse(request.url.queryParameters['size'] ?? '20'),
            'total': 1,
            'last': true,
          },
          'error': null,
        }),
        200,
        headers: _jsonHeaders,
      );
    }),
  );
}

void main() {
  testWidgets('passwordResetRowShowsNoSecret', (WidgetTester tester) async {
    final BackendAdminAuditRepository repository = _repositoryWithRow(
      _sensitiveRowJson(),
    );
    addTearDown(repository.close);
    await pumpAuditPage(tester, repository: repository);

    // 只呈现操作者、动作、目标人员类型与时刻；目标不显示数据库标识。
    expect(find.text('管理员甲（管理员）'), findsOneWidget);
    expect(find.text('重置人员密码'), findsOneWidget);
    expect(find.text('目标：人员'), findsOneWidget);
    expect(find.textContaining('#42'), findsNothing);
    expect(
      find.text(
        AppDate.dateTime(
          auditBusinessTime.toWall(DateTime.utc(2026, 10, 25, 2, 15)),
        ),
      ),
      findsOneWidget,
    );

    // 详情显示安全布尔，但不出现任何凭据。
    await tester.tap(
      find.byKey(const ValueKey<String>('audit-detail-toggle-21')),
    );
    await tester.pumpAndSettle();
    // 快照只显示已脱敏的业务字段，且 after 为空表明触发式操作。
    expect(find.text('username: '), findsOneWidget);
    expect(find.text('"reset.user"'), findsOneWidget);
    expect(find.text(AuditTexts.detailAfterEmpty), findsOneWidget);

    for (final String secret in <String>[
      'New-Pass-9911',
      'Init-Pass-7711',
      'Plain-Pass-5511',
      'hash-secret-3311',
      'token-secret-2211',
      '110101199001011234',
      '13800138000',
      '新密码',
      '初始密码',
      '密码提示',
    ]) {
      expect(
        find.textContaining(secret),
        findsNothing,
        reason: '密码重置日志不应显示：$secret',
      );
    }
  });

  testWidgets('listAndExpandSurfacesHaveNoSensitiveFields', (
    WidgetTester tester,
  ) async {
    final BackendAdminAuditRepository repository = _repositoryWithRow(
      _sensitiveRowJson(),
    );
    addTearDown(repository.close);
    await pumpAuditPage(tester, repository: repository);
    await tester.tap(
      find.byKey(const ValueKey<String>('audit-detail-toggle-21')),
    );
    await tester.pumpAndSettle();

    final List<String> visibleTexts = tester
        .widgetList<Text>(find.byType(Text))
        .map((Text text) => text.data ?? '')
        .toList(growable: false);

    for (final String secret in <String>[
      'New-Pass-9911',
      'Init-Pass-7711',
      'Plain-Pass-5511',
      'hash-secret-3311',
      'token-secret-2211',
      '110101199001011234',
      '13800138000',
      '日志正文-秘密',
      '任务名称-秘密',
      '评论正文-秘密',
      '标签名称-秘密',
      '请求体-秘密',
      '字段差异-秘密',
      '修改前-秘密',
      '修改后-秘密',
      '堆栈-秘密',
      '自由文本-秘密',
    ]) {
      expect(
        visibleTexts.any((String text) => text.contains(secret)),
        isFalse,
        reason: '页面泄露了敏感值：$secret',
      );
    }

    for (final String label in <String>[
      '新密码',
      '初始密码',
      '密码提示',
      'token',
      '身份证号',
      '电话号码',
      '日志正文',
      '任务详情',
      '评论正文',
      '标签名称',
      '请求体',
      '字段差异',
      '堆栈',
      '展开',
    ]) {
      expect(
        visibleTexts.any((String text) => text.contains(label)),
        isFalse,
        reason: '页面不应出现敏感载荷区域：$label',
      );
    }

    // 展开后才是详情；详情/复制是只读能力，不是敏感载荷入口。
    expect(
      find.byKey(const ValueKey<String>('audit-detail-panel-21')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey<String>('audit-detail-panel-6')),
        matching: find.byType(ExpansionTile),
      ),
      findsNothing,
    );
    expect(
      find.byWidgetPredicate((Widget widget) => widget is PopupMenuButton),
      findsNothing,
    );
    expect(find.text(AuditTexts.targetPrefix), findsNothing);
  });

  test('rawSensitiveFieldsAreNotStoredOnTheModel', () async {
    final BackendAdminAuditRepository repository = _repositoryWithRow(
      _sensitiveRowJson(),
    );
    addTearDown(repository.close);
    final AuditPage page = await repository.fetch(
      AuditQuery(
        filters: AuditFilters(
          start: DateTime.utc(2026, 10, 1),
          end: DateTime.utc(2026, 10, 7),
        ),
      ),
    );
    final AuditEntry entry = page.items.single;
    expect(entry.actorName, '管理员甲');
    expect(entry.actionLabel, '重置人员密码');
    expect(entry.targetId, '42');
    expect(entry.relatedTypeCode, isNull);
    expect(entry.success, isTrue);
    expect(entry.errorCode, isNull);
    expect(entry.errorReason, isNull);
    expect(entry.beforeJson['username'], 'reset.user');
    expect(entry.afterJson, isNull);
    expect(entry.isTrigger, isTrue);
    expect(entry.toString(), isNot(contains('secret')));
    expect(entry.toString(), isNot(contains('Pass')));
  });

  testWidgets('failedCreateNullTargetIdIsSafeAndNotMalformed', (
    WidgetTester tester,
  ) async {
    final BackendAdminAuditRepository repository = _repositoryWithRow(
      <String, Object?>{
        'id': 22,
        'occurredAt': '2026-10-25T02:20:00.000Z',
        'actorUserId': 7,
        'actorName': '管理员甲',
        'actorPosition': '管理员',
        'action': 'USER_CREATE',
        'targetType': 'USER',
        'targetId': null,
        'relatedType': null,
        'relatedId': null,
        'success': false,
        'errorCode': 'VALIDATION_FAILED',
        'errorReason': '提交内容未通过校验',
        'beforeJson': <String, Object?>{'username': 'new.user'},
        'afterJson': null,
        'beforeTruncated': false,
        'afterTruncated': false,
      },
    );
    addTearDown(repository.close);
    await pumpAuditPage(tester, repository: repository);

    expect(find.text('失败'), findsWidgets);
    expect(find.text('目标：人员'), findsOneWidget);
    expect(find.textContaining('#null'), findsNothing);
    expect(find.textContaining('#0'), findsNothing);
    expect(find.text(AuditTexts.errorTitle), findsNothing);

    await tester.tap(
      find.byKey(const ValueKey<String>('audit-detail-toggle-22')),
    );
    await tester.pumpAndSettle();
    // 详情给出安全失败原因，不显示内部错误码。
    expect(find.text(AuditTexts.detailErrorReason), findsOneWidget);
    expect(find.text('提交内容未通过校验'), findsOneWidget);
    expect(find.text('VALIDATION_FAILED'), findsNothing);
  });
}
