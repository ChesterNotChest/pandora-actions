import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/customer/customer_detail_controller.dart';
import 'package:pandora_actions/field/features/customer/customer_models.dart';
import 'package:pandora_actions/field/features/customer/customer_repository.dart';
import 'package:pandora_actions/field/pages/field_customer_detail_page.dart';

class _Repository implements CustomerRepository {
  final pending = <int, Completer<CustomerView>>{};
  final update = Completer<CustomerView>();
  final pageCalls = <(String, int, int, int)>[];

  @override
  Future<CustomerPage<CustomerBenefit>> listCustomerBenefits(
    int id, {
    required int page,
    required int size,
  }) async {
    pageCalls.add(('benefits', id, page, size));
    return CustomerPage(
      items: [_benefit(21)],
      page: page,
      size: size,
      total: 21,
    );
  }

  @override
  Future<CustomerPage<CustomerContract>> listCustomerContracts(
    int id, {
    required int page,
    required int size,
  }) async {
    pageCalls.add(('contracts', id, page, size));
    return CustomerPage(
      items: [_contract(21)],
      page: page,
      size: size,
      total: 21,
    );
  }

  @override
  Future<CustomerView> updateCustomer(int id, CustomerInput input) =>
      update.future;

  @override
  Future<CustomerView> loadCustomer(int id) =>
      pending.putIfAbsent(id, Completer<CustomerView>.new).future;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

CustomerBenefit _benefit(int id) => (
  relationId: id,
  name: '会员权益-$id',
  benefitsContent: '权益说明',
  startsOn: DateTime(2026, 1, 1),
  endsOn: DateTime(2026, 12, 31),
);

CustomerContract _contract(int id) =>
    (relationId: id, contractNo: '会员合同-$id', signedOn: DateTime(2026, 1, 1));

const _customer = CustomerView(
  id: 1,
  name: '测试企业',
  type: CustomerType.enterprise,
  address: CustomerProjection('测试地址'),
);

void main() {
  group('管理与只读历史加载第二页', () {
    test('切换客户后旧第二页不会追加', () async {
      final repository = _Repository();
      final controller = CustomerDetailController(
        repository,
        isAccessDenied: (_) => false,
      );
      addTearDown(controller.dispose);
      final first = controller.open(1, isFounder: false);
      repository.pending[1]!.complete(_customer);
      await first;
      final pending = Completer<CustomerPage<CustomerContract>>();
      final old = controller.collection<CustomerContract>(
        (id, page, size) {
          expect((id, page, size), (1, 1, 20));
          return pending.future;
        },
        initialPage: CustomerPage(
          items: List.generate(20, (index) => _contract(index + 1)),
          page: 0,
          size: 20,
          total: 21,
        ),
      );
      addTearDown(old.dispose);
      final next = old.loadNext();
      final second = controller.open(2, isFounder: false);
      repository.pending[2]!.complete(
        const CustomerView(id: 2, name: '新客户', type: CustomerType.ordinary),
      );
      await second;
      pending.complete(
        CustomerPage(items: [_contract(21)], page: 1, size: 20, total: 21),
      );
      await next;
      expect(controller.view!.id, 2);
      expect(controller.view!.membershipContracts, isNull);
      expect(old.items, hasLength(20));
    });
  });

  group('两类会员可见性分开', () {
    testWidgets('三种授权投影', (tester) async {
      final repository = _Repository();
      final controller = CustomerDetailController(
        repository,
        isAccessDenied: (_) => false,
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: FieldCustomerDetailPage(controller: controller, onBack: () {}),
        ),
      );
      for (final id in [1, 2, 3]) {
        final pending = controller.open(id, isFounder: false);
        repository.pending[id]!.complete(
          CustomerView(
            id: id,
            name: '客户 $id',
            type: CustomerType.ordinary,
            membershipBenefits: id == 1
                ? CustomerPage(
                    items: [_benefit(1)],
                    page: 0,
                    size: 20,
                    total: 1,
                  )
                : null,
            membershipContracts: id == 2
                ? CustomerPage(
                    items: [_contract(2)],
                    page: 0,
                    size: 20,
                    total: 1,
                  )
                : null,
          ),
        );
        await pending;
        await tester.pumpAndSettle();
        expect(find.text('会员权益'), id == 1 ? findsOneWidget : findsNothing);
        expect(find.text('会员合同'), id == 2 ? findsOneWidget : findsNothing);
        expect(find.text('人员授权'), findsNothing);
        expect(find.byTooltip('资料编辑'), findsNothing);
        expect(find.textContaining('加载更多'), findsNothing);
      }
    });
  });

  testWidgets('只读会员权益和合同各自加载第 21 条', (tester) async {
    final repository = _Repository();
    final controller = CustomerDetailController(
      repository,
      isAccessDenied: (_) => false,
    );
    addTearDown(controller.dispose);
    final open = controller.open(1, isFounder: false);
    repository.pending[1]!.complete(
      CustomerView(
        id: 1,
        name: '测试客户',
        type: CustomerType.ordinary,
        membershipBenefits: CustomerPage(
          items: List.generate(20, (index) => _benefit(index + 1)),
          page: 0,
          size: 20,
          total: 21,
        ),
        membershipContracts: CustomerPage(
          items: List.generate(20, (index) => _contract(index + 1)),
          page: 0,
          size: 20,
          total: 21,
        ),
      ),
    );
    await open;
    await tester.pumpWidget(
      MaterialApp(
        home: FieldCustomerDetailPage(controller: controller, onBack: () {}),
      ),
    );
    await tester.pumpAndSettle();
    expect(repository.pageCalls, isEmpty);
    final more = find.text('加载更多（共 21 条）');
    final visibleMore = more.hitTestable();
    await tester.scrollUntilVisible(visibleMore, 200);
    await tester.tap(visibleMore);
    await tester.pumpAndSettle();
    expect(repository.pageCalls, [('benefits', 1, 1, 20)]);
    expect(find.textContaining('会员权益-21'), findsOneWidget);
    expect(find.textContaining('会员合同-21'), findsNothing);

    await tester.scrollUntilVisible(visibleMore, 200);
    await tester.tap(visibleMore);
    await tester.pumpAndSettle();
    expect(repository.pageCalls, [
      ('benefits', 1, 1, 20),
      ('contracts', 1, 1, 20),
    ]);
    expect(find.textContaining('会员合同-21'), findsOneWidget);
    expect(more, findsNothing);
  });

  test('失权后清空资料和编辑草稿', () async {
    final repository = _Repository();
    final denied = StateError('forbidden');
    final controller = CustomerDetailController(
      repository,
      isAccessDenied: (failure) => identical(failure, denied),
    );
    addTearDown(controller.dispose);
    final open = controller.open(1, isFounder: true);
    repository.pending[1]!.complete(_customer);
    await open;
    controller.beginEdit();
    final save = controller.save(controller.draft!);
    repository.update.completeError(denied);

    expect(await save, isFalse);
    expect(controller.accessLost, isTrue);
    expect(controller.canManage, isFalse);
    expect(controller.view, isNull);
    expect(controller.draft, isNull);
    expect(controller.saving, isFalse);
  });

  group('原位编辑和只读身份', () {
    testWidgets('founder edits in place and cancelling restores read mode', (
      tester,
    ) async {
      final repository = _Repository();
      final controller = CustomerDetailController(
        repository,
        isAccessDenied: (_) => false,
      );
      addTearDown(controller.dispose);
      unawaited(controller.open(1, isFounder: true));
      repository.pending[1]!.complete(_customer);
      await tester.pumpWidget(
        MaterialApp(
          home: FieldCustomerDetailPage(controller: controller, onBack: () {}),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('测试企业'), findsOneWidget);
      await tester.tap(find.text('资料编辑'));
      await tester.pumpAndSettle();
      expect(find.byType(Form), findsOneWidget);
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
      expect(find.byType(Form), findsNothing);
      expect(find.text('测试企业'), findsOneWidget);
    });

    testWidgets(
      'read-only view renders only the published contract projection',
      (tester) async {
        final repository = _Repository();
        final controller = CustomerDetailController(
          repository,
          isAccessDenied: (_) => false,
        );
        addTearDown(controller.dispose);
        unawaited(controller.open(1, isFounder: false));
        repository.pending[1]!.complete(
          CustomerView(
            id: 1,
            name: '测试企业',
            type: CustomerType.enterprise,
            membershipContracts: CustomerPage(
              items: [
                (relationId: 2, contractNo: '合同-01', signedOn: DateTime(2026)),
              ],
              page: 0,
              size: 20,
              total: 1,
            ),
          ),
        );
        await tester.pumpWidget(
          MaterialApp(
            home: FieldCustomerDetailPage(
              controller: controller,
              onBack: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('资料编辑'), findsNothing);
        expect(find.text('地址'), findsNothing);
        expect(find.text('会员权益'), findsNothing);
        expect(find.text('会员合同'), findsOneWidget);
        expect(find.textContaining('合同-01'), findsOneWidget);
      },
    );
  });

  test('失权和切换不串数据：迟到的详情响应无法覆盖新目标', () async {
    final repository = _Repository();
    final controller = CustomerDetailController(
      repository,
      isAccessDenied: (_) => false,
    );
    addTearDown(controller.dispose);
    final first = controller.open(1, isFounder: true);
    final second = controller.open(2, isFounder: false);
    repository.pending[2]!.complete(
      const CustomerView(id: 2, name: '新客户', type: CustomerType.ordinary),
    );
    await second;
    repository.pending[1]!.complete(_customer);
    await first;
    expect(controller.view?.id, 2);
    expect(controller.canManage, isFalse);
  });
}
