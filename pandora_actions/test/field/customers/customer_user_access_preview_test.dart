import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/people_lookup/people_lookup_repository.dart';
import 'package:pandora_actions/field/features/customer/customer_detail_controller.dart';
import 'package:pandora_actions/field/features/customer/customer_models.dart';
import 'package:pandora_actions/field/features/customer/customer_repository.dart';
import 'package:pandora_actions/field/features/customer/widgets/customer_user_access_section.dart';
import 'package:pandora_actions/field/style/field_visual_style.dart';

import '../home/home_audit_support.dart';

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

CustomerUser _user({
  required int userId,
  String? name = '授权测试员工',
  CustomerUserAccess access = const CustomerUserAccess(),
  DateTime? revokeAt,
  DateTime? createdAt,
}) => (
  userId: userId,
  name: name,
  access: access,
  createdAt: createdAt ?? DateTime(2026, 12, 1, 10, 23),
  revokeAt: revokeAt,
);

class _Repository implements CustomerRepository {
  List<CustomerUser> users = [];

  @override
  Future<CustomerView> loadCustomer(int id) async =>
      CustomerView(id: id, name: '测试客户', type: CustomerType.ordinary);

  @override
  Future<CustomerPage<CustomerUser>> listCustomerUsers(
    int id, {
    required int page,
    required int size,
  }) async => CustomerPage(
    items: users,
    page: page,
    size: size,
    total: users.length,
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _runCaptureSet(WidgetTester tester, String suffix) async {
  await tester.runAsync(loadEmbeddedHomeFont);
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 844);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final output = homeAuditCacheDirectory('add-customer-authorization-expiry');
  final dark = suffix == 'dark';

  Future<void> show(Widget page, String keyName) async {
    await tester.pumpWidget(
      MaterialApp(
        key: ValueKey(keyName),
        theme: FieldVisualStyle.classic.theme(
          dark ? Brightness.dark : Brightness.light,
        ),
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

  Widget section(CustomerDetailController customer) => Scaffold(
    body: CustomerUserAccessSection(customer: customer, directory: _People()),
  );

  // 新增授权：紧凑表单与四项开关。
  final createRepository = _Repository()..users = [];
  final createCustomer = CustomerDetailController(
    createRepository,
    isAccessDenied: (_) => false,
  );
  addTearDown(createCustomer.dispose);
  await createCustomer.open(4, isFounder: true);
  await show(section(createCustomer), 'create-$suffix');
  await tester.tap(find.byTooltip('添加授权人员'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('授权测试员工'));
  await tester.tap(find.text('确认'));
  await tester.pumpAndSettle();
  await capture('01-access-create-form-$suffix');

  // 编辑有效授权：已有收回时刻。
  final editRepository = _Repository()
    ..users = [
      _user(
        userId: 8,
        access: const CustomerUserAccess(
          canViewContact: true,
          canViewMembership: true,
        ),
        revokeAt: DateTime(2027, 1, 15, 18, 30),
      ),
    ];
  final editCustomer = CustomerDetailController(
    editRepository,
    isAccessDenied: (_) => false,
  );
  addTearDown(editCustomer.dispose);
  await editCustomer.open(4, isFounder: true);
  await show(section(editCustomer), 'edit-$suffix');
  await tester.tap(find.text('授权测试员工'));
  await tester.pumpAndSettle();
  expect(find.text('编辑授权'), findsOneWidget);
  expect(find.text('2027.01.15 18:30'), findsOneWidget);
  await capture('02-access-edit-form-$suffix');

  // 共用日历时分弹窗（showPaperDateTimePicker）。
  await tester.tap(find.byKey(const Key('customer-user-revoke-at')));
  await tester.pumpAndSettle();
  expect(find.text('2027年1月'), findsOneWidget);
  await capture('03-access-date-time-picker-$suffix');
}

void main() {
  testWidgets('capture light theme renders', (tester) async {
    await _runCaptureSet(tester, 'light');
  });

  testWidgets('capture dark theme renders', (tester) async {
    await _runCaptureSet(tester, 'dark');
  });
}
