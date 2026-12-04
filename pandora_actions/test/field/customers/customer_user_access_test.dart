import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/people_lookup/people_lookup_repository.dart';
import 'package:pandora_actions/field/features/customer/customer_detail_controller.dart';
import 'package:pandora_actions/field/features/customer/customer_models.dart';
import 'package:pandora_actions/field/features/customer/customer_repository.dart';
import 'package:pandora_actions/field/features/customer/widgets/customer_user_access_section.dart';

class _People implements PeopleLookupRepository {
  @override
  Future<List<PeopleLookupRow>> load(
    PeopleLookupLocation location, {
    required String keyword,
    required PeopleLookupScope scope,
  }) async => [
    PeopleLookupRow.person(
      const LookupPerson(
        id: '8',
        name: '授权测试员工',
        username: 'u8',
        position: '员工',
      ),
    ),
  ];

  @override
  void invalidate() {}
}

class _Repository implements CustomerRepository {
  CustomerUser? grant;
  final revoked = <(int, int)>[];
  final pages = <(int, int, int)>[];
  bool paginate = false;

  @override
  Future<CustomerView> loadCustomer(int id) async =>
      CustomerView(id: id, name: '测试客户', type: CustomerType.ordinary);

  @override
  Future<CustomerPage<CustomerUser>> listCustomerUsers(
    int id, {
    required int page,
    required int size,
  }) async {
    pages.add((id, page, size));
    if (paginate) {
      return CustomerPage(
        items: [
          for (var i = page * size + 1; i <= 21 && i <= (page + 1) * size; i++)
            (
              userId: i,
              name: '授权员工 $i',
              access: const CustomerUserAccess(),
            ),
        ],
        page: page,
        size: size,
        total: 21,
      );
    }
    final user = grant;
    return CustomerPage(
      items: user == null ? [] : [user],
      page: page,
      size: size,
      total: user == null ? 0 : 1,
    );
  }

  @override
  Future<void> setCustomerUser(
    int customerId,
    int userId,
    CustomerUserAccess access,
  ) async {
    expect(customerId, 4);
    grant = (userId: userId, name: '授权测试员工', access: access);
  }

  @override
  Future<void> removeCustomerUser(int customerId, int userId) async {
    revoked.add((customerId, userId));
    grant = null;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('人员授权加载第二页并保留首批记录', (tester) async {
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
            children: [
              CustomerUserAccessSection(
                customer: customer,
                directory: _People(),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final more = find.text('加载更多（共 21 人）').hitTestable();
    await tester.scrollUntilVisible(more, 240);
    await tester.tap(more);
    await tester.pumpAndSettle();
    expect(repository.pages, [(4, 0, 20), (4, 1, 20)]);
    expect(find.text('授权员工 1'), findsOneWidget);
    expect(find.text('授权员工 21'), findsOneWidget);
    expect(more, findsNothing);
  });

  testWidgets('新增授权默认四项关闭，单独授权会员权益并可撤销', (tester) async {
    final repository = _Repository();
    final customer = CustomerDetailController(
      repository,
      isAccessDenied: (_) => false,
    );
    addTearDown(customer.dispose);
    await customer.open(4, isFounder: true);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CustomerUserAccessSection(
            customer: customer,
            directory: _People(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('添加授权人员'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('授权测试员工'));
    await tester.tap(find.text('确认'));
    await tester.pumpAndSettle();
    final switches = tester.widgetList<SwitchListTile>(
      find.byType(SwitchListTile),
    );
    expect(switches.map((tile) => tile.value), List.filled(4, false));
    expect(find.text('合同信息'), findsNothing);
    await tester.tap(find.widgetWithText(SwitchListTile, '会员权益'));
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    final grant = repository.grant!;
    expect(grant.userId, 8);
    expect(grant.access.canViewMembership, isTrue);
    expect(grant.access.canViewContact, isFalse);
    expect(grant.access.canViewAddress, isFalse);
    expect(grant.access.canViewNotes, isFalse);
    await tester.tap(find.text('撤销'));
    await tester.pumpAndSettle();
    expect(repository.revoked, [(4, 8)]);
    expect(find.text('授权测试员工'), findsNothing);
  });

  testWidgets('名单显示真实姓名与未知人员', (tester) async {
    final repository = _Repository()
      ..grant = (
        userId: 8,
        name: null,
        access: const CustomerUserAccess(),
      );
    final customer = CustomerDetailController(
      repository,
      isAccessDenied: (_) => false,
    );
    addTearDown(customer.dispose);
    await customer.open(4, isFounder: true);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CustomerUserAccessSection(
            customer: customer,
            directory: null,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('未知人员'), findsOneWidget);
    expect(find.text('ID 8'), findsOneWidget);
    expect(find.text('员工 8'), findsNothing);
  });
}
