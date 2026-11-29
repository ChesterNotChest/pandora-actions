import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/customer/customer_models.dart';
import 'package:pandora_actions/field/features/customer/customer_repository.dart';
import 'package:pandora_actions/field/features/customer/customer_route_pages.dart';

class _Directory implements CustomerRepository {
  _Directory(this.visible);

  final List<CustomerView> visible;
  final requests = <(String, int)>[];
  bool failNextPage = false;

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
  type: CustomerType.ordinary,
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
  testWidgets('创始人与管理员看到不同集合', (tester) async {
    final founder = _Directory([_enterprise, _ordinary]);
    await tester.pumpWidget(_directory(founder, founder: true));
    await tester.pumpAndSettle();
    expect(find.text('企业'), findsOneWidget);
    expect(find.text('普通'), findsOneWidget);
    expect(find.byTooltip('新建客户'), findsOneWidget);
    expect(find.text('会员'), findsOneWidget);

    final admin = _Directory([_ordinary]);
    await tester.pumpWidget(_directory(admin, founder: false));
    await tester.pumpAndSettle();
    expect(find.text(_ordinary.name), findsOneWidget);
    expect(find.text(_enterprise.name), findsNothing);
    expect(find.byTooltip('新建客户'), findsNothing);
    expect(find.text('会员'), findsNothing);
  });

  testWidgets('列表失败分页与搜索', (tester) async {
    final repository = _Directory([
      for (var id = 1; id <= 21; id++)
        CustomerView(id: id, name: '客户 $id', type: CustomerType.ordinary),
    ])..failNextPage = true;
    await tester.pumpWidget(_directory(repository, founder: true));
    await tester.pumpAndSettle();
    final more = find.text('加载更多（共 21 位客户）');
    final list = find.descendant(
      of: find.byType(ListView),
      matching: find.byType(Scrollable),
    );
    await tester.scrollUntilVisible(more, 250, scrollable: list);
    await tester.tap(more);
    await tester.pumpAndSettle();
    expect(find.text('客户 20'), findsOneWidget);
    expect(find.text('客户 21'), findsNothing);
    await tester.tap(find.text('客户读取失败，重试'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('客户 21'), 250, scrollable: list);
    expect(repository.requests, [('', 0), ('', 1), ('', 1)]);

    await tester.enterText(find.byType(TextField), '  客户 21  ');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(repository.requests.last, ('客户 21', 0));
    expect(find.text('客户 21'), findsOneWidget);
    expect(find.text('客户 20'), findsNothing);
    expect(more, findsNothing);
  });
}
