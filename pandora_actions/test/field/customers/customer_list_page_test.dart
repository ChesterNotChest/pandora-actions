import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/customer/customer_list_controller.dart';
import 'package:pandora_actions/field/features/customer/customer_models.dart';
import 'package:pandora_actions/field/features/customer/customer_repository.dart';
import 'package:pandora_actions/field/features/customer/customer_route_pages.dart';
import 'package:pandora_actions/field/pages/field_customer_list_page.dart';

class _Directory implements CustomerRepository {
  _Directory(this.visible);

  final List<CustomerView> visible;
  final requests = <(String, int)>[];
  bool failNextPage = false;

  @override
  int get directoryRevision => 0;

  @override
  Future<CustomerPage<CustomerView>> listCustomers({
    required String keyword,
    required int page,
    required int size,
  }) async {
    requests.add((keyword, page));
    if (page == 1 && failNextPage) {
      failNextPage = false;
      throw StateError('page unavailable');
    }
    final matches = visible.where(
      (customer) => customer.name.contains(keyword),
    );
    return CustomerPage(
      items: matches.skip(page * size).take(size).toList(),
      page: page,
      size: size,
      total: matches.length,
    );
  }

  @override
  Future<CustomerDirectoryPage> listCustomerDirectory({
    required String keyword,
    required int page,
    required int size,
    String? customerType,
  }) async {
    final result = await listCustomers(
      keyword: keyword,
      page: page,
      size: size,
    );
    final all = visible
        .where((customer) => customer.name.contains(keyword))
        .toList();
    final byKey = <String, List<CustomerView>>{};
    for (final customer in all) {
      final key = customer.name.isEmpty ? '#' : customer.name[0].toUpperCase();
      final normalized = RegExp(r'^[A-Z]$').hasMatch(key) ? key : '#';
      byKey.putIfAbsent(normalized, () => []).add(customer);
    }
    var offset = 0;
    final sections = <CustomerDirectorySection>[];
    final orderedKeys = [
      ...byKey.keys.where((k) => k != '#'),
      if (byKey.containsKey('#')) '#',
    ];
    orderedKeys.sort((a, b) => a == '#' ? 1 : (b == '#' ? -1 : a.compareTo(b)));
    for (final key in orderedKeys) {
      final list = byKey[key]!;
      sections.add(
        CustomerDirectorySection(
          key: key,
          count: list.length,
          firstOffset: offset,
        ),
      );
      offset += list.length;
    }
    return CustomerDirectoryPage(sections: sections, result: result);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const _enterprise = CustomerView(
  id: 1,
  name: '企业客户甲',
  type: CustomerType.enterprise,
);
const _ordinary = CustomerView(
  id: 2,
  name: '个人客户乙',
  type: CustomerType.personal,
);

Widget _directory(_Directory repository, {required bool founder}) =>
    MaterialApp(
      home: CustomerDirectoryRoute(
        key: ObjectKey(repository),
        repository: repository,
        isFounder: founder,
      ),
    );

void main() {
  testWidgets('创始人新建与管理员只读', (tester) async {
    const founderOnly = CustomerView(
      id: 3,
      name: '仅创始人可见',
      type: CustomerType.enterprise,
    );
    final founder = _Directory([_enterprise, _ordinary, founderOnly]);
    await tester.pumpWidget(_directory(founder, founder: true));
    await tester.pumpAndSettle();
    expect(find.text('企业'), findsNWidgets(2));
    expect(find.text('个人'), findsOneWidget);
    expect(find.text('普通'), findsNothing);
    expect(find.byTooltip('新建客户'), findsOneWidget);
    expect(find.text('会员'), findsNothing);
    expect(find.byTooltip('导入客户 Excel'), findsNothing);
    expect(find.text('导入'), findsNothing);
    expect(find.byTooltip('会员目录'), findsNothing);

    final admin = _Directory([_enterprise, _ordinary]);
    await tester.pumpWidget(_directory(admin, founder: false));
    await tester.pumpAndSettle();
    expect(find.text(_ordinary.name), findsOneWidget);
    expect(find.text(_enterprise.name), findsOneWidget);
    expect(find.text('企业'), findsOneWidget);
    expect(find.text('个人'), findsOneWidget);
    expect(find.text('普通'), findsNothing);
    expect(find.text(founderOnly.name), findsNothing);
    expect(find.byTooltip('新建客户'), findsNothing);
    expect(find.text('会员'), findsNothing);
    expect(find.text('导入'), findsNothing);

    int? opened;
    final controller = CustomerPagedController<CustomerView>(
      (_, page, size) async => CustomerPage(
        items: const [_enterprise],
        page: page,
        size: size,
        total: 1,
      ),
      initialPage: const CustomerPage(
        items: [_enterprise],
        page: 0,
        size: 20,
        total: 1,
      ),
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: FieldCustomerListPage(
          controller: controller,
          onOpenCustomer: (id) => opened = id,
          onCreateCustomer: () {},
        ),
      ),
    );
    await tester.tap(find.text(_enterprise.name));
    expect(opened, _enterprise.id, reason: '点击客户行进入详情后原位维护');
  });

  testWidgets('列表失败分页与搜索', (tester) async {
    final repository = _Directory([
      for (var id = 1; id <= 21; id++)
        CustomerView(id: id, name: '客户 $id', type: CustomerType.personal),
    ])..failNextPage = true;
    final controller = customerListController(repository);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: FieldCustomerListPage(
          controller: controller,
          onOpenCustomer: (_) {},
          onCreateCustomer: () {},
        ),
      ),
    );
    await controller.loadNext();
    await tester.pumpAndSettle();
    final more = find.text('加载更多（共 21 位客户）');
    final search = find.byType(TextField);
    await tester.enterText(search, '客户');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    final list = find.descendant(
      of: find.byType(ListView),
      matching: find.byType(Scrollable),
    );
    await tester.scrollUntilVisible(more, 250, scrollable: list);
    await tester.tap(more);
    await tester.pumpAndSettle();
    expect(find.text('客户 20'), findsOneWidget);
    expect(find.text('客户 21'), findsNothing);
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).controller.text,
      '客户',
    );
    await tester.tap(find.text('客户读取失败，重试'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('客户 21'), 250, scrollable: list);
    expect(repository.requests, [('', 0), ('客户', 0), ('客户', 1), ('客户', 1)]);

    await tester.enterText(find.byType(TextField), '  客户 21  ');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(repository.requests.last, ('客户 21', 0));
    expect(find.text('客户 21'), findsOneWidget);
    expect(find.text('客户 20'), findsNothing);
    expect(more, findsNothing);
  });
}
