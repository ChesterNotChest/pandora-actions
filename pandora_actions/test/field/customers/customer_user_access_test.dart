import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/people_lookup/people_lookup_repository.dart';
import 'package:pandora_actions/field/features/customer/customer_detail_controller.dart';
import 'package:pandora_actions/field/features/customer/customer_models.dart';
import 'package:pandora_actions/field/features/customer/customer_repository.dart';
import 'package:pandora_actions/field/features/customer/customer_route_pages.dart';
import 'package:pandora_actions/field/features/customer/widgets/customer_user_access_section.dart';

class _People implements PeopleLookupRepository {
  _People([List<LookupPerson>? people])
    : people =
          people ??
          const [
            LookupPerson(
              id: '8',
              name: '授权测试员工',
              username: 'u8',
              position: '员工',
            ),
          ];

  final List<LookupPerson> people;

  @override
  Future<List<PeopleLookupRow>> load(
    PeopleLookupLocation location, {
    required String keyword,
    required PeopleLookupScope scope,
  }) async => [for (final person in people) PeopleLookupRow.person(person)];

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
  final createCalls =
      <
        ({
          int customerId,
          int userId,
          CustomerUserAccess access,
          DateTime? revokeAt,
        })
      >[];
  final updateCalls =
      <
        ({
          int customerId,
          int userId,
          CustomerUserAccess access,
          bool keepRevokeAt,
          DateTime? revokeAt,
        })
      >[];
  final Map<int, String> names = {};
  final Map<int, Object> createFailures = {};
  final Set<int> conflictOnCreate = {};
  final Map<int, Object> updateFailures = {};
  final Map<int, Completer<void>> createGates = {};
  void Function(int userId)? onCreate;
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
    createCalls.add((
      customerId: customerId,
      userId: userId,
      access: access,
      revokeAt: revokeAt,
    ));
    onCreate?.call(userId);
    final scripted = createFailures[userId];
    if (scripted != null) throw scripted;
    if (conflictOnCreate.contains(userId)) {
      throw AppFailure.conflict(statusCode: 409);
    }
    _throwIfSet();
    final gate = createGates[userId];
    if (gate != null) await gate.future;
    users = [
      for (final user in users)
        if (user.userId != userId) user,
      _user(
        userId: userId,
        name: names[userId] ?? _defaultName,
        access: access,
        revokeAt: revokeAt,
      ),
    ];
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
    updateCalls.add((
      customerId: customerId,
      userId: userId,
      access: access,
      keepRevokeAt: keepRevokeAt,
      revokeAt: revokeAt,
    ));
    final scripted = updateFailures[userId];
    if (scripted != null) throw scripted;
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
  bool Function(Object)? accessDenied,
  PeopleLookupRepository? directory,
  DateTime Function()? now,
}) async {
  final customer = CustomerDetailController(
    repository,
    isAccessDenied: accessDenied ?? (_) => denied,
  );
  addTearDown(customer.dispose);
  await customer.open(4, isFounder: true);
  Widget section() => CustomerUserAccessSection(
    key: ObjectKey(customer),
    customer: customer,
    directory: directory ?? _People(),
    now: now,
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
    expect(find.text('批量授权（1 人）'), findsOneWidget);
    expect(find.text('活动参与次数'), findsOneWidget);
    expect(find.text('未中奖次数'), findsOneWidget);
    await tester.tap(find.widgetWithText(SwitchListTile, '会员权益'));
    await tester.pump();
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    expect(repository.calls, ['create'], reason: '新增必须走创建，不得调用更新');
    expect(repository.createCalls.single.revokeAt, isNull);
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
    expect(find.text('批量授权（1 人）'), findsOneWidget);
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

  testWidgets('多选选择器初始为空显示本次选择且叉除生效', (tester) async {
    final repository = _Repository()
      ..users = [_user(userId: 1, name: '已有授权员工')];
    final directory = _People(const [
      LookupPerson(id: '8', name: '甲员工', username: 'u8', position: '员工'),
      LookupPerson(id: '9', name: '乙员工', username: 'u9', position: '员工'),
    ]);
    await _open(tester, repository, directory: directory);

    await tester.tap(find.byTooltip('添加授权人员'));
    await tester.pumpAndSettle();
    expect(find.text('已选 0 人'), findsOneWidget);
    expect(find.byKey(const ValueKey('people-selected-1')), findsNothing);

    await tester.tap(find.text('甲员工'));
    await tester.tap(find.text('乙员工'));
    await tester.pump();
    expect(find.text('已选 2 人'), findsOneWidget);
    expect(find.byKey(const ValueKey('people-selected-8')), findsOneWidget);
    expect(find.byKey(const ValueKey('people-selected-9')), findsOneWidget);

    await tester.tap(find.byTooltip('移除 甲员工'));
    await tester.pump();
    expect(find.text('已选 1 人'), findsOneWidget);
    expect(find.byKey(const ValueKey('people-selected-8')), findsNothing);
    expect(find.byKey(const ValueKey('people-selected-9')), findsOneWidget);

    await tester.tap(find.text('确认'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('customer-user-bulk-dialog')), findsOneWidget);
    expect(find.text('批量授权（1 人）'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('customer-user-bulk-dialog')),
        matching: find.text('乙员工'),
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('customer-user-bulk-dialog')), findsNothing);
    expect(repository.calls, isEmpty);

    await tester.tap(find.byTooltip('添加授权人员'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('甲员工'));
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('customer-user-bulk-dialog')), findsNothing);
    expect(repository.calls, isEmpty);

    await tester.tap(find.byTooltip('添加授权人员'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('确认'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('customer-user-bulk-dialog')), findsNothing);
    expect(repository.calls, isEmpty);
  });

  testWidgets('选择返回校验详情代次并丢弃旧结果', (tester) async {
    final repository = _Repository();
    final directory = _People(const [
      LookupPerson(id: '8', name: '甲员工', username: 'u8', position: '员工'),
    ]);
    final customer = await _open(tester, repository, directory: directory);

    await tester.tap(find.byTooltip('添加授权人员'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('甲员工'));
    await customer.open(5, isFounder: true);
    await tester.pump();
    await tester.tap(find.text('确认'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('customer-user-bulk-dialog')), findsNothing);
    expect(repository.calls, isEmpty);
    expect(repository.pages.where((page) => page.$1 == 5), isEmpty);
  });

  testWidgets('统一配置多人共用六项开关与同一收回时刻', (tester) async {
    final repository = _Repository()
      ..names[8] = '甲员工'
      ..names[9] = '乙员工';
    final directory = _People(const [
      LookupPerson(id: '8', name: '甲员工', username: 'u8', position: '员工'),
      LookupPerson(id: '9', name: '乙员工', username: 'u9', position: '员工'),
    ]);
    await _open(tester, repository, directory: directory);
    await tester.tap(find.byTooltip('添加授权人员'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('甲员工'));
    await tester.tap(find.text('乙员工'));
    await tester.tap(find.text('确认'));
    await tester.pumpAndSettle();

    expect(find.text('批量授权（2 人）'), findsOneWidget);
    expect(find.byType(SwitchListTile), findsNWidgets(6));
    expect(
      tester
          .widgetList<SwitchListTile>(find.byType(SwitchListTile))
          .map((tile) => tile.value),
      List.filled(6, false),
    );
    await tester.tapAt(const Offset(4, 4));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('customer-user-bulk-dialog')), findsOneWidget);

    await tester.tap(find.widgetWithText(SwitchListTile, '会员权益'));
    await tester.tap(find.widgetWithText(SwitchListTile, '活动参与次数'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('customer-user-bulk-revoke-at')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('paper-date-time-picker')), findsOneWidget);
    final lower = earliestRevokeMinute(DateTime.now());
    await tester.tap(find.byKey(const Key('paper-date-time-picker-confirm')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('customer-user-bulk-dialog')), findsNothing);
    expect(repository.createCalls.map((call) => call.userId), [8, 9]);
    for (final call in repository.createCalls) {
      expect(call.access.canViewContact, isFalse);
      expect(call.access.canViewAddress, isFalse);
      expect(call.access.canViewNotes, isFalse);
      expect(call.access.canViewMembership, isTrue);
      expect(call.access.canViewActivityParticipationCount, isTrue);
      expect(call.access.canViewNoWinCount, isFalse);
      expect(call.revokeAt, isNotNull);
      expect(call.revokeAt, repository.createCalls.first.revokeAt);
      final local = call.revokeAt!.toLocal();
      expect(local.second, 0);
      expect(local.millisecond, 0);
      expect(local.isBefore(lower), isFalse);
    }
  });

  testWidgets('批量提交无关系先创建且409转更新显式覆盖', (tester) async {
    final repository = _Repository()
      ..names[8] = '甲员工'
      ..names[9] = '乙员工'
      ..users = [
        _user(
          userId: 9,
          name: '乙员工',
          access: const CustomerUserAccess(canViewContact: true),
          revokeAt: DateTime(2027, 1, 1, 8, 0),
          createdAt: DateTime(2026, 12, 1, 10, 23),
        ),
      ]
      ..conflictOnCreate.add(9);
    final directory = _People(const [
      LookupPerson(id: '8', name: '甲员工', username: 'u8', position: '员工'),
      LookupPerson(id: '9', name: '乙员工', username: 'u9', position: '员工'),
    ]);
    await _open(tester, repository, directory: directory);
    await tester.tap(find.byTooltip('添加授权人员'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('甲员工'));
    await tester.tap(find.text('乙员工'));
    await tester.tap(find.text('确认'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(SwitchListTile, '联系方式'));
    await tester.tap(find.widgetWithText(SwitchListTile, '未中奖次数'));
    await tester.pump();
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    expect(repository.createCalls.map((call) => call.userId), [8, 9]);
    expect(repository.updateCalls, hasLength(1));
    final update = repository.updateCalls.single;
    expect(update.userId, 9);
    expect(update.keepRevokeAt, isFalse);
    expect(update.revokeAt, isNull);
    expect(update.access.canViewContact, isTrue);
    expect(update.access.canViewNoWinCount, isTrue);
    expect(update.access.canViewMembership, isFalse);
    expect(repository.calls, ['create', 'create', 'update']);
    final updated = repository.users.firstWhere((user) => user.userId == 9);
    expect(updated.revokeAt, isNull);
    expect(updated.createdAt, DateTime(2026, 12, 1, 10, 23));
    expect(updated.name, '乙员工');
  });

  testWidgets('批量部分失败明示成功与失败并仅重试剩余', (tester) async {
    final repository = _Repository()
      ..names[8] = '甲员工'
      ..names[9] = '乙员工'
      ..names[10] = '丙员工'
      ..createFailures[9] = AppFailure.validation(
        '收回时间不得早于创建时间',
        fieldName: 'revokeAt',
        statusCode: 400,
      )
      ..conflictOnCreate.add(10)
      ..updateFailures[10] = AppFailure.notFound(statusCode: 404);
    final directory = _People(const [
      LookupPerson(id: '8', name: '甲员工', username: 'u8', position: '员工'),
      LookupPerson(id: '9', name: '乙员工', username: 'u9', position: '员工'),
      LookupPerson(id: '10', name: '丙员工', username: 'u10', position: '员工'),
    ]);
    await _open(tester, repository, directory: directory);
    await tester.tap(find.byTooltip('添加授权人员'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('甲员工'));
    await tester.tap(find.text('乙员工'));
    await tester.tap(find.text('丙员工'));
    await tester.tap(find.text('确认'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(SwitchListTile, '会员权益'));
    await tester.pump();
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('customer-user-bulk-dialog')), findsOneWidget);
    expect(find.text('成功：甲员工'), findsOneWidget);
    expect(find.text('失败：乙员工 — 收回时间无效'), findsOneWidget);
    expect(find.text('失败：丙员工 — 授权状态已变化，重试将重新创建'), findsOneWidget);
    expect(find.text('重试失败人员（2 人）'), findsOneWidget);
    expect(
      tester
          .widgetList<SwitchListTile>(find.byType(SwitchListTile))
          .every((tile) => tile.onChanged == null),
      isTrue,
    );

    repository.createFailures.remove(9);
    repository.conflictOnCreate.remove(10);
    repository.updateFailures.remove(10);
    await tester.tap(find.text('重试失败人员（2 人）'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('customer-user-bulk-dialog')), findsNothing);
    expect(
      repository.createCalls.where((call) => call.userId == 8),
      hasLength(1),
    );
    expect(
      repository.createCalls.where((call) => call.userId == 9),
      hasLength(2),
    );
    expect(
      repository.createCalls.where((call) => call.userId == 10),
      hasLength(2),
    );
    expect(repository.updateCalls, hasLength(1));
    for (final userId in [9, 10]) {
      final retried = repository.createCalls.lastWhere(
        (call) => call.userId == userId,
      );
      expect(retried.access.canViewMembership, isTrue);
      expect(retried.revokeAt, isNull);
    }
    expect(
      repository.users.where(
        (user) => user.userId == 8 || user.userId == 9 || user.userId == 10,
      ),
      hasLength(3),
    );
  });

  testWidgets('批量零成功400可改配置后重试', (tester) async {
    final repository = _Repository()
      ..names[8] = '甲员工'
      ..names[9] = '乙员工'
      ..createFailures[8] = AppFailure.validation(
        '收回时间不得早于创建时间',
        fieldName: 'revokeAt',
        statusCode: 400,
      )
      ..createFailures[9] = AppFailure.validation(
        '收回时间不得早于创建时间',
        fieldName: 'revokeAt',
        statusCode: 400,
      );
    final directory = _People(const [
      LookupPerson(id: '8', name: '甲员工', username: 'u8', position: '员工'),
      LookupPerson(id: '9', name: '乙员工', username: 'u9', position: '员工'),
    ]);
    await _open(tester, repository, directory: directory);
    await tester.tap(find.byTooltip('添加授权人员'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('甲员工'));
    await tester.tap(find.text('乙员工'));
    await tester.tap(find.text('确认'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    expect(find.text('失败：甲员工 — 收回时间无效'), findsOneWidget);
    expect(find.text('失败：乙员工 — 收回时间无效'), findsOneWidget);
    expect(find.text('重试失败人员（2 人）'), findsOneWidget);
    expect(
      tester
          .widgetList<SwitchListTile>(find.byType(SwitchListTile))
          .every((tile) => tile.onChanged != null),
      isTrue,
    );

    await tester.tap(find.widgetWithText(SwitchListTile, '联系方式'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('customer-user-bulk-revoke-at')));
    await tester.pumpAndSettle();
    final lower = earliestRevokeMinute(DateTime.now());
    await tester.tap(find.byKey(const Key('paper-date-time-picker-confirm')));
    await tester.pumpAndSettle();
    repository.createFailures.clear();
    await tester.tap(find.text('重试失败人员（2 人）'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('customer-user-bulk-dialog')), findsNothing);
    expect(repository.createCalls, hasLength(4));
    final retried = repository.createCalls.sublist(2);
    expect(retried.map((call) => call.userId), [8, 9]);
    for (final call in retried) {
      expect(call.access.canViewContact, isTrue);
      expect(call.revokeAt, isNotNull);
      expect(call.revokeAt, retried.first.revokeAt);
      expect(call.revokeAt!.toLocal().isBefore(lower), isFalse);
    }
  });

  testWidgets('批量提交失权中止与切换隔离迟到结果', (tester) async {
    final repository = _Repository()
      ..names[8] = '甲员工'
      ..names[9] = '乙员工'
      ..names[10] = '丙员工'
      ..createFailures[9] = const AppFailure(
        FailureKind.forbidden,
        statusCode: 403,
      );
    final directory = _People(const [
      LookupPerson(id: '8', name: '甲员工', username: 'u8', position: '员工'),
      LookupPerson(id: '9', name: '乙员工', username: 'u9', position: '员工'),
      LookupPerson(id: '10', name: '丙员工', username: 'u10', position: '员工'),
    ]);
    final customer = await _open(
      tester,
      repository,
      directory: directory,
      accessDenied: isCustomerAccessDenied,
    );
    await tester.tap(find.byTooltip('添加授权人员'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('甲员工'));
    await tester.tap(find.text('乙员工'));
    await tester.tap(find.text('丙员工'));
    await tester.tap(find.text('确认'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('保存'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(customer.accessLost, isTrue);
    expect(repository.calls, ['create', 'create']);
    expect(find.byKey(const Key('customer-user-bulk-dialog')), findsNothing);
    expect(find.text('本次成功：甲员工；未提交：乙员工、丙员工'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    final gateRepository = _Repository()..names[8] = '甲员工';
    final gate = Completer<void>();
    gateRepository.createGates[8] = gate;
    final gateDirectory = _People(const [
      LookupPerson(id: '8', name: '甲员工', username: 'u8', position: '员工'),
    ]);
    final switched = await _open(
      tester,
      gateRepository,
      directory: gateDirectory,
      accessDenied: isCustomerAccessDenied,
    );
    await tester.tap(find.byTooltip('添加授权人员'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('甲员工'));
    await tester.tap(find.text('确认'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('保存'));
    await tester.pump();
    await switched.open(5, isFounder: true);
    await tester.pump();
    gate.complete();
    await tester.pumpAndSettle();

    expect(switched.view?.id, 5);
    expect(find.byKey(const Key('customer-user-bulk-dialog')), findsNothing);
    expect(gateRepository.calls, ['create']);
    expect(gateRepository.pages.where((page) => page.$1 == 5), isEmpty);
  });

  testWidgets('批量弹窗叉除标签不收回旧授权且同步提交名单', (tester) async {
    final repository = _Repository()
      ..names[8] = '甲员工'
      ..names[9] = '乙员工'
      ..users = [
        _user(
          userId: 8,
          name: '甲员工',
          access: const CustomerUserAccess(canViewContact: true),
          revokeAt: DateTime(2027, 1, 1, 8, 0),
        ),
      ];
    final directory = _People(const [
      LookupPerson(id: '8', name: '甲员工', username: 'u8', position: '员工'),
      LookupPerson(id: '9', name: '乙员工', username: 'u9', position: '员工'),
    ]);
    await _open(tester, repository, directory: directory);
    await tester.tap(find.byTooltip('添加授权人员'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('甲员工'));
    await tester.tap(find.text('乙员工'));
    await tester.tap(find.text('确认'));
    await tester.pumpAndSettle();
    expect(find.text('批量授权（2 人）'), findsOneWidget);

    await tester.tap(find.byTooltip('移除 甲员工'));
    await tester.pump();
    expect(find.text('批量授权（1 人）'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('customer-user-bulk-selected-8')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey('customer-user-bulk-selected-9')),
      findsOneWidget,
    );
    expect(repository.calls, isEmpty, reason: '弹窗叉除不是收回旧授权');
    expect(repository.users.single.userId, 8);

    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(repository.createCalls.map((call) => call.userId), [9]);
    expect(repository.updateCalls, isEmpty);
    expect(repository.calls, ['create']);
    final preserved = repository.users.firstWhere((user) => user.userId == 8);
    expect(preserved.revokeAt, DateTime(2027, 1, 1, 8, 0));
    expect(preserved.access.canViewContact, isTrue);
  });

  testWidgets('批量弹窗继续选人回显当前选择并保留配置', (tester) async {
    final repository = _Repository()
      ..names[8] = '甲员工'
      ..names[9] = '乙员工'
      ..names[1] = '历史授权员工'
      ..users = [_user(userId: 1, name: '历史授权员工')];
    final directory = _People(const [
      LookupPerson(id: '8', name: '甲员工', username: 'u8', position: '员工'),
      LookupPerson(id: '9', name: '乙员工', username: 'u9', position: '员工'),
      LookupPerson(id: '1', name: '历史授权员工', username: 'u1', position: '员工'),
    ]);
    await _open(tester, repository, directory: directory);
    await tester.tap(find.byTooltip('添加授权人员'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('甲员工'));
    await tester.tap(find.text('确认'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(SwitchListTile, '会员权益'));
    await tester.tap(find.byKey(const Key('customer-user-bulk-revoke-at')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('paper-date-time-picker-confirm')));
    await tester.pumpAndSettle();
    final revokeText = tester
        .widgetList<Text>(
          find.descendant(
            of: find.byKey(const Key('customer-user-bulk-revoke-at')),
            matching: find.byType(Text),
          ),
        )
        .first
        .data;
    expect(revokeText, isNot('长期有效'));

    await tester.tap(find.byTooltip('继续选择授权人员'));
    await tester.pumpAndSettle();
    final picker = find.byKey(const Key('people-lookup-page'));
    expect(picker, findsOneWidget);
    expect(find.text('已选 1 人'), findsOneWidget);
    expect(find.byKey(const ValueKey('people-selected-8')), findsOneWidget);
    expect(find.byKey(const ValueKey('people-selected-1')), findsNothing);
    await tester.tap(find.descendant(of: picker, matching: find.text('乙员工')));
    await tester.pump();
    expect(find.text('已选 2 人'), findsOneWidget);
    await tester.tap(find.descendant(of: picker, matching: find.text('确认')));
    await tester.pumpAndSettle();

    expect(find.text('批量授权（2 人）'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('customer-user-bulk-selected-8')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('customer-user-bulk-selected-9')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('customer-user-bulk-selected-1')),
      findsNothing,
    );
    expect(
      tester
          .widget<SwitchListTile>(find.widgetWithText(SwitchListTile, '会员权益'))
          .value,
      isTrue,
    );
    expect(
      tester
          .widgetList<Text>(
            find.descendant(
              of: find.byKey(const Key('customer-user-bulk-revoke-at')),
              matching: find.byType(Text),
            ),
          )
          .first
          .data,
      revokeText,
    );

    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(repository.createCalls.map((call) => call.userId), [8, 9]);
    for (final call in repository.createCalls) {
      expect(call.access.canViewMembership, isTrue);
      expect(call.revokeAt, isNotNull);
      expect(call.revokeAt, repository.createCalls.first.revokeAt);
    }
  });

  testWidgets('批量弹窗继续选人取消无变化', (tester) async {
    final repository = _Repository()..names[8] = '甲员工';
    final directory = _People(const [
      LookupPerson(id: '8', name: '甲员工', username: 'u8', position: '员工'),
      LookupPerson(id: '9', name: '乙员工', username: 'u9', position: '员工'),
    ]);
    await _open(tester, repository, directory: directory);
    await tester.tap(find.byTooltip('添加授权人员'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('甲员工'));
    await tester.tap(find.text('确认'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(SwitchListTile, '联系方式'));
    await tester.pump();

    await tester.tap(find.byTooltip('继续选择授权人员'));
    await tester.pumpAndSettle();
    final picker = find.byKey(const Key('people-lookup-page'));
    await tester.tap(find.descendant(of: picker, matching: find.text('乙员工')));
    await tester.pump();
    await tester.tap(find.descendant(of: picker, matching: find.text('取消')));
    await tester.pumpAndSettle();

    expect(find.text('批量授权（1 人）'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('customer-user-bulk-selected-8')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('customer-user-bulk-selected-9')),
      findsNothing,
    );
    expect(
      tester
          .widget<SwitchListTile>(find.widgetWithText(SwitchListTile, '联系方式'))
          .value,
      isTrue,
    );
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(repository.createCalls.map((call) => call.userId), [8]);
    expect(repository.createCalls.single.access.canViewContact, isTrue);
  });

  testWidgets('批量弹窗移除全部禁用保存且可继续加人', (tester) async {
    final repository = _Repository()
      ..names[8] = '甲员工'
      ..names[9] = '乙员工';
    final directory = _People(const [
      LookupPerson(id: '8', name: '甲员工', username: 'u8', position: '员工'),
      LookupPerson(id: '9', name: '乙员工', username: 'u9', position: '员工'),
    ]);
    await _open(tester, repository, directory: directory);
    await tester.tap(find.byTooltip('添加授权人员'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('甲员工'));
    await tester.tap(find.text('乙员工'));
    await tester.tap(find.text('确认'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('移除 甲员工'));
    await tester.pump();
    await tester.tap(find.byTooltip('移除 乙员工'));
    await tester.pump();
    expect(find.text('批量授权（0 人）'), findsOneWidget);
    final save = tester.widget<TextButton>(
      find.widgetWithText(TextButton, '保存'),
    );
    expect(save.onPressed, isNull);

    await tester.tap(find.byTooltip('继续选择授权人员'));
    await tester.pumpAndSettle();
    expect(find.text('已选 0 人'), findsOneWidget);
    final picker = find.byKey(const Key('people-lookup-page'));
    await tester.tap(find.descendant(of: picker, matching: find.text('甲员工')));
    await tester.tap(find.descendant(of: picker, matching: find.text('确认')));
    await tester.pumpAndSettle();
    expect(find.text('批量授权（1 人）'), findsOneWidget);
    expect(
      tester
          .widget<TextButton>(find.widgetWithText(TextButton, '保存'))
          .onPressed,
      isNotNull,
    );
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(repository.createCalls.map((call) => call.userId), [8]);
  });

  testWidgets('批量零成功可改名单后保存', (tester) async {
    final repository = _Repository()
      ..names[8] = '甲员工'
      ..names[9] = '乙员工'
      ..names[10] = '丙员工'
      ..createFailures[8] = AppFailure.validation(
        '收回时间不得早于创建时间',
        fieldName: 'revokeAt',
        statusCode: 400,
      )
      ..createFailures[9] = AppFailure.validation(
        '收回时间不得早于创建时间',
        fieldName: 'revokeAt',
        statusCode: 400,
      );
    final directory = _People(const [
      LookupPerson(id: '8', name: '甲员工', username: 'u8', position: '员工'),
      LookupPerson(id: '9', name: '乙员工', username: 'u9', position: '员工'),
      LookupPerson(id: '10', name: '丙员工', username: 'u10', position: '员工'),
    ]);
    await _open(tester, repository, directory: directory);
    await tester.tap(find.byTooltip('添加授权人员'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('甲员工'));
    await tester.tap(find.text('乙员工'));
    await tester.tap(find.text('确认'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(find.text('失败：甲员工 — 收回时间无效'), findsOneWidget);
    expect(find.text('失败：乙员工 — 收回时间无效'), findsOneWidget);

    await tester.tap(find.byTooltip('移除 乙员工'));
    await tester.pump();
    expect(find.text('批量授权（1 人）'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('customer-user-bulk-selected-9')),
      findsNothing,
    );
    await tester.tap(find.byTooltip('继续选择授权人员'));
    await tester.pumpAndSettle();
    final picker = find.byKey(const Key('people-lookup-page'));
    expect(find.text('已选 1 人'), findsOneWidget);
    expect(find.byKey(const ValueKey('people-selected-8')), findsOneWidget);
    await tester.tap(find.descendant(of: picker, matching: find.text('丙员工')));
    await tester.tap(find.descendant(of: picker, matching: find.text('确认')));
    await tester.pumpAndSettle();
    expect(find.text('批量授权（2 人）'), findsOneWidget);
    repository.createFailures.clear();
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(repository.createCalls.map((call) => call.userId), [8, 9, 8, 10]);
  });

  testWidgets('批量提交收回时刻过期时零成功可重选后重试', (tester) async {
    final repository = _Repository()..names[8] = '甲员工';
    final directory = _People(const [
      LookupPerson(id: '8', name: '甲员工', username: 'u8', position: '员工'),
    ]);
    var current = DateTime(2026, 12, 1, 10, 23, 30);
    await _open(tester, repository, directory: directory, now: () => current);
    await tester.tap(find.byTooltip('添加授权人员'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('甲员工'));
    await tester.tap(find.text('确认'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('customer-user-bulk-revoke-at')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('paper-date-time-picker-confirm')));
    await tester.pumpAndSettle();

    current = DateTime(2026, 12, 1, 10, 24, 1);
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(repository.createCalls, isEmpty);
    expect(find.byKey(const Key('customer-user-bulk-dialog')), findsOneWidget);
    expect(find.text('收回时刻已过期，请重新选择'), findsOneWidget);
    expect(
      tester
          .widgetList<SwitchListTile>(find.byType(SwitchListTile))
          .every((tile) => tile.onChanged != null),
      isTrue,
    );

    await tester.tap(find.byKey(const Key('customer-user-bulk-revoke-at')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('paper-date-time-picker-confirm')));
    await tester.pumpAndSettle();
    expect(find.text('收回时刻已过期，请重新选择'), findsNothing);
    await tester.tap(find.text('重试失败人员（1 人）'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('customer-user-bulk-dialog')), findsNothing);
    expect(repository.createCalls, hasLength(1));
    expect(
      repository.createCalls.single.revokeAt!.toLocal(),
      DateTime(2026, 12, 1, 10, 25),
    );
  });

  testWidgets('批量提交中途收回时刻过期停止写入并保留成功结果', (tester) async {
    final repository = _Repository()
      ..names[8] = '甲员工'
      ..names[9] = '乙员工';
    final directory = _People(const [
      LookupPerson(id: '8', name: '甲员工', username: 'u8', position: '员工'),
      LookupPerson(id: '9', name: '乙员工', username: 'u9', position: '员工'),
    ]);
    var current = DateTime(2026, 12, 1, 10, 23, 30);
    repository.onCreate = (userId) {
      if (userId == 8) current = DateTime(2026, 12, 1, 10, 24, 1);
    };
    await _open(tester, repository, directory: directory, now: () => current);
    await tester.tap(find.byTooltip('添加授权人员'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('甲员工'));
    await tester.tap(find.text('乙员工'));
    await tester.tap(find.text('确认'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('customer-user-bulk-revoke-at')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('paper-date-time-picker-confirm')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    expect(repository.calls, ['create']);
    expect(repository.createCalls.map((call) => call.userId), [8]);
    expect(find.byKey(const Key('customer-user-bulk-dialog')), findsOneWidget);
    expect(find.text('成功：甲员工'), findsOneWidget);
    expect(find.text('本批收回时刻已过期，请关闭后重新发起'), findsOneWidget);
    expect(find.text('重试失败人员（1 人）'), findsNothing);
  });

  testWidgets('批量提交409转PUT前收回时刻过期停止更新', (tester) async {
    final repository = _Repository()
      ..names[8] = '甲员工'
      ..conflictOnCreate.add(8);
    final directory = _People(const [
      LookupPerson(id: '8', name: '甲员工', username: 'u8', position: '员工'),
    ]);
    var current = DateTime(2026, 12, 1, 10, 23, 30);
    repository.onCreate = (_) {
      current = DateTime(2026, 12, 1, 10, 24, 1);
    };
    await _open(tester, repository, directory: directory, now: () => current);
    await tester.tap(find.byTooltip('添加授权人员'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('甲员工'));
    await tester.tap(find.text('确认'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('customer-user-bulk-revoke-at')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('paper-date-time-picker-confirm')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    expect(repository.calls, ['create']);
    expect(repository.createCalls.map((call) => call.userId), [8]);
    expect(repository.updateCalls, isEmpty);
    expect(find.text('收回时刻已过期，请重新选择'), findsOneWidget);
  });

  testWidgets('批量POST收到401立即停止并清理', (tester) async {
    final repository = _Repository()
      ..names[8] = '甲员工'
      ..names[9] = '乙员工'
      ..names[10] = '丙员工'
      ..createFailures[9] = AppFailure.unauthorized(statusCode: 401);
    final directory = _People(const [
      LookupPerson(id: '8', name: '甲员工', username: 'u8', position: '员工'),
      LookupPerson(id: '9', name: '乙员工', username: 'u9', position: '员工'),
      LookupPerson(id: '10', name: '丙员工', username: 'u10', position: '员工'),
    ]);
    final customer = await _open(
      tester,
      repository,
      directory: directory,
      accessDenied: isCustomerAccessDenied,
    );
    await tester.tap(find.byTooltip('添加授权人员'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('甲员工'));
    await tester.tap(find.text('乙员工'));
    await tester.tap(find.text('丙员工'));
    await tester.tap(find.text('确认'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('保存'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(customer.accessLost, isTrue);
    expect(repository.calls, ['create', 'create']);
    expect(repository.createCalls.map((call) => call.userId), [8, 9]);
    expect(find.byKey(const Key('customer-user-bulk-dialog')), findsNothing);
    expect(find.text('本次成功：甲员工；未提交：乙员工、丙员工'), findsOneWidget);
  });

  testWidgets('批量409转PUT收到401立即停止并清理', (tester) async {
    final repository = _Repository()
      ..names[8] = '甲员工'
      ..names[9] = '乙员工'
      ..names[10] = '丙员工'
      ..conflictOnCreate.add(9)
      ..updateFailures[9] = AppFailure.unauthorized(statusCode: 401);
    final directory = _People(const [
      LookupPerson(id: '8', name: '甲员工', username: 'u8', position: '员工'),
      LookupPerson(id: '9', name: '乙员工', username: 'u9', position: '员工'),
      LookupPerson(id: '10', name: '丙员工', username: 'u10', position: '员工'),
    ]);
    final customer = await _open(
      tester,
      repository,
      directory: directory,
      accessDenied: isCustomerAccessDenied,
    );
    await tester.tap(find.byTooltip('添加授权人员'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('甲员工'));
    await tester.tap(find.text('乙员工'));
    await tester.tap(find.text('丙员工'));
    await tester.tap(find.text('确认'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('保存'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(customer.accessLost, isTrue);
    expect(repository.calls, ['create', 'create', 'update']);
    expect(repository.createCalls.map((call) => call.userId), [8, 9]);
    expect(repository.updateCalls.single.userId, 9);
    expect(find.byKey(const Key('customer-user-bulk-dialog')), findsNothing);
    expect(find.text('本次成功：甲员工；未提交：乙员工、丙员工'), findsOneWidget);
  });

  testWidgets('批量失权提示包含此前失败人员及原因', (tester) async {
    final repository = _Repository()
      ..names[8] = '甲员工'
      ..names[9] = '乙员工'
      ..names[10] = '丙员工'
      ..createFailures[8] = AppFailure.notFound(statusCode: 404)
      ..createFailures[9] = const AppFailure(
        FailureKind.forbidden,
        statusCode: 403,
      );
    final directory = _People(const [
      LookupPerson(id: '8', name: '甲员工', username: 'u8', position: '员工'),
      LookupPerson(id: '9', name: '乙员工', username: 'u9', position: '员工'),
      LookupPerson(id: '10', name: '丙员工', username: 'u10', position: '员工'),
    ]);
    final customer = await _open(
      tester,
      repository,
      directory: directory,
      accessDenied: isCustomerAccessDenied,
    );
    await tester.tap(find.byTooltip('添加授权人员'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('甲员工'));
    await tester.tap(find.text('乙员工'));
    await tester.tap(find.text('丙员工'));
    await tester.tap(find.text('确认'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('保存'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(customer.accessLost, isTrue);
    expect(repository.calls, ['create', 'create']);
    expect(
      find.text(
        '本次成功：无；本次失败：甲员工 — 授权已收回，请重新添加；'
        '未提交：乙员工、丙员工',
      ),
      findsOneWidget,
    );
  });

  testWidgets('系统返回关闭部分成功结果并刷新授权名单', (tester) async {
    final repository = _Repository()
      ..names[8] = '甲员工'
      ..names[9] = '乙员工'
      ..names[10] = '丙员工'
      ..createFailures[9] = AppFailure.validation(
        '收回时间不得早于创建时间',
        fieldName: 'revokeAt',
        statusCode: 400,
      );
    final directory = _People(const [
      LookupPerson(id: '8', name: '甲员工', username: 'u8', position: '员工'),
      LookupPerson(id: '9', name: '乙员工', username: 'u9', position: '员工'),
      LookupPerson(id: '10', name: '丙员工', username: 'u10', position: '员工'),
    ]);
    await _open(tester, repository, directory: directory);
    await tester.tap(find.byTooltip('添加授权人员'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('甲员工'));
    await tester.tap(find.text('乙员工'));
    await tester.tap(find.text('丙员工'));
    await tester.tap(find.text('确认'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('customer-user-bulk-dialog')), findsOneWidget);
    expect(repository.pages, hasLength(1));

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('customer-user-bulk-dialog')), findsNothing);
    expect(repository.pages, hasLength(2));
  });

  testWidgets('提交中途系统返回不退出且完成后保留结果刷新', (tester) async {
    final repository = _Repository()
      ..names[8] = '甲员工'
      ..names[9] = '乙员工'
      ..createFailures[9] = AppFailure.validation(
        '收回时间不得早于创建时间',
        fieldName: 'revokeAt',
        statusCode: 400,
      );
    final gate = Completer<void>();
    repository.createGates[8] = gate;
    final directory = _People(const [
      LookupPerson(id: '8', name: '甲员工', username: 'u8', position: '员工'),
      LookupPerson(id: '9', name: '乙员工', username: 'u9', position: '员工'),
    ]);
    await _open(tester, repository, directory: directory);
    await tester.tap(find.byTooltip('添加授权人员'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('甲员工'));
    await tester.tap(find.text('乙员工'));
    await tester.tap(find.text('确认'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('保存'));
    await tester.pump();

    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.byKey(const Key('customer-user-bulk-dialog')), findsOneWidget);
    expect(repository.pages, hasLength(1));

    gate.complete();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('customer-user-bulk-dialog')), findsOneWidget);
    expect(find.text('成功：甲员工'), findsOneWidget);
    expect(find.text('失败：乙员工 — 收回时间无效'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('customer-user-bulk-dialog')), findsNothing);
    expect(repository.pages, hasLength(2));
  });
}
