import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/customer/customer_models.dart';
import 'package:pandora_actions/field/features/customer/customer_repository.dart';
import 'package:pandora_actions/field/features/customer/customer_route_pages.dart';

class _Repository implements CustomerRepository {
  final submissions = <CustomerInput>[];

  @override
  int get directoryRevision => 0;

  @override
  Future<CustomerPage<CustomerView>> listCustomers({
    required String keyword,
    required int page,
    required int size,
  }) async => CustomerPage(items: [], page: page, size: size, total: 0);

  @override
  Future<CustomerDirectoryPage> listCustomerDirectory({
    required String keyword,
    required int page,
    required int size,
    String? customerType,
  }) async => CustomerDirectoryPage(
    sections: const [],
    result: CustomerPage(items: const [], page: page, size: size, total: 0),
  );

  @override
  Future<CustomerView> createCustomer(CustomerInput input) async {
    submissions.add(input);
    throw StateError('save unavailable');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Finder _field(String key) => find.descendant(
  of: find.byKey(Key(key)),
  matching: find.byType(EditableText),
);

void main() {
  testWidgets('客户资料含会员日期返利统计边界', (tester) async {
    final repository = _Repository();
    await tester.pumpWidget(
      MaterialApp(
        home: CustomerDirectoryRoute(repository: repository, isFounder: true),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('新建客户'));
    await tester.pumpAndSettle();

    final baseFields = find.descendant(
      of: find.byType(Form),
      matching: find.byType(EditableText),
    );
    expect(baseFields, findsNWidgets(9));
    final name = baseFields.at(0);
    final phone = baseFields.at(2);
    final expiresOn = _field('customer-membership-expires-on');
    final amount = _field('customer-benefits-returned-amount');
    final activity = _field('customer-activity-participation-count');
    final noWin = _field('customer-no-win-count');
    final save = find.text('保存');

    await tester.enterText(name, '会员字段客户');
    await tester.enterText(phone, '13800000000');
    await tester.enterText(expiresOn, '2026-02-31');
    await tester.enterText(amount, '9999999999999999.99');
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.text('请输入合法日期'), findsOneWidget);
    expect(repository.submissions, isEmpty);

    await tester.enterText(expiresOn, '2026-12-31');
    for (final invalid in <String>['-1', '10000000000000000', '1.234']) {
      await tester.enterText(amount, invalid);
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(find.text('金额必须非负，最多 16 位整数和 2 位小数'), findsOneWidget);
      expect(repository.submissions, isEmpty, reason: '非法金额 $invalid 不请求');
    }

    await tester.enterText(amount, '9999999999999999.99');
    await tester.enterText(activity, '-1');
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.text('次数必须为非负整数'), findsOneWidget);
    expect(repository.submissions, isEmpty);

    await tester.enterText(activity, '2147483648');
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.text('次数超出范围'), findsOneWidget);
    expect(repository.submissions, isEmpty);

    await tester.enterText(activity, '2147483647');
    await tester.enterText(noWin, '4');
    await tester.tap(save);
    await tester.pumpAndSettle();
    final submitted = repository.submissions.single;
    expect(submitted.membershipExpiresOn, DateTime.utc(2026, 12, 31));
    expect(submitted.benefitsReturnedAmount, '9999999999999999.99');
    expect(submitted.activityParticipationCount, 2147483647);
    expect(submitted.noWinCount, 4);
    expect(
      tester.widget<EditableText>(amount).controller.text,
      '9999999999999999.99',
    );
    expect(find.text('客户保存失败，请重试'), findsOneWidget);
    expect(find.byType(Form), findsOneWidget, reason: '失败保留草稿');
  });

  testWidgets('客户类型选项为个人和企业', (tester) async {
    final repository = _Repository();
    await tester.pumpWidget(
      MaterialApp(
        home: CustomerDirectoryRoute(repository: repository, isFounder: true),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('新建客户'));
    await tester.pumpAndSettle();

    final dropdown = find.byType(DropdownButtonFormField<CustomerType>);
    expect(dropdown, findsOneWidget);
    expect(find.text('个人'), findsOneWidget);
    expect(find.text('普通'), findsNothing);
    await tester.tap(dropdown);
    await tester.pumpAndSettle();
    expect(find.text('企业'), findsOneWidget);
    expect(find.text('个人'), findsWidgets);
    expect(find.text('普通'), findsNothing);
    await tester.tap(find.text('企业').last);
    await tester.pumpAndSettle();

    final name = find.descendant(
      of: find.byType(Form),
      matching: find.byType(EditableText),
    );
    await tester.enterText(name.first, '类型客户');
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(repository.submissions.single.customerType, CustomerType.enterprise);
    expect(repository.submissions.single.name, '类型客户');
  });

  testWidgets('新建客户原字段边界与手机号校验', (tester) async {
    final repository = _Repository();
    await tester.pumpWidget(
      MaterialApp(
        home: CustomerDirectoryRoute(repository: repository, isFounder: true),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('新建客户'));
    await tester.pumpAndSettle();

    final fields = find.descendant(
      of: find.byType(Form),
      matching: find.byType(EditableText),
    );
    final name = fields.at(0);
    final contact = fields.at(1);
    final phone = fields.at(2);
    final address = fields.at(3);
    final notes = fields.at(4);
    final save = find.text('保存');

    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.text('不能为空'), findsOneWidget);
    expect(repository.submissions, isEmpty);

    final maxName = '𠮷' * CustomerFieldLimits.name;
    await tester.enterText(name, '$maxName𠮷');
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.text('最多输入 128 个字符'), findsOneWidget);
    expect(repository.submissions, isEmpty);

    await tester.enterText(name, maxName);
    await tester.enterText(phone, '111');
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.text('请输入 11 位手机号'), findsOneWidget);
    expect(repository.submissions, isEmpty);

    await tester.enterText(phone, '138000000001');
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.text('最多输入 11 个字符'), findsOneWidget);
    expect(repository.submissions, isEmpty);

    await tester.enterText(phone, ' 13800000000 ');
    await tester.enterText(
      contact,
      '字' * (CustomerFieldLimits.contactName + 1),
    );
    await tester.enterText(address, '字' * (CustomerFieldLimits.address + 1));
    await tester.enterText(notes, '字' * (CustomerFieldLimits.notes + 1));
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.text('最多输入 64 个字符'), findsOneWidget);
    expect(find.text('最多输入 512 个字符'), findsOneWidget);
    expect(find.text('最多输入 2000 个字符'), findsOneWidget);
    expect(repository.submissions, isEmpty);

    await tester.enterText(contact, '字' * CustomerFieldLimits.contactName);
    await tester.enterText(address, '字' * CustomerFieldLimits.address);
    await tester.enterText(notes, '字' * CustomerFieldLimits.notes);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(repository.submissions.single.name, maxName);
    expect(repository.submissions.single.contactPhone, '13800000000');
    expect(
      repository.submissions.single.contactName?.length,
      CustomerFieldLimits.contactName,
    );
    expect(
      repository.submissions.single.address?.length,
      CustomerFieldLimits.address,
    );
    expect(
      repository.submissions.single.notes?.length,
      CustomerFieldLimits.notes,
    );
    expect(tester.widget<EditableText>(name).controller.text, maxName);
    expect(find.text('客户保存失败，请重试'), findsOneWidget);
  });
}
