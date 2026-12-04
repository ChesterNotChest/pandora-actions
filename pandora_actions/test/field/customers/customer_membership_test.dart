import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/customer/customer_detail_controller.dart';
import 'package:pandora_actions/field/features/customer/customer_models.dart';
import 'package:pandora_actions/field/features/customer/customer_repository.dart';
import 'package:pandora_actions/field/features/customer/widgets/customer_membership_section.dart';
import 'package:pandora_actions/field/pages/field_customer_detail_page.dart';

class _Repository implements CustomerRepository {
  final benefits = <CustomerBenefit>[
    _benefit(3, '年卡', '全年权益'),
    _benefit(4, '季卡', '季度权益'),
  ];
  final pages = <(int, int, int)>[];
  final added = <(int, int)>[];
  final removed = <(int, int)>[];
  bool paginate = false;

  @override
  Future<CustomerView> loadCustomer(int id) async => CustomerView(
    id: id,
    name: '企业客户',
    type: CustomerType.enterprise,
    membershipBenefits: paginate
        ? CustomerPage(
            items: [
              for (var i = 1; i <= 20; i++)
                _benefit(100 + i, '分页会员 $i', '分页权益 $i'),
            ],
            page: 0,
            size: 20,
            total: 21,
          )
        : null,
  );

  @override
  Future<CustomerPage<CustomerBenefit>> listCustomerBenefits(
    int customerId, {
    required int page,
    required int size,
  }) async {
    pages.add((customerId, page, size));
    if (!paginate) {
      final start = page * size;
      final items = benefits.skip(start).take(size).toList();
      return CustomerPage(
        items: items,
        page: page,
        size: size,
        total: benefits.length,
      );
    }
    final items = [
      for (var i = page * size + 1; i <= 21 && i <= (page + 1) * size; i++)
        _benefit(100 + i, '分页会员 $i', '分页权益 $i'),
    ];
    return CustomerPage(items: items, page: page, size: size, total: 21);
  }

  @override
  Future<CustomerPage<CustomerLiaison>> listCustomerLiaisons(
    int customerId, {
    required int page,
    required int size,
  }) async => CustomerPage(items: const [], page: page, size: size, total: 0);

  @override
  Future<CustomerPage<MembershipDefinition>> listMemberships({
    required int page,
    required int size,
  }) async => CustomerPage(
    items: [
      (id: 3, name: '年卡', benefitsContent: '全年权益'),
      (id: 4, name: '季卡', benefitsContent: '季度权益'),
      (id: 7, name: '会员目录中的年卡', benefitsContent: '测试权益'),
    ],
    page: page,
    size: size,
    total: 3,
  );

  @override
  Future<void> addCustomerMembership(int customerId, int membershipId) async {
    added.add((customerId, membershipId));
    if (benefits.any((item) => item.membershipId == membershipId)) return;
    benefits.add(
      _benefit(membershipId, membershipId == 7 ? '会员目录中的年卡' : '年卡', '测试权益'),
    );
  }

  @override
  Future<void> removeCustomerMembership(
    int customerId,
    int membershipId,
  ) async {
    removed.add((customerId, membershipId));
    benefits.removeWhere((item) => item.membershipId == membershipId);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

CustomerBenefit _benefit(int membershipId, String name, String benefits) => (
  relationId: 1000 + membershipId,
  membershipId: membershipId,
  name: name,
  benefitsContent: benefits,
  updatedAt: DateTime.utc(2026, 1, 1, 0, 0, membershipId),
);

void main() {
  testWidgets('当前会员列表加载第二页并保留首批', (tester) async {
    final repository = _Repository()..paginate = true;
    final customer = CustomerDetailController(
      repository,
      isAccessDenied: (_) => false,
    );
    addTearDown(customer.dispose);
    await customer.open(4, isFounder: true);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(
            children: [CustomerMembershipSection(customer: customer)],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final more = find.text('加载更多（共 21 条）').hitTestable();
    await tester.scrollUntilVisible(more, 240);
    await tester.tap(more);
    await tester.pumpAndSettle();
    expect(repository.pages, [(4, 0, 20), (4, 1, 20)]);
    expect(find.text('分页会员 1'), findsOneWidget);
    expect(find.text('分页会员 21'), findsOneWidget);
    expect(more, findsNothing);
  });

  testWidgets('只读当前会员加载第21条', (tester) async {
    final repository = _Repository()..paginate = true;
    final customer = CustomerDetailController(
      repository,
      isAccessDenied: (_) => false,
    );
    addTearDown(customer.dispose);
    await customer.open(4, isFounder: false);
    await tester.pumpWidget(
      MaterialApp(
        home: FieldCustomerDetailPage(controller: customer, onBack: () {}),
      ),
    );
    await tester.pumpAndSettle();
    final more = find.text('加载更多（共 21 条）').hitTestable();
    await tester.scrollUntilVisible(more, 200);
    await tester.tap(more);
    await tester.pumpAndSettle();
    expect(find.textContaining('分页会员 21'), findsOneWidget);
    expect(more, findsNothing);
  });

  testWidgets('当前会员多选、无重复、移除与重新添加且无合同日期输入', (tester) async {
    final repository = _Repository();
    final customer = CustomerDetailController(
      repository,
      isAccessDenied: (_) => false,
    );
    addTearDown(customer.dispose);
    await customer.open(4, isFounder: true);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: CustomerMembershipSection(customer: customer)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('年卡'), findsOneWidget);
    expect(find.text('季卡'), findsOneWidget);
    expect(find.textContaining('合同'), findsNothing);
    expect(find.byType(CalendarDatePicker), findsNothing);

    await tester.tap(find.byTooltip('添加当前会员'));
    await tester.pumpAndSettle();
    expect(find.text('会员目录中的年卡'), findsOneWidget);
    expect(find.text('已添加'), findsNWidgets(2));
    await tester.tap(find.text('会员目录中的年卡'));
    await tester.pumpAndSettle();
    expect(repository.added, [(4, 7)]);
    expect(find.text('会员目录中的年卡'), findsOneWidget);
    expect(find.text('季卡'), findsOneWidget);

    // 已加入的目录项不能再次选择，服务端幂等之外的 UI 也不产生重复项。
    await tester.tap(find.byTooltip('添加当前会员'));
    await tester.pumpAndSettle();
    expect(find.text('已添加'), findsNWidgets(3));
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(TextButton, '移除').first);
    await tester.pumpAndSettle();
    expect(repository.removed, [(4, 3)]);
    expect(find.text('年卡'), findsNothing);

    await tester.tap(find.byTooltip('添加当前会员'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('年卡'));
    await tester.pumpAndSettle();
    expect(repository.added, [(4, 7), (4, 3)]);
    expect(find.text('年卡'), findsOneWidget);
  });
}
