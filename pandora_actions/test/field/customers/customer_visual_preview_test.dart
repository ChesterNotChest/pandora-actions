import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_card.dart';
import 'package:pandora_actions/field/features/customer/customer_list_controller.dart';
import 'package:pandora_actions/field/features/customer/customer_models.dart';
import 'package:pandora_actions/field/features/customer/customer_repository.dart';
import 'package:pandora_actions/field/features/customer/customer_route_pages.dart';
import 'package:pandora_actions/field/features/customer/widgets/task_customer_section.dart';
import 'package:pandora_actions/field/features/task_detail/task_detail_body.dart';
import 'package:pandora_actions/field/navigation/field_page_visibility.dart';
import 'package:pandora_actions/field/pages/field_customer_list_page.dart';
import 'package:pandora_actions/field/style/field_visual_style.dart';

import '../home/home_audit_support.dart';
import '../task_detail/fakes.dart';

class _PreviewRepository implements CustomerRepository {
  static const enterprise = CustomerView(
    id: 1,
    name: '星河科技',
    type: CustomerType.enterprise,
    contact: CustomerProjection((
      contactName: '林晓',
      contactPhone: '13800000000',
    )),
    address: CustomerProjection('上海市浦东新区'),
    notes: CustomerProjection('优先联系活动负责人'),
  );
  static const individual = CustomerView(
    id: 2,
    name: '陈雨',
    type: CustomerType.ordinary,
  );

  @override
  Future<CustomerPage<CustomerView>> listTaskCustomers(
    int taskId, {
    required int page,
    required int size,
  }) async =>
      CustomerPage(items: [enterprise], page: page, size: size, total: 1);

  @override
  Future<CustomerPage<CustomerView>> listTaskCandidates(
    int taskId, {
    required String keyword,
    required int page,
    required int size,
  }) async =>
      CustomerPage(items: [individual], page: page, size: size, total: 1);

  @override
  Future<CustomerView> loadCustomer(int id) async {
    if (id == 1) return enterprise;
    if (id == 2) {
      return CustomerView(
        id: 2,
        name: individual.name,
        type: individual.type,
        membershipBenefits: CustomerPage(
          items: [
            (
              relationId: 1,
              membershipId: 11,
              name: '年度会员',
              benefitsContent: '可参加会员专属活动',
              updatedAt: DateTime(2026, 1, 1),
            ),
          ],
          page: 0,
          size: 20,
          total: 1,
        ),
      );
    }
    return CustomerView(id: 3, name: enterprise.name, type: enterprise.type);
  }

  @override
  Future<CustomerPage<CustomerBenefit>> listCustomerBenefits(
    int customerId, {
    required int page,
    required int size,
  }) async => CustomerPage(
    items: [
      (
        relationId: 1,
        membershipId: 11,
        name: '年度会员',
        benefitsContent: '可参加会员专属活动',
        updatedAt: DateTime(2026, 1, 1),
      ),
    ],
    page: page,
    size: size,
    total: 1,
  );

  @override
  Future<CustomerPage<CustomerLiaison>> listCustomerLiaisons(
    int customerId, {
    required int page,
    required int size,
  }) async => CustomerPage(items: const [], page: page, size: size, total: 0);

  @override
  Future<CustomerPage<CustomerUser>> listCustomerUsers(
    int customerId, {
    required int page,
    required int size,
  }) async => CustomerPage(items: [], page: page, size: size, total: 0);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('capture narrow customer views using test records', (
    tester,
  ) async {
    await tester.runAsync(loadEmbeddedHomeFont);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final output = homeAuditCacheDirectory('customer-b-preview');
    final repository = _PreviewRepository();
    final taskVisibility = FieldPageVisibilityController();
    addTearDown(taskVisibility.dispose);
    final tasks = FakeTaskDetailRepository(view: buildView(id: '4'));

    Widget taskPage() => CustomerRepositoryScope(
      repository: repository,
      child: FieldPageScope(
        controller: taskVisibility,
        isVisible: true,
        child: TaskDetailBody(
          taskId: '4',
          repository: tasks,
          assigneeDirectory: FakeAssigneeDirectory(),
        ),
      ),
    );

    Future<void> revealTaskCustomers() async {
      final section = find.byType(TaskCustomerSection);
      await tester.scrollUntilVisible(
        section,
        160,
        scrollable: find
            .descendant(
              of: find.byType(ListView).first,
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await Scrollable.ensureVisible(tester.element(section), alignment: 0.4);
      await tester.pumpAndSettle();
      final card = find.descendant(
        of: section,
        matching: find.byType(PaperCard),
      );
      final bounds = tester.getRect(card);
      expect(bounds.left, greaterThanOrEqualTo(AppSpace.fieldPage));
      expect(390 - bounds.right, greaterThanOrEqualTo(AppSpace.fieldPage));
    }

    Future<void> show(
      Widget page, {
      bool dark = false,
      bool cheerful = false,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          theme:
              (cheerful ? FieldVisualStyle.cheerful : FieldVisualStyle.classic)
                  .theme(dark ? Brightness.dark : Brightness.light),
          builder: (_, child) =>
              RepaintBoundary(key: homeAuditBoundaryKey, child: child),
          home: page,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    Future<void> capture(String name) =>
        captureHomeAuditPng(tester, name, outputDirectory: output);

    final list = CustomerPagedController<CustomerView>(
      (_, page, size) async =>
          CustomerPage(items: [], page: page, size: size, total: 0),
      initialPage: const CustomerPage(
        items: [_PreviewRepository.enterprise, _PreviewRepository.individual],
        page: 0,
        size: 20,
        total: 2,
      ),
    );
    addTearDown(list.dispose);
    await show(
      FieldCustomerListPage(
        controller: list,
        onOpenCustomer: (_) {},
        onCreateCustomer: () {},
        onManageMemberships: () {},
      ),
    );
    await capture('01-founder-list');
    await show(
      CustomerDetailRoute(
        repository: repository,
        customerId: 1,
        isFounder: true,
      ),
    );
    await capture('02-founder-detail');
    await tester.tap(find.text('资料编辑'));
    await tester.pumpAndSettle();
    await capture('03-founder-inline-edit');
    await tester.enterText(find.byType(TextField).first, '');
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(find.text('不能为空'), findsOneWidget);
    await capture('04-founder-validation');
    await show(
      CustomerDetailRoute(
        repository: repository,
        customerId: 3,
        isFounder: false,
      ),
    );
    await capture('05-admin-contract-only');
    await show(
      CustomerDetailRoute(
        repository: repository,
        customerId: 2,
        isFounder: false,
      ),
      dark: true,
    );
    await capture('06-employee-benefits-dark');
    await show(taskPage());
    await revealTaskCustomers();
    await capture('07-task-customers');
    await tester.tap(find.byTooltip('关联客户'));
    await tester.pumpAndSettle();
    expect(find.text('选择客户'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await capture('08-task-customer-candidates');
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    await show(
      FieldCustomerListPage(
        controller: list,
        onOpenCustomer: (_) {},
        onCreateCustomer: () {},
        onManageMemberships: () {},
      ),
      cheerful: true,
    );
    await capture('09-cheerful-customer-list');
    expect(find.byKey(const ValueKey('cheerful-header-art')), findsOneWidget);
    await show(
      CustomerDetailRoute(
        repository: repository,
        customerId: 1,
        isFounder: true,
      ),
      cheerful: true,
    );
    await capture('10-cheerful-customer-detail');
    await tester.tap(find.byTooltip('资料编辑'));
    await tester.pumpAndSettle();
    await capture('11-cheerful-customer-edit');
    await show(taskPage(), cheerful: true);
    await revealTaskCustomers();
    await capture('12-cheerful-task-customers');
    await tester.tap(find.byTooltip('关联客户'));
    await tester.pumpAndSettle();
    await capture('13-cheerful-task-candidates');
  });
}
