import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/people_lookup/people_lookup_repository.dart';
import 'package:pandora_actions/field/features/customer/customer_detail_controller.dart';
import 'package:pandora_actions/field/features/customer/customer_models.dart';
import 'package:pandora_actions/field/features/customer/customer_repository.dart';
import 'package:pandora_actions/field/features/customer/widgets/customer_user_access_section.dart';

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

const _defaultName = '授权测试员工';

CustomerUser _user({
  required int userId,
  String? name = _defaultName,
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
  final calls = <String>[];
  final pages = <(int, int, int)>[];
  Object? listFailure;
  Object? writeFailure;
  bool paginate = false;
  bool? lastKeepRevokeAt;
  DateTime? lastRevokeAt;

  void _throwIfSet() {
    final failure = writeFailure;
    if (failure != null) throw failure;
  }

  @override
  Future<CustomerView> loadCustomer(int id) async =>
      CustomerView(id: id, name: '测试客户', type: CustomerType.ordinary);

  @override
  Future<CustomerPage<CustomerUser>> listCustomerUsers(
    int id, {
    required int page,
    required int size,
  }) async {
    final failure = listFailure;
    if (failure != null) throw failure;
    pages.add((id, page, size));
    if (paginate) {
      return CustomerPage(
        items: [
          for (var i = page * size + 1; i <= 21 && i <= (page + 1) * size; i++)
            _user(userId: i, name: '授权员工 $i'),
        ],
        page: page,
        size: size,
        total: 21,
      );
    }
    return CustomerPage(
      items: users,
      page: page,
      size: size,
      total: users.length,
    );
  }

  @override
  Future<void> createCustomerUser(
    int customerId,
    int userId,
    CustomerUserAccess access, {
    DateTime? revokeAt,
  }) async {
    calls.add('create');
    _throwIfSet();
    users = [_user(userId: userId, access: access, revokeAt: revokeAt)];
  }

  @override
  Future<void> setCustomerUser(
    int customerId,
    int userId,
    CustomerUserAccess access, {
    required bool keepRevokeAt,
    DateTime? revokeAt,
  }) async {
    calls.add('update');
    lastKeepRevokeAt = keepRevokeAt;
    lastRevokeAt = revokeAt;
    _throwIfSet();
    users = [
      for (final user in users)
        if (user.userId == userId)
          (
            userId: user.userId,
            name: user.name,
            access: access,
            createdAt: user.createdAt,
            revokeAt: keepRevokeAt ? user.revokeAt : revokeAt,
          )
        else
          user,
    ];
  }

  @override
  Future<void> removeCustomerUser(int customerId, int userId) async {
    calls.add('remove');
    users = [
      for (final user in users)
        if (user.userId != userId) user,
    ];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<CustomerDetailController> _open(
  WidgetTester tester,
  _Repository repository, {
  bool scrollable = false,
  bool denied = false,
}) async {
  final customer = CustomerDetailController(
    repository,
    isAccessDenied: (_) => denied,
  );
  addTearDown(customer.dispose);
  await customer.open(4, isFounder: true);
  Widget section() => CustomerUserAccessSection(
    key: ObjectKey(customer),
    customer: customer,
    directory: _People(),
  );
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: scrollable ? ListView(children: [section()]) : section(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return customer;
}

void main() {
  test('picker 分钟向上取整：恰整分钟取该分钟，带秒/毫秒进到下一分钟', () {
    final exact = earliestRevokeMinute(DateTime(2026, 12, 1, 10, 23));
    expect(exact, DateTime(2026, 12, 1, 10, 23));
    final withFraction = earliestRevokeMinute(
      DateTime(2026, 12, 1, 10, 23, 45, 123),
    );
    expect(withFraction, DateTime(2026, 12, 1, 10, 24));
  });

  test('picker 分钟下界跨小时与跨日', () {
    // 23:59:30 的下界进到次日 00:00。
    final crossDay = earliestRevokeMinute(DateTime(2026, 12, 1, 23, 59, 30));
    expect(crossDay, DateTime(2026, 12, 2));
    // 10:23:45 的下界跨到 10:24，不回到同分钟。
    final crossHour = earliestRevokeMinute(DateTime(2026, 12, 1, 10, 23, 45));
    expect(crossHour, DateTime(2026, 12, 1, 10, 24));
  });

  testWidgets('人员授权加载第二页并保留首批记录', (tester) async {
    final repository = _Repository()..paginate = true;
    await _open(tester, repository, scrollable: true);
    final more = find.text('加载更多（共 21 人）').hitTestable();
    await tester.scrollUntilVisible(more, 240);
    await tester.tap(more);
    await tester.pumpAndSettle();
    expect(repository.pages, [(4, 0, 20), (4, 1, 20)]);
    expect(find.text('授权员工 1'), findsOneWidget);
    expect(find.text('授权员工 21'), findsOneWidget);
    expect(more, findsNothing);
  });

  testWidgets('六项授权与真实姓名', (tester) async {
    final repository = _Repository();
    await _open(tester, repository);
    await tester.tap(find.byTooltip('添加授权人员'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('授权测试员工'));
    await tester.tap(find.text('确认'));
    await tester.pumpAndSettle();
    final switches = tester.widgetList<SwitchListTile>(
      find.byType(SwitchListTile),
    );
    expect(switches.map((tile) => tile.value), List.filled(6, false));
    expect(find.text('合同信息'), findsNothing);
    expect(find.text('新增授权'), findsOneWidget);
    expect(find.text('活动参与次数'), findsOneWidget);
    expect(find.text('未中奖次数'), findsOneWidget);
    await tester.tap(find.widgetWithText(SwitchListTile, '会员权益'));
    await tester.pump();
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    expect(repository.calls, ['create'], reason: '新增必须走创建，不得调用更新');
    expect(repository.users.single.userId, 8);
    expect(repository.users.single.name, '授权测试员工');
    expect(repository.users.single.access.canViewMembership, isTrue);
    expect(
      repository.users.single.access.canViewActivityParticipationCount,
      isFalse,
    );
    expect(repository.users.single.access.canViewNoWinCount, isFalse);
    expect(find.textContaining('长期有效'), findsWidgets);
    await tester.tap(find.text('收回'));
    await tester.pumpAndSettle();
    expect(repository.calls, ['create', 'remove']);
    expect(find.text('授权测试员工'), findsNothing);

    final unknown = _Repository()..users = [_user(userId: 8, name: null)];
    await _open(tester, unknown);
    expect(find.text('未知人员'), findsOneWidget);
    expect(find.text('员工 8'), findsNothing);
  });

  testWidgets('两个统计开关独立且默认关闭', (tester) async {
    final repository = _Repository();
    await _open(tester, repository);
    await tester.tap(find.byTooltip('添加授权人员'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('授权测试员工'));
    await tester.tap(find.text('确认'));
    await tester.pumpAndSettle();
    expect(find.byType(SwitchListTile), findsNWidgets(6));
    expect(
      tester
          .widgetList<SwitchListTile>(find.byType(SwitchListTile))
          .map((tile) => tile.value),
      List.filled(6, false),
    );
    await tester.tap(find.widgetWithText(SwitchListTile, '活动参与次数'));
    await tester.pump();
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    var access = repository.users.single.access;
    expect(access.canViewActivityParticipationCount, isTrue);
    expect(access.canViewNoWinCount, isFalse);

    await tester.tap(find.text('授权测试员工'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(SwitchListTile, '活动参与次数'));
    await tester.tap(find.widgetWithText(SwitchListTile, '未中奖次数'));
    await tester.pump();
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    access = repository.users.single.access;
    expect(access.canViewActivityParticipationCount, isFalse);
    expect(access.canViewNoWinCount, isTrue);
    expect(access.canViewContact, isFalse);
    expect(access.canViewMembership, isFalse);
  });

  testWidgets('名单只展示有效关系且按钮统一为收回', (tester) async {
    final repository = _Repository()..users = [_user(userId: 1, name: '有效员工')];
    await _open(tester, repository);
    expect(find.text('人工撤销'), findsNothing);
    expect(find.text('已到期待清理'), findsNothing);
    expect(find.text('重授授权'), findsNothing);
    expect(find.text('收回'), findsOneWidget);
    expect(find.textContaining('长期有效'), findsOneWidget);

    // 人工收回后行消失，不存在历史分组；再次添加走新增。
    await tester.tap(find.text('收回'));
    await tester.pumpAndSettle();
    expect(find.text('有效员工'), findsNothing);

    repository.users = [];
    await tester.tap(find.byTooltip('添加授权人员'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('授权测试员工'));
    await tester.tap(find.text('确认'));
    await tester.pumpAndSettle();
    expect(find.text('新增授权'), findsOneWidget);
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(repository.calls, ['remove', 'create']);
    expect(find.text('授权测试员工'), findsOneWidget);
  });

  testWidgets('到期后刷新名单即时消失且不阻挡再次授权', (tester) async {
    final repository = _Repository()..users = [_user(userId: 8, name: '到期员工')];
    await _open(tester, repository);
    expect(find.text('到期员工'), findsOneWidget);

    // 服务端到期即时失权：刷新返回空名单，无历史分组可维护。
    repository.users = [];
    await tester.tap(find.text('收回'));
    await tester.pumpAndSettle();
    expect(find.text('到期员工'), findsNothing);

    // 后台尚未清理的到期行不阻挡新建：再次授权走创建。
    repository.users = [];
    await tester.tap(find.byTooltip('添加授权人员'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('授权测试员工'));
    await tester.tap(find.text('确认'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(repository.calls.where((call) => call == 'create'), ['create']);
  });

  testWidgets('编辑有效行走更新：未动收回时间缺键保持', (tester) async {
    final repository = _Repository()
      ..users = [_user(userId: 8, revokeAt: DateTime(2027, 1, 1, 8, 0))];
    await _open(tester, repository);
    await tester.tap(find.text('授权测试员工'));
    await tester.pumpAndSettle();
    expect(find.text('编辑授权'), findsOneWidget);
    expect(find.text('2027.01.01 08:00'), findsOneWidget);
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(repository.calls, ['update'], reason: '已有行编辑只走更新，不重复创建');
    expect(repository.lastKeepRevokeAt, isTrue, reason: '未触碰收回时间 = 缺键保持');
  });

  testWidgets('清空收回时间发送显式 null 且长期有效', (tester) async {
    final repository = _Repository()
      ..users = [_user(userId: 8, revokeAt: DateTime(2027, 1, 1, 8, 0))];
    await _open(tester, repository);
    await tester.tap(find.text('授权测试员工'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('长期有效'));
    await tester.pumpAndSettle();
    expect(find.text('长期有效'), findsOneWidget);
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(repository.calls, ['update']);
    expect(repository.lastKeepRevokeAt, isFalse);
    expect(repository.lastRevokeAt, isNull);
    expect(find.textContaining('长期有效'), findsWidgets);
  });

  testWidgets('404/409 关闭失效编辑并刷新提示，400 保留草稿', (tester) async {
    final repository = _Repository()
      ..users = [_user(userId: 8)]
      ..writeFailure = AppFailure.notFound(statusCode: 404);
    await _open(tester, repository);
    await tester.tap(find.text('授权测试员工'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(find.text('授权已收回，请重新添加'), findsOneWidget);
    expect(find.text('编辑授权'), findsNothing, reason: '404 关闭失效编辑');
    expect(repository.pages.length, greaterThan(1), reason: '404 后刷新名单');

    repository.writeFailure = AppFailure.conflict(statusCode: 409);
    repository.users = [_user(userId: 8)];
    await tester.tap(find.text('授权测试员工'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(find.text('已有授权，请编辑现有记录'), findsOneWidget);
    expect(find.text('编辑授权'), findsNothing, reason: '409 关闭并刷新');

    repository.writeFailure = AppFailure.validation(
      '收回时间不得早于创建时间',
      fieldName: 'revokeAt',
      statusCode: 400,
    );
    repository.users = [_user(userId: 8)];
    await tester.tap(find.text('授权测试员工'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(find.text('收回时间无效'), findsOneWidget);
    expect(find.text('编辑授权'), findsOneWidget, reason: '400 保留草稿');
  });

  testWidgets('共用选择器完整初始化日期时分且取消保持原值', (tester) async {
    final original = DateTime(2027, 1, 15, 18, 30);
    final repository = _Repository()
      ..users = [_user(userId: 8, revokeAt: original)];
    await _open(tester, repository);
    await tester.tap(find.text('授权测试员工'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('customer-user-revoke-at')));
    await tester.pumpAndSettle();
    expect(find.text('2027年1月'), findsOneWidget);
    expect(find.text('18:30'), findsOneWidget);
    await tester.drag(
      find.byKey(const Key('paper-date-time-picker-hour')),
      const Offset(0, -90),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('paper-date-time-picker-cancel')));
    await tester.pumpAndSettle();
    expect(find.text('2027.01.15 18:30'), findsOneWidget);
    await tester.tap(find.byKey(const Key('customer-user-revoke-at')));
    await tester.pumpAndSettle();
    await tester.drag(
      find.byKey(const Key('paper-date-time-picker-hour')),
      const Offset(0, -90),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('paper-date-time-picker-confirm')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    final value = repository.lastRevokeAt!.toLocal();
    expect(
      (value.year, value.month, value.day, value.minute),
      (2027, 1, 15, 30),
    );
    expect(value.hour, isNot(18));
  });

  testWidgets('名单显示真实姓名与未知人员', (tester) async {
    final repository = _Repository()..users = [_user(userId: 8, name: null)];
    await _open(tester, repository);
    expect(find.text('未知人员'), findsOneWidget);
    expect(find.textContaining('ID 8'), findsOneWidget);
    expect(find.text('员工 8'), findsNothing);
  });

  testWidgets('本人失权时沿 handleFailure 清草稿并标记 accessLost', (tester) async {
    final repository = _Repository()
      ..listFailure = const AppFailure(FailureKind.forbidden, statusCode: 403);
    final customer = await _open(tester, repository, denied: true);
    expect(customer.accessLost, isTrue);
    expect(customer.view, isNull);
    expect(customer.draft, isNull);
    expect(customer.error, isA<AppFailure>());
  });
}
