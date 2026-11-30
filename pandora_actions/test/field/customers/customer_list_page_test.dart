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
  final membershipPages = <int>[];

  @override
  Future<CustomerPage<MembershipDefinition>> listMemberships({
    required int page,
    required int size,
  }) async {
    membershipPages.add(page);
    final members = List.generate(
      21,
      (index) =>
          (id: index + 1, name: '会员 ${index + 1}', benefitsContent: '权益'),
    );
    return CustomerPage(
      items: members.skip(page * size).take(size).toList(),
      page: page,
      size: size,
      total: members.length,
    );
  }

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
  testWidgets('会员目录第二页及total', (tester) async {
    final repository = _Directory([_enterprise]);
    await tester.pumpWidget(_directory(repository, founder: true));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('会员目录'));
    await tester.pumpAndSettle();
    final dialog = find.byType(AlertDialog);
    final list = find.descendant(of: dialog, matching: find.byType(Scrollable));
    final more = find.text('加载更多（共 21 项）');
    await tester.scrollUntilVisible(more.hitTestable(), 220, scrollable: list);
    await tester.tap(more);
    await tester.pumpAndSettle();
    expect(repository.membershipPages, [0, 1]);
    expect(find.text('会员 20'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('会员 21').hitTestable(),
      160,
      scrollable: list,
    );
    expect(find.text('会员 21'), findsOneWidget);
    expect(more, findsNothing);
  });

  testWidgets('创始人与管理员看到不同集合', (tester) async {
    const founderOnly = CustomerView(
      id: 3,
      name: '仅创始人可见',
      type: CustomerType.enterprise,
    );
    final founder = _Directory([_enterprise, _ordinary, founderOnly]);
    await tester.pumpWidget(_directory(founder, founder: true));
    await tester.pumpAndSettle();
    expect(find.text('企业'), findsNWidgets(2));
    expect(find.text('普通'), findsOneWidget);
    expect(find.byTooltip('新建客户'), findsOneWidget);
    expect(find.text('会员'), findsOneWidget);

    final admin = _Directory([_enterprise, _ordinary]);
    await tester.pumpWidget(_directory(admin, founder: false));
    await tester.pumpAndSettle();
    expect(find.text(_ordinary.name), findsOneWidget);
    expect(find.text(_enterprise.name), findsOneWidget);
    expect(find.text('企业'), findsOneWidget);
    expect(find.text('普通'), findsOneWidget);
    expect(find.text(founderOnly.name), findsNothing);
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
