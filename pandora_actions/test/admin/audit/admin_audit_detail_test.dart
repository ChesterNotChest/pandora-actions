import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/audit/audit_models.dart';
import 'package:pandora_actions/admin/features/audit/audit_texts.dart';
import 'package:pandora_actions/admin/features/audit/widgets/audit_json_tree.dart';

import 'audit_test_support.dart';

void main() {
  testWidgets('migrationActorDetailUsesStoredSnapshot', (
    WidgetTester tester,
  ) async {
    final repository = FakeAdminAuditRepository(
      handler: (_) async => auditPageOf([
        AuditEntry(
          id: '900',
          occurredAt: DateTime.utc(2026, 11, 21),
          actorUserId: '0',
          actorName: '数据迁移',
          actorPosition: 'SYSTEM',
          actionCode: 'LEGACY_AFFILIATION_EXPORT',
          targetTypeCode: 'DEPARTMENT',
          targetId: '1',
        ),
      ]),
    );
    await pumpAuditPage(tester, repository: repository);
    await tester.tap(
      find.byKey(const ValueKey<String>('audit-detail-toggle-900')),
    );
    await tester.pumpAndSettle();
    expect(find.text('数据迁移'), findsWidgets);
    expect(find.text('SYSTEM'), findsWidgets);
    expect(find.text('编辑人员'), findsNothing);
    expect(find.text('分配部门'), findsNothing);
  });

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
    expect(find.text(AuditTexts.detailAfterFailed), findsOneWidget);
    for (final String forbidden in <String>[
      'Exception',
      'SQL',
      '堆栈',
      'invalid request',
    ]) {
      expect(find.textContaining(forbidden), findsNothing);
    }
  });

  testWidgets('expandedDetailRendersBeforeAndAfterJsonTrees', (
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
    expect(find.text(AuditTexts.detailBeforeTitle), findsOneWidget);
    expect(find.text(AuditTexts.detailAfterTitle), findsOneWidget);
    expect(find.byKey(AuditJsonTree.treeKey('before')), findsOneWidget);
    expect(find.byKey(AuditJsonTree.treeKey('after')), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('audit-json-value-before-\$.name')),
      findsOneWidget,
    );
    expect(find.text('"完成季度复盘"'), findsNWidgets(2));
    expect(find.text('"IN_PROGRESS"'), findsOneWidget);
    expect(find.text('"PENDING_REVIEW"'), findsOneWidget);
    expect(find.text('status: '), findsNWidgets(2));

    for (final String forbidden in <String>[
      'requestBody',
      'responseBody',
      '原始请求',
      '字段差异',
      '完整正文',
    ]) {
      expect(find.textContaining(forbidden), findsNothing);
    }
  });

  testWidgets('copyProducesRedactedJsonSnapshotText', (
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
    expect(text, contains(AuditTexts.detailBeforeTitle));
    expect(text, contains(AuditTexts.detailAfterTitle));
    expect(text, contains('"name": "完成季度复盘"'));
    expect(text, contains('"status": "PENDING_REVIEW"'));
    expect(text, contains('成功'));
    for (final String forbidden in <String>[
      'requestBody',
      'responseBody',
      'password',
      'token',
    ]) {
      expect(text, isNot(contains(forbidden)));
    }
  });

  testWidgets('truncationMarkersAreVisibleForBothSnapshots', (
    WidgetTester tester,
  ) async {
    final FakeAdminAuditRepository repository = FakeAdminAuditRepository(
      handler: (AuditQuery query) =>
          Future<AuditPage>.value(auditPageOf(<AuditEntry>[truncatedEntry()])),
    );
    await pumpAuditPage(tester, repository: repository);
    await tester.tap(
      find.byKey(const ValueKey<String>('audit-detail-toggle-7')),
    );
    await tester.pumpAndSettle();

    expect(find.text(AuditTexts.beforeTruncatedNotice), findsOneWidget);
    expect(find.text(AuditTexts.afterTruncatedNotice), findsOneWidget);
    expect(find.textContaining('已截断'), findsWidgets);
  });

  testWidgets('triggerOperationShowsBadgeAndEmptyAfterState', (
    WidgetTester tester,
  ) async {
    final FakeAdminAuditRepository repository = FakeAdminAuditRepository(
      handler: (AuditQuery query) => Future<AuditPage>.value(
        auditPageOf(<AuditEntry>[passwordResetEntry()]),
      ),
    );
    await pumpAuditPage(tester, repository: repository);
    await tester.tap(
      find.byKey(const ValueKey<String>('audit-detail-toggle-1')),
    );
    await tester.pumpAndSettle();

    expect(find.text(AuditTexts.triggerLabel), findsWidgets);
    expect(find.text(AuditTexts.detailAfterEmpty), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('audit-trigger-1')),
      findsOneWidget,
    );
  });
}
