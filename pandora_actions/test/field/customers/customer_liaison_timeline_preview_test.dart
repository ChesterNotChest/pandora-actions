import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/field/features/customer/customer_detail_controller.dart';
import 'package:pandora_actions/field/features/customer/customer_models.dart';
import 'package:pandora_actions/field/features/customer/customer_repository.dart';
import 'package:pandora_actions/field/pages/field_customer_detail_page.dart';
import 'package:pandora_actions/field/style/field_visual_style.dart';

import '../home/home_audit_support.dart';

class _TimelinePreviewRepository implements CustomerRepository {
  _TimelinePreviewRepository() {
    for (var id = 1; id <= 65; id++) {
      final at = DateTime(2026, 8, 18, 18).subtract(Duration(minutes: id * 17));
      records.add((
        id: id,
        customerId: 9,
        authorUserId: id % 3 + 1,
        authorName: switch (id % 3) {
          0 => '王敏',
          1 => '李倩',
          _ => '张远',
        },
        liaisonAt: at,
        content: '第 $id 条对接记录：记录沟通进展与后续安排，保留完整正文。',
        status: id == 42
            ? CustomerLiaisonStatus.pending
            : CustomerLiaisonStatus.approved,
        reviewerUserId: id == 42 ? null : 1,
        reviewedAt: id == 42 ? null : at.add(const Duration(minutes: 5)),
        reviewComment: null,
      ));
    }
  }

  final List<CustomerLiaison> records = <CustomerLiaison>[];

  @override
  Future<CustomerView> loadCustomer(int id) async =>
      const CustomerView(id: 9, name: '星河科技', type: CustomerType.enterprise);

  @override
  Future<CustomerPage<CustomerLiaison>> listCustomerLiaisons(
    int customerId, {
    required int page,
    required int size,
  }) async => CustomerPage(
    items: records.skip(page * size).take(size).toList(),
    page: page,
    size: size,
    total: records.length,
  );

  @override
  Future<CustomerLiaisonLocation> locateCustomerLiaison(
    int customerId,
    int liaisonId, {
    int positionSize = 20,
  }) async => CustomerLiaisonLocation(
    liaison: records.firstWhere((item) => item.id == liaisonId),
    positionPage: 2,
    positionIndex: 1,
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('capture liaison timeline positioning and cross-page browsing', (
    tester,
  ) async {
    await tester.runAsync(loadEmbeddedHomeFont);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    final output = homeAuditCacheDirectory('customer-liaison-timeline');
    final repository = _TimelinePreviewRepository();

    Future<void> show({int? liaisonId, bool founder = false}) async {
      final controller = CustomerDetailController(
        repository,
        isAccessDenied: (failure) =>
            failure is AppFailure && failure.kind == FailureKind.forbidden,
      );
      addTearDown(controller.dispose);
      await controller.open(9, isFounder: founder);
      await tester.pumpWidget(
        MaterialApp(
          theme: FieldVisualStyle.cheerful.theme(Brightness.light),
          builder: (_, child) =>
              RepaintBoundary(key: homeAuditBoundaryKey, child: child),
          home: FieldCustomerDetailPage(
            controller: controller,
            onBack: () {},
            liaisonId: liaisonId,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    Future<void> capture(String name) =>
        captureHomeAuditPng(tester, name, outputDirectory: output);

    await show();
    await capture('01-normal-entry');

    await tester.pump(const Duration(seconds: 3));
    await show(liaisonId: 42, founder: true);
    await capture('02-deep-target');
    expect(find.byKey(const ValueKey('liaison-highlight-42')), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));

    final newer = find.byKey(const ValueKey('liaison-load-newer'));
    for (var attempt = 0; attempt < 30; attempt++) {
      final rect = tester.getRect(newer);
      if (rect.top >= 80) break;
      await tester.drag(find.byType(ListView), const Offset(0, 240));
      await tester.pump();
    }
    await tester.tap(newer);
    await tester.pumpAndSettle();
    await capture('03-cross-page-newer');

    final older = find.byKey(const ValueKey('liaison-load-older'));
    for (var attempt = 0; attempt < 40; attempt++) {
      final rect = tester.getRect(older);
      if (rect.top >= 80 && rect.bottom <= 780) break;
      await tester.drag(find.byType(ListView), const Offset(0, -240));
      await tester.pump();
    }
    await tester.tap(older);
    await tester.pumpAndSettle();
    final oldestRow = find.byKey(const ValueKey('liaison-row-65'));
    for (var attempt = 0; attempt < 40; attempt++) {
      final rect = tester.getRect(oldestRow);
      if (rect.top >= 80 && rect.bottom <= 780) break;
      await tester.drag(find.byType(ListView), const Offset(0, -240));
      await tester.pump();
    }
    await capture('04-cross-page-older');
    await tester.pump(const Duration(seconds: 3));
  });
}
