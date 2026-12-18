import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/field/features/customer/customer_detail_controller.dart';
import 'package:pandora_actions/field/features/customer/customer_models.dart';
import 'package:pandora_actions/field/features/customer/customer_repository.dart';
import 'package:pandora_actions/field/pages/field_customer_detail_page.dart';

class _ReviewRepository implements CustomerRepository {
  _ReviewRepository(this.item);

  CustomerLiaison item;
  bool hideFromPage = false;
  Object? reviewFailure;
  int reviewCalls = 0;
  String? decision;
  String? comment;

  @override
  Future<CustomerView> loadCustomer(int id) async =>
      CustomerView(id: id, name: '客户 $id', type: CustomerType.ordinary);

  @override
  Future<CustomerPage<CustomerLiaison>> listCustomerLiaisons(
    int customerId, {
    required int page,
    required int size,
  }) async => CustomerPage(
    items: hideFromPage ? <CustomerLiaison>[] : <CustomerLiaison>[item],
    page: page,
    size: size,
    total: hideFromPage ? 0 : 1,
  );

  @override
  Future<CustomerLiaison> reviewCustomerLiaison(
    int customerId,
    int liaisonId, {
    required String decision,
    String? reviewComment,
  }) async {
    reviewCalls++;
    this.decision = decision;
    comment = reviewComment;
    final failure = reviewFailure;
    if (failure != null) throw failure;
    item = (
      id: item.id,
      customerId: item.customerId,
      authorUserId: item.authorUserId,
      authorName: item.authorName,
      liaisonAt: item.liaisonAt,
      content: item.content,
      status: decision == 'ACCEPT'
          ? CustomerLiaisonStatus.approved
          : CustomerLiaisonStatus.rejected,
      reviewerUserId: 1,
      reviewedAt: DateTime.utc(2026, 12, 13),
      reviewComment: reviewComment,
    );
    return item;
  }

  @override
  Future<CustomerLiaison> loadCustomerLiaison(
    int customerId,
    int liaisonId,
  ) async => item;

  @override
  Future<CustomerLiaisonLocation> locateCustomerLiaison(
    int customerId,
    int liaisonId, {
    int positionSize = 20,
  }) async => CustomerLiaisonLocation(
    liaison: item,
    positionPage: 0,
    positionIndex: 0,
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

CustomerLiaison _pending() => (
  id: 41,
  customerId: 9,
  authorUserId: 7,
  authorName: '王敏',
  liaisonAt: DateTime.utc(2026, 12, 1),
  content: '待审正文',
  status: CustomerLiaisonStatus.pending,
  reviewerUserId: null,
  reviewedAt: null,
  reviewComment: null,
);

void main() {
  testWidgets('创始人可以不填理由驳回并刷新状态', (tester) async {
    final repository = _ReviewRepository(_pending());
    final controller = CustomerDetailController(
      repository,
      isAccessDenied: (failure) =>
          failure is AppFailure && failure.kind == FailureKind.forbidden,
    );
    addTearDown(controller.dispose);
    await controller.open(9, isFounder: true);
    await tester.pumpWidget(
      MaterialApp(
        home: FieldCustomerDetailPage(controller: controller, onBack: () {}),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('liaison-reject-41')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('liaison-review-confirm')));
    await tester.pumpAndSettle();

    expect(repository.reviewCalls, 1);
    expect(repository.decision, 'REJECT');
    expect(repository.comment, isNull);
    expect(find.text('已驳回'), findsOneWidget);
    expect(find.byKey(const ValueKey('liaison-reject-41')), findsNothing);
  });

  testWidgets('创始人接受待审记录并刷新状态', (tester) async {
    final repository = _ReviewRepository(_pending());
    final controller = CustomerDetailController(
      repository,
      isAccessDenied: (failure) =>
          failure is AppFailure && failure.kind == FailureKind.forbidden,
    );
    addTearDown(controller.dispose);
    await controller.open(9, isFounder: true);

    await tester.pumpWidget(
      MaterialApp(
        home: FieldCustomerDetailPage(controller: controller, onBack: () {}),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('liaison-status-41')), findsOneWidget);
    expect(find.text('待审核'), findsOneWidget);
    expect(find.byKey(const ValueKey('liaison-accept-41')), findsOneWidget);
    expect(find.byKey(const ValueKey('liaison-reject-41')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('liaison-accept-41')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('liaison-review-comment')),
      '  内容合规  ',
    );
    await tester.tap(find.byKey(const ValueKey('liaison-review-confirm')));
    await tester.pumpAndSettle();

    expect(repository.reviewCalls, 1);
    expect(repository.decision, 'ACCEPT');
    expect(repository.comment, '内容合规');
    expect(find.text('已通过'), findsOneWidget);
    expect(find.byKey(const ValueKey('liaison-accept-41')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('通知定位记录在时间轴原位展示并保留审核入口', (tester) async {
    final repository = _ReviewRepository(_pending());
    final controller = CustomerDetailController(
      repository,
      isAccessDenied: (failure) =>
          failure is AppFailure && failure.kind == FailureKind.forbidden,
    );
    addTearDown(controller.dispose);
    await controller.open(9, isFounder: true);

    await tester.pumpWidget(
      MaterialApp(
        home: FieldCustomerDetailPage(
          controller: controller,
          onBack: () {},
          liaisonId: 41,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('liaison-timeline-41')), findsOneWidget);
    expect(find.byKey(const ValueKey('liaison-focused-41')), findsNothing);
    expect(find.text('待审正文'), findsOneWidget);
    expect(find.byKey(const ValueKey('liaison-accept-41')), findsOneWidget);
    expect(find.text('暂无对接记录'), findsNothing);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('审核冲突保留待审状态并提示重试', (tester) async {
    final repository = _ReviewRepository(_pending())
      ..reviewFailure = AppFailure.conflict();
    final controller = CustomerDetailController(
      repository,
      isAccessDenied: (failure) =>
          failure is AppFailure && failure.kind == FailureKind.forbidden,
    );
    addTearDown(controller.dispose);
    await controller.open(9, isFounder: true);

    await tester.pumpWidget(
      MaterialApp(
        home: FieldCustomerDetailPage(controller: controller, onBack: () {}),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('liaison-accept-41')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('liaison-review-confirm')));
    await tester.pumpAndSettle();

    expect(repository.reviewCalls, 1);
    expect(find.text('该对接记录已被处理，请刷新后重试'), findsOneWidget);
    expect(find.text('待审核'), findsOneWidget);
    expect(find.byKey(const ValueKey('liaison-accept-41')), findsOneWidget);
  });

  testWidgets('普通关联人员不见审核操作', (tester) async {
    final repository = _ReviewRepository(_pending());
    final controller = CustomerDetailController(
      repository,
      isAccessDenied: (failure) =>
          failure is AppFailure && failure.kind == FailureKind.forbidden,
    );
    addTearDown(controller.dispose);
    await controller.open(9, isFounder: false);

    await tester.pumpWidget(
      MaterialApp(
        home: FieldCustomerDetailPage(controller: controller, onBack: () {}),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('待审核'), findsOneWidget);
    expect(find.byKey(const ValueKey('liaison-accept-41')), findsNothing);
    expect(find.byKey(const ValueKey('liaison-reject-41')), findsNothing);
  });
}
