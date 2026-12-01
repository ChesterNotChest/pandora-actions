import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/customer/customer_detail_controller.dart';
import 'package:pandora_actions/field/features/customer/customer_models.dart';
import 'package:pandora_actions/field/features/customer/customer_repository.dart';
import 'package:pandora_actions/field/features/customer/widgets/customer_membership_section.dart';

class _Repository implements CustomerRepository {
  ManagedCustomerMembership contract = (
    relationId: 12,
    values: (
      membershipId: 3,
      contractNo: '合同-原编号',
      signedOn: DateTime(2026, 11, 8),
      startsOn: DateTime(2026, 11, 10),
      endsOn: DateTime(2026, 11, 12),
    ),
  );
  final writes = <(int, int?)>[];
  final pages = <(int, int, int)>[];
  bool paginate = false;

  @override
  Future<CustomerView> loadCustomer(int id) async =>
      CustomerView(id: id, name: '企业客户', type: CustomerType.enterprise);

  @override
  Future<CustomerPage<ManagedCustomerMembership>> listCustomerMemberships(
    int customerId, {
    required int page,
    required int size,
  }) async {
    pages.add((customerId, page, size));
    if (!paginate) {
      return CustomerPage(items: [contract], page: page, size: size, total: 1);
    }
    return CustomerPage(
      items: [
        for (var i = page * size + 1; i <= 21 && i <= (page + 1) * size; i++)
          (
            relationId: i,
            values: (
              membershipId: contract.values.membershipId,
              contractNo: '历史合同 $i',
              signedOn: contract.values.signedOn,
              startsOn: contract.values.startsOn,
              endsOn: contract.values.endsOn,
            ),
          ),
      ],
      page: page,
      size: size,
      total: 21,
    );
  }

  @override
  Future<CustomerPage<MembershipDefinition>> listMemberships({
    required int page,
    required int size,
  }) async => CustomerPage(
    items: [(id: 7, name: '会员目录中的年卡', benefitsContent: '测试权益')],
    page: page,
    size: size,
    total: 1,
  );

  @override
  Future<void> saveCustomerMembership(
    int customerId,
    CustomerMembershipInput input, {
    int? relationId,
  }) async {
    writes.add((customerId, relationId));
    contract = (relationId: contract.relationId, values: input);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('管理合同加载第二页并保留首批记录', (tester) async {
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
    expect(find.text('历史合同 1'), findsOneWidget);
    expect(find.text('历史合同 21'), findsOneWidget);
    expect(more, findsNothing);
  });

  testWidgets('会员合同使用目录选项并校验合同编号和日期区间', (tester) async {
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
    await tester.tap(find.text(repository.contract.values.contractNo));
    await tester.pumpAndSettle();
    await tester.tap(find.text('沿用原会员（可更换）'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('会员目录中的年卡'));
    await tester.pumpAndSettle();

    Future<void> chooseEndDate(String day) async {
      await tester.tap(find.textContaining('结束日期 · '));
      await tester.pumpAndSettle();
      final calendar = find.byType(CalendarDatePicker);
      await tester.tap(find.descendant(of: calendar, matching: find.text(day)));
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
    }

    final number = find.byType(EditableText);
    final validNumber = '𠮷' * CustomerFieldLimits.contractNo;
    await tester.enterText(number, '$validNumber𠮷');
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(find.text('最多输入 64 个字符'), findsOneWidget);
    expect(repository.writes, isEmpty);

    await tester.enterText(number, validNumber);
    await chooseEndDate('9');
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(find.text('结束日期不能早于开始日期'), findsOneWidget);
    expect(repository.writes, isEmpty);

    await chooseEndDate('10');
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(repository.writes, [(4, 12)]);
    expect(repository.contract.values.membershipId, 7);
    expect(repository.contract.values.contractNo, validNumber);
    expect(repository.contract.values.signedOn, DateTime(2026, 11, 8));
    expect(
      repository.contract.values.endsOn,
      repository.contract.values.startsOn,
    );
    expect(find.text(validNumber), findsOneWidget);
  });
}
