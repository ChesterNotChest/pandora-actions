import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/audit/audit_models.dart';
import 'package:pandora_actions/admin/features/audit/audit_texts.dart';

import 'audit_test_support.dart';

void main() {
  testWidgets('failureRowShowsSafeCodeAndReason', (WidgetTester tester) async {
    final FakeAdminAuditRepository repository = FakeAdminAuditRepository(
      handler: (AuditQuery query) => Future<AuditPage>.value(
        auditPageOf(<AuditEntry>[failedCreateEntry()]),
      ),
    );
    await pumpAuditPage(tester, repository: repository);

    expect(find.text('失败'), findsWidgets);
    expect(find.text('目标：人员'), findsOneWidget);
    expect(find.textContaining('#null'), findsNothing);
    await tester.tap(
      find.byKey(const ValueKey<String>('audit-detail-toggle-5')),
    );
    await tester.pumpAndSettle();

    expect(find.text(AuditTexts.detailTitle), findsOneWidget);
    expect(find.text('VALIDATION_FAILED'), findsOneWidget);
    expect(find.text('提交内容未通过校验'), findsOneWidget);
    for (final String forbidden in <String>[
      'Exception',
      'SQL',
      '堆栈',
      'invalid request',
    ]) {
      expect(find.textContaining(forbidden), findsNothing);
    }
  });

  testWidgets('expandedDetailShowsStructuredFieldsWithoutDiffOrRaw', (
    WidgetTester tester,
  ) async {
    final FakeAdminAuditRepository repository = FakeAdminAuditRepository(
      handler: (AuditQuery query) =>
          Future<AuditPage>.value(auditPageOf(<AuditEntry>[taskUpdateEntry()])),
    );
    await pumpAuditPage(tester, repository: repository);
    await tester.tap(
      find.byKey(const ValueKey<String>('audit-detail-toggle-6')),
    );
    await tester.pumpAndSettle();

    expect(find.text(AuditTexts.detailTitle), findsOneWidget);
    expect(find.text(AuditTexts.detailBusinessTime), findsOneWidget);
    expect(find.text(AuditTexts.detailUtcTime), findsOneWidget);
    expect(find.text('2026-10-23T07:20:00.000Z'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey<String>('audit-detail-panel-6')),
        matching: find.text(AuditTexts.detailResult),
      ),
      findsOneWidget,
    );
    expect(find.text('标题（title）'), findsOneWidget);
    expect(find.text('完成季度复盘'), findsOneWidget);
    expect(find.text('修改字段（changedFields）'), findsOneWidget);
    expect(find.text('title,status'), findsOneWidget);

    for (final String forbidden in <String>[
      'before',
      'after',
      '前值',
      '后值',
      'requestBody',
      'responseBody',
      '原始请求',
      '字段差异',
      '完整正文',
    ]) {
      expect(find.textContaining(forbidden), findsNothing);
    }
  });

  testWidgets('copyProducesRedactedStructuredText', (
    WidgetTester tester,
  ) async {
    final List<MethodCall> calls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (
          MethodCall call,
        ) async {
          calls.add(call);
          return null;
        });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null);
    });

    final FakeAdminAuditRepository repository = FakeAdminAuditRepository(
      handler: (AuditQuery query) =>
          Future<AuditPage>.value(auditPageOf(<AuditEntry>[taskUpdateEntry()])),
    );
    await pumpAuditPage(tester, repository: repository);
    await tester.tap(
      find.byKey(const ValueKey<String>('audit-detail-toggle-6')),
    );
    await tester.pumpAndSettle();
    final Finder copy = find.byKey(const ValueKey<String>('audit-copy-6'));
    await tester.ensureVisible(copy);
    await tester.pumpAndSettle();
    await tester.tap(copy);
    await tester.pumpAndSettle();

    final MethodCall clipboard = calls.lastWhere(
      (MethodCall call) => call.method == 'Clipboard.setData',
    );
    final Map<dynamic, dynamic> arguments =
        clipboard.arguments as Map<dynamic, dynamic>;
    final String text = arguments['text'] as String;
    expect(text, contains('系统日志 #6'));
    expect(text, contains('标题'));
    expect(text, contains('完成季度复盘'));
    expect(text, contains('结构化详情'));
    expect(text, contains('成功'));
    for (final String forbidden in <String>[
      'requestBody',
      'responseBody',
      'password',
      'token',
      'before',
      'after',
    ]) {
      expect(text, isNot(contains(forbidden)));
    }
  });

  testWidgets('truncationMarkerIsVisible', (WidgetTester tester) async {
    final FakeAdminAuditRepository repository = FakeAdminAuditRepository(
      handler: (AuditQuery query) =>
          Future<AuditPage>.value(auditPageOf(<AuditEntry>[truncatedEntry()])),
    );
    await pumpAuditPage(tester, repository: repository);
    await tester.tap(
      find.byKey(const ValueKey<String>('audit-detail-toggle-7')),
    );
    await tester.pumpAndSettle();

    expect(find.text(AuditTexts.detailsTruncatedNotice), findsOneWidget);
    expect(find.textContaining('已截断'), findsWidgets);
    expect(find.text('这是被截断前的摘要（已截断）'), findsOneWidget);
  });
}
