import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/time/business_time.dart';
import 'package:pandora_actions/field/features/customer/customer_detail_controller.dart';
import 'package:pandora_actions/field/features/customer/customer_models.dart';
import 'package:pandora_actions/field/features/customer/customer_repository.dart';
import 'package:pandora_actions/field/pages/field_customer_detail_page.dart';

class _Repository implements CustomerRepository {
  final pending = <int, Completer<CustomerView>>{};
  final updates = <CustomerInput>[];
  final updateCompleters = <Completer<CustomerView>>[];

  Completer<CustomerView> get update => updateCompleters.last;

  @override
  Future<CustomerPage<CustomerLiaison>> listCustomerLiaisons(
    int customerId, {
    required int page,
    required int size,
  }) async => CustomerPage(items: const [], page: page, size: size, total: 0);

  @override
  Future<CustomerView> updateCustomer(int id, CustomerInput input) {
    updates.add(input);
    final completer = Completer<CustomerView>();
    updateCompleters.add(completer);
    return completer.future;
  }

  @override
  Future<CustomerView> loadCustomer(int id) =>
      pending.putIfAbsent(id, Completer<CustomerView>.new).future;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

CustomerView _view(
  int id, {
  String? name,
  CustomerType type = CustomerType.enterprise,
  DateTime? expiresOn,
  String? amount,
  int? activity,
  int? noWin,
  bool withContact = true,
}) => CustomerView(
  id: id,
  name: name ?? '客户 $id',
  type: type,
  contact: withContact
      ? const CustomerProjection((
          contactName: 'Alice',
          contactPhone: '13800000000',
        ))
      : null,
  membershipExpiresOn: expiresOn == null && amount == null
      ? null
      : CustomerProjection(expiresOn),
  benefitsReturnedAmount: expiresOn == null && amount == null
      ? null
      : CustomerProjection(amount),
  activityParticipationCount: activity == null
      ? null
      : CustomerProjection(activity),
  noWinCount: noWin == null ? null : CustomerProjection(noWin),
);

Future<void> _pumpPage(
  WidgetTester tester,
  CustomerDetailController controller,
) async {
  await tester.pumpWidget(
    MaterialApp(
      home: FieldCustomerDetailPage(controller: controller, onBack: () {}),
    ),
  );
  await tester.pumpAndSettle();
}

Finder _formField(String key) => find.descendant(
  of: find.byKey(Key(key)),
  matching: find.byType(EditableText),
);

void main() {
  testWidgets('客户会员日期返利统计原位编辑与只读', (tester) async {
    final repository = _Repository();
    final controller = CustomerDetailController(
      repository,
      isAccessDenied: (_) => false,
    );
    addTearDown(controller.dispose);
    final opening = controller.open(1, isFounder: true);
    repository.pending[1]!.complete(
      _view(
        1,
        name: '测试企业',
        expiresOn: DateTime.utc(2026, 12, 31),
        amount: '88.00',
        activity: 3,
        noWin: 1,
      ),
    );
    await opening;
    await _pumpPage(tester, controller);

    expect(find.text('会员到期日'), findsOneWidget);
    expect(find.text('2026-12-31'), findsOneWidget);
    expect(find.text('权益已返金额'), findsOneWidget);
    expect(find.text('88.00'), findsOneWidget);
    expect(find.text('活动参与次数'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('未中奖次数'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    expect(find.text('当前会员权益'), findsNothing);

    await tester.tap(find.text('资料编辑'));
    await tester.pumpAndSettle();
    final name = find.byType(EditableText).first;
    await tester.enterText(name, '测试企业改');
    await tester.enterText(
      _formField('customer-membership-expires-on'),
      '2027-01-31',
    );
    await tester.enterText(
      _formField('customer-benefits-returned-amount'),
      '99.50',
    );
    await tester.enterText(
      _formField('customer-activity-participation-count'),
      '8',
    );
    await tester.enterText(_formField('customer-no-win-count'), '2');
    await tester.tap(find.text('保存'));
    await tester.pump();
    final input = repository.updates.single;
    expect(input.name, '测试企业改');
    expect(input.membershipExpiresOn, DateTime.utc(2027, 1, 31));
    expect(input.benefitsReturnedAmount, '99.50');
    expect(input.activityParticipationCount, 8);
    expect(input.noWinCount, 2);
    repository.update.complete(
      _view(
        1,
        name: '测试企业改',
        expiresOn: DateTime.utc(2027, 1, 31),
        amount: '99.50',
        activity: 8,
        noWin: 2,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(Form), findsNothing);
    expect(find.text('测试企业改'), findsOneWidget);
    expect(find.text('2027-01-31'), findsOneWidget);
    expect(find.text('99.50'), findsOneWidget);
    expect(find.text('8'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);

    // 普通关联用户只按投影看到授权字段，且没有资料编辑入口。
    final readOnly = CustomerDetailController(
      _Repository(),
      isAccessDenied: (_) => false,
    );
    addTearDown(readOnly.dispose);
    final readOnlyRepository = readOnly.repository as _Repository;
    final readOnlyOpen = readOnly.open(2, isFounder: false);
    readOnlyRepository.pending[2]!.complete(
      _view(
        2,
        name: '只读客户',
        type: CustomerType.personal,
        expiresOn: DateTime.utc(2025, 12, 31),
        amount: '0.00',
        activity: 0,
        withContact: false,
      ),
    );
    await readOnlyOpen;
    await _pumpPage(tester, readOnly);
    expect(find.text('资料编辑'), findsNothing);
    expect(find.text('2025-12-31'), findsOneWidget);
    expect(find.text('0.00'), findsOneWidget);
    expect(find.text('活动参与次数'), findsOneWidget);
    expect(find.text('未中奖次数'), findsNothing);
  });

  testWidgets('类型展示与编辑选项统一为个人和企业', (tester) async {
    final repository = _Repository();
    final controller = CustomerDetailController(
      repository,
      isAccessDenied: (_) => false,
    );
    addTearDown(controller.dispose);
    final opening = controller.open(1, isFounder: true);
    repository.pending[1]!.complete(
      _view(1, name: '类型客户', type: CustomerType.personal),
    );
    await opening;
    await _pumpPage(tester, controller);

    expect(find.text('客户类型'), findsOneWidget);
    expect(find.text('个人'), findsOneWidget);
    expect(find.text('普通'), findsNothing);

    await tester.tap(find.text('资料编辑'));
    await tester.pumpAndSettle();
    final dropdown = find.byType(DropdownButtonFormField<CustomerType>);
    expect(dropdown, findsOneWidget);
    expect(find.text('普通'), findsNothing);
    await tester.tap(dropdown);
    await tester.pumpAndSettle();
    expect(find.text('企业'), findsOneWidget);
    expect(find.text('个人'), findsWidgets);
    await tester.tap(find.text('企业').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('保存'));
    await tester.pump();
    expect(repository.updates.single.customerType, CustomerType.enterprise);
    repository.update.complete(
      _view(1, name: '类型客户', type: CustomerType.enterprise),
    );
    await tester.pumpAndSettle();
    expect(find.text('企业'), findsOneWidget);
    expect(find.text('普通'), findsNothing);
  });

  testWidgets('有会员bool显示日期返利无关系列表', (tester) async {
    final repository = _Repository();
    final controller = CustomerDetailController(
      repository,
      isAccessDenied: (_) => false,
    );
    addTearDown(controller.dispose);
    final opening = controller.open(1, isFounder: false);
    repository.pending[1]!.complete(
      _view(
        1,
        name: '有会员客户',
        expiresOn: DateTime.utc(2026, 6, 30),
        amount: '123.45',
        withContact: false,
      ),
    );
    await opening;
    await _pumpPage(tester, controller);
    expect(find.text('会员到期日'), findsOneWidget);
    expect(find.text('2026-06-30'), findsOneWidget);
    expect(find.text('权益已返金额'), findsOneWidget);
    expect(find.text('123.45'), findsOneWidget);
    expect(find.text('当前会员权益'), findsNothing);
    expect(find.text('会员目录'), findsNothing);
    expect(find.text('会员合同'), findsNothing);
    expect(find.text('会员身份'), findsNothing);
  });

  testWidgets('无会员bool不构建会员字段', (tester) async {
    final repository = _Repository();
    final controller = CustomerDetailController(
      repository,
      isAccessDenied: (_) => false,
    );
    addTearDown(controller.dispose);
    final opening = controller.open(1, isFounder: false);
    repository.pending[1]!.complete(
      _view(1, name: '无会员客户', withContact: false),
    );
    await opening;
    await _pumpPage(tester, controller);
    expect(find.text('会员到期日'), findsNothing);
    expect(find.text('权益已返金额'), findsNothing);
    expect(find.text('活动参与次数'), findsNothing);
    expect(find.text('未中奖次数'), findsNothing);
    expect(find.text('未填写'), findsNothing);
  });

  testWidgets('两个统计分别按授权显隐', (tester) async {
    for (var mask = 0; mask < 4; mask++) {
      final activity = (mask & 1) != 0;
      final noWin = (mask & 2) != 0;
      final repository = _Repository();
      final controller = CustomerDetailController(
        repository,
        isAccessDenied: (_) => false,
      );
      addTearDown(controller.dispose);
      final opening = controller.open(1, isFounder: false);
      repository.pending[1]!.complete(
        _view(
          1,
          name: '统计客户',
          activity: activity ? 0 : null,
          noWin: noWin ? 0 : null,
          withContact: false,
        ),
      );
      await opening;
      await _pumpPage(tester, controller);
      expect(
        find.text('活动参与次数'),
        activity ? findsOneWidget : findsNothing,
        reason: 'activity mask=$mask',
      );
      expect(
        find.text('未中奖次数'),
        noWin ? findsOneWidget : findsNothing,
        reason: 'noWin mask=$mask',
      );
      final visible = (activity ? 1 : 0) + (noWin ? 1 : 0);
      expect(
        find.text('0'),
        visible == 0 ? findsNothing : findsNWidgets(visible),
        reason: '隐藏项不渲染数值或占位 mask=$mask',
      );
    }
  });

  test('会员身份只按固定业务日派生', () {
    final today = BusinessTime.defaults.today(
      () => DateTime.utc(2026, 12, 31, 1),
    );
    expect(today, DateTime.utc(2026, 12, 31));
    CustomerView member(DateTime? expiresOn) => CustomerView(
      id: 1,
      name: '派生客户',
      type: CustomerType.personal,
      membershipExpiresOn: CustomerProjection(expiresOn),
      benefitsReturnedAmount: const CustomerProjection(null),
    );
    expect(member(null).isMemberOn(today), isFalse);
    expect(
      member(today.subtract(const Duration(days: 1))).isMemberOn(today),
      isFalse,
    );
    expect(member(today).isMemberOn(today), isTrue);
    expect(
      member(today.add(const Duration(days: 1))).isMemberOn(today),
      isTrue,
    );
  });

  testWidgets('失权和切客户不串新字段', (tester) async {
    final repository = _Repository();
    final denied = StateError('forbidden');
    final controller = CustomerDetailController(
      repository,
      isAccessDenied: (failure) => identical(failure, denied),
    );
    addTearDown(controller.dispose);
    final first = controller.open(1, isFounder: true);
    final second = controller.open(2, isFounder: false);
    repository.pending[2]!.complete(
      _view(
        2,
        name: '新客户',
        expiresOn: DateTime.utc(2028, 1, 1),
        amount: '7.00',
      ),
    );
    await second;
    repository.pending[1]!.complete(
      _view(
        1,
        name: '旧客户',
        expiresOn: DateTime.utc(2025, 1, 1),
        amount: '1.00',
      ),
    );
    await first;
    expect(controller.view!.id, 2);
    expect(
      controller.view!.membershipExpiresOn!.value,
      DateTime.utc(2028, 1, 1),
    );
    expect(controller.view!.benefitsReturnedAmount!.value, '7.00');
    expect(controller.canManage, isFalse);

    final managed = CustomerDetailController(
      repository,
      isAccessDenied: (failure) => identical(failure, denied),
    );
    addTearDown(managed.dispose);
    final opening = managed.open(3, isFounder: true);
    repository.pending[3]!.complete(
      _view(3, expiresOn: DateTime.utc(2027, 1, 1), amount: '3.00'),
    );
    await opening;
    managed.beginEdit();
    final save = managed.save(managed.draft!);
    repository.update.completeError(denied);
    expect(await save, isFalse);
    expect(managed.accessLost, isTrue);
    expect(managed.view, isNull);
    expect(managed.draft, isNull);
    await tester.pump();
  });
}
