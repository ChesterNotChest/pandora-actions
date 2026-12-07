import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/audit/audit_models.dart';
import 'package:pandora_actions/admin/features/audit/audit_controller.dart';
import 'package:pandora_actions/admin/features/audit/widgets/audit_table.dart';
import 'package:pandora_actions/admin/features/audit/audit_texts.dart';
import 'package:pandora_actions/admin/pages/admin_audit_page.dart';

import 'audit_test_support.dart';

FakeAdminAuditRepository pagedRepository() => FakeAdminAuditRepository(
  handler: (q) async => AuditPage(
    items: [
      for (int i = q.page * q.size; i < (q.page + 1) * q.size && i < 431; i++)
        AuditEntry(
          id: '$i',
          occurredAt: DateTime.utc(2026, 10, 25),
          actorUserId: '7',
          actorName: '管理员甲',
          actorPosition: '管理员',
          actionCode: 'USER_RESTORE',
          targetTypeCode: 'USER',
          targetId: '${i + 1}',
        ),
    ],
    page: q.page,
    size: q.size,
    total: 431,
    last: (q.page + 1) * q.size >= 431,
  ),
);

void main() {
  setUpAll(loadAuditNotoFont);
  test('allBackendActionCodesHaveFrontendLabels', () {
    final java = File(
      '../pandora_server/src/com/pandora/server/schema/AuditAction.java',
    ).readAsStringSync();
    final codes = RegExp(
      r'^    ([A-Z][A-Z_]+)\(',
      multiLine: true,
    ).allMatches(java).map((m) => m[1]!).toSet();
    expect(codes, isNotEmpty);
    expect(AuditAction.values.map((a) => a.code).toSet(), containsAll(codes));
    for (final code in codes) {
      expect(AuditAction.labelOf(code), isNot(code));
    }
    expect(AuditAction.labelOf('USER_RESTORE'), '复职人员');
  });
  for (final size in [
    const Size(1284, 700),
    const Size(1050, 550),
    const Size(320, 900),
  ]) {
    testWidgets('firstScreenPagerAndStatsHeadingAt${size.width}', (
      tester,
    ) async {
      final repo = pagedRepository();
      await pumpAuditPage(tester, repository: repo, viewport: size);
      final pager = tester.getRect(find.byKey(AdminAuditPage.nextPageKey));
      expect(pager.bottom, lessThan(size.height));
      if (size.width > 500) {
        expect(pager.right, greaterThan(size.width - 50));
        expect(pager.right, lessThan(size.width - 16));
      }
      final title = tester.getRect(find.text(AuditTexts.statsTitle));
      expect(title.top, lessThan(size.height));
      expect(title.bottom, lessThanOrEqualTo(size.height));
      expect(
        find.byWidgetPredicate(
          (w) =>
              w.key is ValueKey<String> &&
              (w.key as ValueKey<String>).value.startsWith('audit-row-'),
        ),
        findsNWidgets(repo.lastQuery.size),
      );
      final table = find.byType(AuditTable);
      expect(
        find.descendant(
          of: table,
          matching: find.byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          ),
        ),
        findsNothing,
      );
      expect(
        find.text(
          '第1页/共${(431 + repo.lastQuery.size - 1) ~/ repo.lastQuery.size}页',
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets('pageJumpValidatesRangeAndUsesServerPaging', (tester) async {
    final repo = pagedRepository();
    await pumpAuditPage(
      tester,
      repository: repo,
      viewport: const Size(1284, 900),
      adminDensity: true,
    );
    await tester.tap(find.byKey(const ValueKey('audit-page-jump')));
    await tester.pumpAndSettle();
    final input = find.byKey(const ValueKey('audit-page-jump-input'));
    final decorator = tester.widget<InputDecorator>(
      find.descendant(of: input, matching: find.byType(InputDecorator)),
    );
    expect(decorator.decoration!.isDense, isTrue);
    expect(decorator.decoration!.labelText, startsWith('页码（1–'));
    final calls = repo.callCount;
    for (final value in ['0', '9999', '1.5', 'abc']) {
      await tester.enterText(input, value);
      await tester.tap(find.text('跳转', skipOffstage: false));
      await tester.pumpAndSettle();
      expect(repo.callCount, calls);
      expect(find.textContaining('的整数页码'), findsOneWidget);
    }
    await tester.enterText(input, '2');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(repo.lastQuery.page, 1);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.textContaining('第2页/共'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  test('viewportResizeAndJumpPreserveAppliedConditions', () async {
    final repo = pagedRepository();
    final c = AuditController(repository: repo, clock: auditClock);
    addTearDown(c.dispose);
    await c.fitPageSize(12);
    c.setKeyword('管理员');
    await c.applyFilters();
    await c.goToPage(3);
    expect(repo.lastQuery.page, 2);
    final calls = repo.callCount;
    expect(await c.goToPage(0), isFalse);
    expect(await c.goToPage(10000), isFalse);
    expect(repo.callCount, calls);
    await c.fitPageSize(10);
    expect(repo.lastQuery.page, 2);
    expect(repo.lastQuery.size, 10);
    expect(repo.lastQuery.filters.keyword, '管理员');
    expect(c.totalPages, 44);
  });
}
