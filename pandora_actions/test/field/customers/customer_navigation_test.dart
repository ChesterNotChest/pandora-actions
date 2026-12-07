import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/runtime/runtime_scope.dart';
import 'package:pandora_actions/field/field_app.dart';
import 'package:pandora_actions/field/features/customer/customer_models.dart';
import 'package:pandora_actions/field/features/customer/customer_repository.dart';
import 'package:pandora_actions/field/navigation/field_page_router.dart';
import 'package:pandora_actions/field/navigation/field_routes.dart';
import 'package:pandora_actions/field/pages/field_customer_list_page.dart';

import '../navigation/support/field_auth_harness.dart';

class _Repository implements CustomerRepository {
  static const view = CustomerView(
    id: 12,
    name: '企业客户样例',
    type: CustomerType.enterprise,
  );

  @override
  Future<CustomerView> loadCustomer(int id) async {
    if (id != view.id) throw AppFailure.forbidden();
    return view;
  }

  @override
  Future<CustomerPage<CustomerLiaison>> listCustomerLiaisons(
    int customerId, {
    required int page,
    required int size,
  }) async => CustomerPage(items: const [], page: page, size: size, total: 0);

  @override
  Future<CustomerPage<CustomerView>> listCustomers({
    required String keyword,
    required int page,
    required int size,
  }) async => CustomerPage(items: [view], page: page, size: size, total: 1);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('客户入口与五栏保持', (tester) async {
    final runtime = await FieldAuthHarness.signedInRuntime();
    addTearDown(runtime.dispose);
    await tester.pumpWidget(
      RuntimeScope(
        handle: runtime,
        child: FieldApp(customerRepositoryFactory: (_) => _Repository()),
      ),
    );
    await pumpFrames(tester);
    final nav = find.byType(NavigationBar);
    final original = tester.widget<NavigationBar>(nav);
    final labels = original.destinations
        .cast<NavigationDestination>()
        .map((destination) => destination.label)
        .toList();
    expect(labels, hasLength(5));
    await tester.tap(find.text('我的').hitTestable().first);
    await pumpFrames(tester);
    final profileIndex = tester.widget<NavigationBar>(nav).selectedIndex;
    await tester.ensureVisible(find.text('客户'));
    await tester.tap(find.text('客户').hitTestable());
    await pumpFrames(tester);
    expect(find.byType(FieldCustomerListPage), findsOneWidget);
    expect(find.text(_Repository.view.name), findsOneWidget);
    await tester.tap(find.byTooltip('返回上一页'));
    await pumpFrames(tester);
    final restored = tester.widget<NavigationBar>(nav);
    expect(restored.selectedIndex, profileIndex);
    expect(
      restored.destinations.cast<NavigationDestination>().map(
        (destination) => destination.label,
      ),
      labels,
    );
  });

  testWidgets('customer detail returns to the same directory search or task', (
    tester,
  ) async {
    final repository = _Repository();
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    final router = GoRouter(
      initialLocation: FieldRoutes.profile,
      routes: [
        GoRoute(
          path: FieldRoutes.profile,
          builder: (context, _) => Scaffold(
            body: Column(
              children: [
                TextButton(
                  onPressed: () => context.push(FieldRoutes.customers),
                  child: const Text('客户入口'),
                ),
                TextButton(
                  onPressed: () =>
                      context.push(FieldRoutes.taskDetailPath('6')),
                  child: const Text('任务入口'),
                ),
              ],
            ),
          ),
        ),
        GoRoute(
          path: FieldRoutes.taskDetail,
          builder: (context, _) => Scaffold(
            body: ListView(
              controller: scroll,
              children: [
                const SizedBox(height: 650),
                TextButton(
                  onPressed: () =>
                      context.push(FieldRoutes.customerDetailPath(12)),
                  child: const Text('原任务客户区'),
                ),
                const SizedBox(height: 650),
              ],
            ),
          ),
        ),
        for (final path in [FieldRoutes.customers, FieldRoutes.customerDetail])
          GoRoute(
            path: path,
            builder: (_, state) => FieldPageRouter.resolveCustomer(
              location: state.uri.toString(),
              repository: repository,
              isFounder: false,
            )!,
          ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.tap(find.text('客户入口'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '样例');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    await tester.tap(find.text('企业客户样例'));
    await tester.pumpAndSettle();
    expect(find.text('客户详情'), findsOneWidget);
    await tester.tap(find.byTooltip('返回上一页'));
    await tester.pumpAndSettle();
    expect(find.text('样例'), findsOneWidget);
    router.pop();
    await tester.pumpAndSettle();
    await tester.tap(find.text('任务入口'));
    await tester.pumpAndSettle();
    scroll.jumpTo(450);
    await tester.pumpAndSettle();
    final offset = scroll.offset;
    await tester.tap(find.text('原任务客户区'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('返回上一页'));
    await tester.pumpAndSettle();
    expect(find.text('原任务客户区'), findsOneWidget);
    expect(scroll.offset, offset);
    expect(FieldRoutes.topLevel, hasLength(5));

    router.go('${FieldRoutes.customerDetailPath(99)}?source=task');
    await tester.pumpAndSettle();
    expect(find.text('客户访问权限已失效'), findsOneWidget);
    expect(find.text('企业客户样例'), findsNothing);
    await tester.tap(find.byTooltip('返回上一页'));
    await tester.pumpAndSettle();
    expect(find.text('客户入口'), findsOneWidget);
    expect(find.text('搜索客户名称'), findsNothing);
  });
}
