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
import 'package:pandora_actions/field/pages/field_customer_directory_page.dart';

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
  int get directoryRevision => 0;

  @override
  Future<CustomerPage<CustomerView>> listCustomers({
    required String keyword,
    required int page,
    required int size,
  }) async => CustomerPage(items: [view], page: page, size: size, total: 1);

  @override
  Future<CustomerDirectoryPage> listCustomerDirectory({
    required String keyword,
    required int page,
    required int size,
    String? customerType,
  }) async {
    final matches = view.name.contains(keyword)
        ? const <CustomerView>[view]
        : const <CustomerView>[];
    return CustomerDirectoryPage(
      sections: matches.isEmpty
          ? const []
          : const [
              CustomerDirectorySection(key: 'Q', count: 1, firstOffset: 0),
            ],
      result: CustomerPage(
        items: page == 0 ? matches : const [],
        page: page,
        size: size,
        total: matches.length,
      ),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _RevisionRepository implements CustomerRepository {
  final entries = <(int, String, String)>[(1, 'A', '安客户'), (2, 'Z', '浙江商贸')];
  int revision = 0;
  final directoryRequests = <(String, int)>[];

  void bump() => revision++;

  CustomerDirectoryPage _page(String keyword, int page, int size) {
    final matches = entries.where((e) => e.$3.contains(keyword)).toList()
      ..sort((a, b) => a.$2.compareTo(b.$2));
    final sections = <CustomerDirectorySection>[];
    var offset = 0;
    for (final entry in matches) {
      if (sections.isNotEmpty && sections.last.key == entry.$2) {
        final last = sections.removeLast();
        sections.add(
          CustomerDirectorySection(
            key: last.key,
            count: last.count + 1,
            firstOffset: last.firstOffset,
          ),
        );
      } else {
        sections.add(
          CustomerDirectorySection(
            key: entry.$2,
            count: 1,
            firstOffset: offset,
          ),
        );
      }
      offset++;
    }
    return CustomerDirectoryPage(
      sections: sections,
      result: CustomerPage(
        items: matches
            .skip(page * size)
            .take(size)
            .map(
              (e) => CustomerView(
                id: e.$1,
                name: e.$3,
                type: CustomerType.enterprise,
              ),
            )
            .toList(),
        page: page,
        size: size,
        total: matches.length,
      ),
    );
  }

  @override
  int get directoryRevision => revision;

  @override
  Future<CustomerDirectoryPage> listCustomerDirectory({
    required String keyword,
    required int page,
    required int size,
    String? customerType,
  }) async {
    directoryRequests.add((keyword, page));
    return _page(keyword, page, size);
  }

  @override
  Future<CustomerPage<CustomerView>> listCustomers({
    required String keyword,
    required int page,
    required int size,
  }) async => throw StateError('legacy list must not be used');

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
    expect(find.byType(FieldCustomerDirectoryPage), findsOneWidget);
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
          path: FieldRoutes.home,
          builder: (context, _) =>
              const Scaffold(body: Center(child: Text('首页'))),
        ),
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
    expect(find.text('首页'), findsOneWidget);
    expect(find.text('客户入口'), findsNothing);
    expect(find.text('搜索客户名称'), findsNothing);
  });
  testWidgets('搜索结果详情返回按会话变更刷新', (tester) async {
    final repository = _RevisionRepository();
    final router = GoRouter(
      initialLocation: FieldRoutes.customers,
      routes: [
        GoRoute(
          path: FieldRoutes.customers,
          builder: (_, state) => FieldPageRouter.resolveCustomer(
            location: state.uri.toString(),
            repository: repository,
            isFounder: true,
          )!,
        ),
        GoRoute(
          path: FieldRoutes.customerDetail,
          builder: (context, state) => Scaffold(
            body: Column(
              children: [
                const Text('详情页'),
                TextButton(
                  onPressed: () => Navigator.of(context).maybePop(),
                  child: const Text('系统返回'),
                ),
                TextButton(
                  onPressed: () {
                    repository.bump();
                    repository.bump();
                    Navigator.of(context).pop();
                  },
                  child: const Text('保存返回'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '商贸');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(repository.directoryRequests, [('', 0), ('商贸', 0)]);

    await tester.tap(find.text('浙江商贸'));
    await tester.pumpAndSettle();
    expect(find.text('详情页'), findsOneWidget);
    await tester.tap(find.text('系统返回'));
    await tester.pumpAndSettle();
    expect(repository.directoryRequests, [('', 0), ('商贸', 0)]);
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).controller.text,
      '商贸',
    );

    await tester.tap(find.text('浙江商贸'));
    await tester.pumpAndSettle();
    repository.entries[1] = (2, 'Z', '浙江新商贸');
    await tester.tap(find.text('保存返回'));
    await tester.pumpAndSettle();
    expect(repository.directoryRequests, [('', 0), ('商贸', 0), ('商贸', 0)]);
    expect(find.text('浙江新商贸'), findsOneWidget);
    expect(find.text('浙江商贸'), findsNothing);
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).controller.text,
      '商贸',
    );
  });
}
