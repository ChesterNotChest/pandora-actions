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
  bool active = true,
  DateTime? revokeAt,
  DateTime? disabledAt,
  DateTime? createdAt,
}) => (
  userId: userId,
  name: name,
  access: access,
  active: active,
  createdAt: createdAt ?? DateTime(2026, 12, 1, 10, 23),
  revokeAt: revokeAt,
  disabledAt: disabledAt,
);

class _Repository implements CustomerRepository {
  List<CustomerUser> users = [];
  final calls = <String>[];
  final pages = <(int, int, int)>[];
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
    bool includeInactive = false,
  }) async {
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
            active: user.active,
            createdAt: user.createdAt,
            revokeAt: keepRevokeAt ? user.revokeAt : revokeAt,
            disabledAt: user.disabledAt,
          )
        else
          user,
    ];
  }

  @override
  Future<void> regrantCustomerUser(
    int customerId,
    int userId,
    CustomerUserAccess access, {
    required bool keepRevokeAt,
    DateTime? revokeAt,
  }) async {
    calls.add('regrant');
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
            active: true,
            createdAt: user.createdAt,
            revokeAt: keepRevokeAt ? user.revokeAt : revokeAt,
            disabledAt: null,
          )
        else
          user,
    ];
  }

  @override
  Future<void> removeCustomerUser(int customerId, int userId) async {
    calls.add('remove');
    users = [for (final user in users) if (user.userId != userId) user];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<CustomerDetailController> _open(
  WidgetTester tester,
  _Repository repository, {
  bool scrollable = false,
}) async {
  final customer = CustomerDetailController(
    repository,
    isAccessDenied: (_) => false,
  );
  addTearDown(customer.dispose);
  await customer.open(4, isFounder: true);
  Widget section() => CustomerUserAccessSection(
    customer: customer,
    directory: _People(),
  );
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: scrollable
            ? ListView(children: [section()])
            : section(),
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

  testWidgets('新增授权默认四项关闭，单独授权会员权益并可撤销', (tester) async {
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
    expect(switches.map((tile) => tile.value), List.filled(4, false));
    expect(find.text('合同信息'), findsNothing);
    expect(find.text('新增授权'), findsOneWidget);
    await tester.tap(find.widgetWithText(SwitchListTile, '会员权益'));
    await tester.pump();
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    expect(repository.calls, ['create'], reason: '新增必须走创建，不得调用更新');
    expect(repository.users.single.userId, 8);
    expect(repository.users.single.access.canViewMembership, isTrue);
    expect(find.textContaining('长期有效'), findsWidgets);
    await tester.tap(find.text('撤销'));
    await tester.pumpAndSettle();
    expect(repository.calls, ['create', 'remove']);
    expect(find.text('授权测试员工'), findsNothing);
  });

  testWidgets('三态分组显示状态与时间', (tester) async {
    final repository = _Repository()
      ..users = [
        _user(userId: 1, name: '有效员工'),
        _user(
          userId: 2,
          name: '撤销员工',
          active: false,
          disabledAt: DateTime(2026, 12, 2, 9, 30),
        ),
        _user(
          userId: 3,
          name: '到期员工',
          active: false,
          revokeAt: DateTime(2026, 12, 2, 8, 0),
        ),
      ];
    await _open(tester, repository);
    expect(find.textContaining('已撤销 2026-12-02 09:30'), findsOneWidget);
    expect(find.textContaining('已到期待清理 · 收回 2026-12-02 08:00'), findsOneWidget);
    expect(find.text('人工撤销'), findsOneWidget);
    expect(find.text('已到期待清理'), findsOneWidget);
    expect(
      find.textContaining('到期员工'),
      findsAtLeastNWidgets(1),
      reason: '撤销与到期行不消失，进入分组维护',
    );
  });

  testWidgets('编辑有效行走更新：未动收回时间缺键保持', (tester) async {
    final repository = _Repository()
      ..users = [
        _user(userId: 8, revokeAt: DateTime(2027, 1, 1, 8, 0)),
      ];
    await _open(tester, repository);
    await tester.tap(find.text('授权测试员工'));
    await tester.pumpAndSettle();
    expect(find.text('编辑授权'), findsOneWidget);
    expect(find.text('收回时间：2027-01-01 08:00'), findsOneWidget);
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(repository.calls, ['update'], reason: '已有行编辑只走更新，不重复创建');
    expect(repository.lastKeepRevokeAt, isTrue,
        reason: '未触碰收回时间 = 缺键保持');
  });

  testWidgets('清空收回时间发送显式 null 且长期有效', (tester) async {
    final repository = _Repository()
      ..users = [
        _user(userId: 8, revokeAt: DateTime(2027, 1, 1, 8, 0)),
      ];
    await _open(tester, repository);
    await tester.tap(find.text('授权测试员工'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('清空收回时间（长期有效）'));
    await tester.pumpAndSettle();
    expect(find.text('收回时间：长期有效'), findsOneWidget);
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(repository.calls, ['update']);
    expect(repository.lastKeepRevokeAt, isFalse);
    expect(repository.lastRevokeAt, isNull);
    expect(find.textContaining('长期有效'), findsWidgets);
  });

  testWidgets('撤销行走独立重授并可清空长期有效', (tester) async {
    final repository = _Repository()
      ..users = [
        _user(
          userId: 8,
          active: false,
          disabledAt: DateTime(2026, 12, 2, 9, 30),
          revokeAt: DateTime(2027, 1, 1, 8, 0),
        ),
      ];
    await _open(tester, repository);
    await tester.tap(find.text('授权测试员工'));
    await tester.pumpAndSettle();
    expect(find.text('重授授权'), findsOneWidget);
    expect(find.textContaining('已人工撤销'), findsOneWidget);
    await tester.tap(find.text('清空收回时间（长期有效）'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(repository.calls, ['regrant'], reason: '恢复必须走独立重授');
    expect(repository.lastKeepRevokeAt, isFalse);
    expect(repository.lastRevokeAt, isNull);
  });

  testWidgets('409/404/400 失败分流提示且保留表单', (tester) async {
    final repository = _Repository()
      ..users = [_user(userId: 8)]
      ..writeFailure = AppFailure.conflict(statusCode: 409);
    await _open(tester, repository);
    await tester.tap(find.text('授权测试员工'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(find.text('已有记录请编辑'), findsOneWidget);
    expect(find.text('编辑授权'), findsOneWidget, reason: '失败保留当前表单');

    repository.writeFailure = AppFailure.notFound(statusCode: 404);
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(find.text('记录已到期或不存在'), findsOneWidget);

    repository.writeFailure = AppFailure.validation(
      '收回时间不得早于创建时间',
      fieldName: 'revokeAt',
      statusCode: 400,
    );
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(find.text('收回时间无效'), findsOneWidget);
  });

  testWidgets('picker 按 created_at 取整限制可选分钟并提示立即收回', (tester) async {
    final now = DateTime.now();
    final createdAt = now.subtract(const Duration(days: 2));
    final rounded = earliestRevokeMinute(createdAt);
    final repository = _Repository()
      ..users = [_user(userId: 8, createdAt: createdAt)];
    await _open(tester, repository);
    await tester.tap(find.text('授权测试员工'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('设置收回时间'));
    await tester.pumpAndSettle();

    // 选择 created_at 当天：最早可选分钟已按秒/毫秒向上取整。
    final dayCell = find.ancestor(
      of: find.text(createdAt.day.toString()),
      matching: find.byWidgetPredicate(
        (widget) => widget is InkResponse && widget.onTap != null,
      ),
    ).last;
    await tester.tap(dayCell);
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    expect(find.text('收回时间：${formatMinute(rounded)}'), findsOneWidget);
    expect(find.text('保存后立即收回'), findsOneWidget,
        reason: '同日合法过去时刻提示保存后立即收回');

    // 创建当天早于 earliest 的分钟不可选：小时无 09，分钟无 23。
    final hourLabel = rounded.hour.toString().padLeft(2, '0');
    final minuteLabel = rounded.minute.toString().padLeft(2, '0');
    final earlierHour = (rounded.hour - 1).toString().padLeft(2, '0');
    final earlierMinute = (rounded.minute - 1).toString().padLeft(2, '0');
    await tester.tap(find.byType(DropdownButton<int>).first);
    await tester.pumpAndSettle();
    expect(find.text(earlierHour), findsNothing,
        reason: '创建当天早于最早分钟的小时不可选');
    await tester.tap(find.text(hourLabel).last);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButton<int>).last);
    await tester.pumpAndSettle();
    expect(find.text(earlierMinute), findsNothing,
        reason: '创建当天早于最早可选分钟的分钟不可选');
    await tester.tap(find.text(minuteLabel).last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(repository.calls, ['update']);
    expect(repository.lastKeepRevokeAt, isFalse);
    final submitted = repository.lastRevokeAt!.toLocal();
    expect(submitted, rounded, reason: '提交精确值不早于 created_at 取整分钟');
  });

  testWidgets('名单显示真实姓名与未知人员', (tester) async {
    final repository = _Repository()
      ..users = [_user(userId: 8, name: null)];
    await _open(tester, repository);
    expect(find.text('未知人员'), findsOneWidget);
    expect(find.textContaining('ID 8'), findsOneWidget);
    expect(find.text('员工 8'), findsNothing);
  });
}
