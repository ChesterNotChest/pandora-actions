import 'package:pandora_actions/admin/features/personnel/contract_file_picker.dart';
import 'package:pandora_actions/admin/features/personnel/employee_contract_models.dart';
import 'package:pandora_actions/admin/features/personnel/employee_contract_repository.dart';
import 'package:pandora_actions/admin/features/personnel/personnel_leave_scope.dart';
import 'package:pandora_actions/admin/features/personnel/widgets/personnel_detail_pane.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/personnel/personnel_models.dart';
import 'package:pandora_actions/admin/features/personnel/personnel_repository.dart';
import 'package:pandora_actions/admin/features/personnel/widgets/personnel_list_view.dart';
import 'package:pandora_actions/admin/features/personnel/widgets/personnel_status_chip.dart';
import 'package:pandora_actions/admin/pages/admin_personnel_page.dart';
import 'package:pandora_actions/admin/shell/admin_long_text.dart';
import 'package:pandora_actions/admin/shell/admin_session.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';

import 'support/fake_admin_session_port.dart';
import 'support/fake_employee_contract_repository.dart';
import 'support/fake_personnel_repository.dart';

/// `frontend--admin-personnel` 的实际交互验收：
/// 列表形态、完整生命周期、独立重置授权、一次性交付、只读他人资料、分页与失败态。
void main() {
  /// 有限帧推进：转场、列表读取与微任务在有限帧内完成。
  ///
  /// 不使用 `pumpAndSettle`：树里只要存在持续动画（例如按钮的「提交中」指示、
  /// 文本光标、自动滚动），它会一直等到超时——那既不能证明行为，也不能作为失败依据。
  /// 断言仍然检查明确可见/提交状态，不降低强度。
  Future<void> pumpFrames(WidgetTester tester, {int frames = 24}) async {
    for (int i = 0; i < frames; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> pumpPage(
    WidgetTester tester, {
    required AdminPersonnelRepository repository,
    PersonnelOperator? viewer,
    EmployeeContractRepository? contractRepository,
    Future<EmployeeContractFilePick?> Function()? contractFilePicker,
    OpenOrganizationForPersonnel? onOpenOrganization,
    Size surface = const Size(1200, 800),
    ThemeData? theme,
    double textScale = 1,
    Widget Function(Widget child)? wrap,
  }) async {
    tester.view.physicalSize = surface;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final defaultContracts = FakeEmployeeContractRepository(
      receipts: <String, EmployeeContractUploadReceipt>{
        'contract.pdf': EmployeeContractUploadReceipt(
          receipt: 'receipt-1',
          fileName: 'contract.pdf',
          size: 7,
          expiresAt: DateTime.now().add(const Duration(hours: 1)),
        ),
      },
    );
    Widget page = AdminPersonnelPage(
      repository: repository,
      viewer: viewer,
      contractRepository: contractRepository ?? defaultContracts,
      contractFilePicker:
          contractFilePicker ??
          () async => const EmployeeContractFilePick(
            fileName: 'contract.pdf',
            bytes: <int>[0x25, 0x50, 0x44, 0x46, 0x2d, 0x31, 0x37],
          ),
      onOpenOrganization: onOpenOrganization,
    );
    if (wrap != null) page = wrap(page);
    await tester.pumpWidget(
      MaterialApp(
        theme: theme ?? AppTheme.light(),
        home: Builder(
          builder: (BuildContext context) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: page,
          ),
        ),
      ),
    );
    await pumpFrames(tester);
  }

  List<Personnel> manyPeople(int count) => <Personnel>[
    for (int i = 1; i <= count; i++)
      testPersonnel(id: 'u-$i', name: '成员$i', phone: '010-000$i'),
  ];

  /// 页面上可被读出的只读文本（一次性凭据由 [ReadOnlyText] 以 SelectableText 呈现）。
  Iterable<String> readOnlyTexts(WidgetTester tester) => tester
      .widgetList<SelectableText>(find.byType(SelectableText))
      .map((SelectableText widget) => widget.data ?? '');

  /// 把目标字段滚到可见处：字段变多后表单会超出浮层高度。
  Future<void> reveal(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await pumpFrames(tester, frames: 6);
  }

  Future<void> fillCreateForm(
    WidgetTester tester, {
    String username = 'li-si',
    String name = '李四',
    String idCard = '110101199001011237',
    String email = 'lisi@example.com',
    String phone = '13800138000',
  }) async {
    await tester.enterText(
      find.byKey(const Key('personnel-form-username')),
      username,
    );
    await tester.enterText(find.byKey(const Key('personnel-form-name')), name);
    await tester.enterText(
      find.byKey(const Key('personnel-form-idcard')),
      idCard,
    );
    await tester.enterText(
      find.byKey(const Key('personnel-form-email')),
      email,
    );
    await reveal(tester, find.byKey(const Key('personnel-form-phone')));
    await tester.enterText(
      find.byKey(const Key('personnel-form-phone')),
      phone,
    );
    expect(find.byType(PaperDropdownField<PositionName>), findsNothing);
    expect(find.text('角色由组织任命决定'), findsOneWidget);
    await reveal(
      tester,
      find.byKey(const Key('personnel-form-contract-select-file')),
    );
    await tester.tap(
      find.byKey(const Key('personnel-form-contract-select-file')),
    );
    await pumpFrames(tester);
    for (final (String key, String day) in <(String, String)>[
      ('personnel-form-contract-starts-on', '2'),
      ('personnel-form-contract-ends-on', '3'),
    ]) {
      await reveal(tester, find.byKey(Key(key)));
      await tester.tap(find.byKey(Key(key)));
      await pumpFrames(tester);
      final Finder dialog = find.byType(DatePickerDialog);
      expect(dialog, findsOneWidget);
      await tester.tap(
        find.descendant(of: dialog, matching: find.text(day)).first,
      );
      await pumpFrames(tester);
      await tester.tap(find.descendant(of: dialog, matching: find.text('确定')));
      await pumpFrames(tester);
    }
    await reveal(
      tester,
      find.byKey(const Key('personnel-form-contract-salary')),
    );
    await tester.enterText(
      find.byKey(const Key('personnel-form-contract-salary')),
      '8000',
    );
    await pumpFrames(tester);
  }

  testWidgets('角色只读与复职提示', (tester) async {
    final existing = testPersonnel(
      id: 'returning',
      name: '李四',
      status: PersonnelStatus.disabled,
      position: PositionName.teamLead,
    );
    final repository = FakePersonnelRepository(records: [existing])
      ..createFailure = PersonnelFailure(
        PersonnelFailureKind.stateConflict,
        message: '请为其办理复职（已离职）',
        existingPerson: existing,
        fieldErrors: const {PersonnelField.idCard: '请为其办理复职（已离职）'},
      );
    await pumpPage(tester, repository: repository, viewer: adminViewer);
    await tester.tap(find.byKey(const Key('personnel-create')));
    await pumpFrames(tester);
    await fillCreateForm(tester);
    await tester.tap(find.text('创建人员'));
    await pumpFrames(tester);
    expect(find.text('请为其办理复职（已离职）'), findsWidgets);
    expect(find.byType(PaperDropdownField<PositionName>), findsNothing);
    final restore = find.widgetWithText(PaperButton, '办理复职');
    await tester.ensureVisible(restore);
    await tester.tap(restore);
    await pumpFrames(tester);
    expect(repository.reinstateCallCount, 0);
    await tester.tap(find.text('确认复职'));
    await pumpFrames(tester);
    expect(repository.reinstateCallCount, 1);
    expect(repository.createCallCount, 1);
    expect(repository.records, hasLength(1));
    expect(repository.records.single.status, PersonnelStatus.active);
    expect(repository.records.single.position, PositionName.staff);
    expect(repository.resetCallCount, 0);
    expect(find.text('人员已创建'), findsNothing);
  });

  testWidgets('角色只读与复职提示 在岗重复不提供复职且顶层独立只读', (tester) async {
    final existing = testPersonnel(id: 'active', name: '在岗甲');
    final repository =
        FakePersonnelRepository(
            records: [
              existing,
              testPersonnel(
                id: 'admin',
                name: '管理员甲',
                position: PositionName.admin,
              ),
              testPersonnel(
                id: 'founder',
                name: '创始人甲',
                position: PositionName.founder,
              ),
            ],
          )
          ..createFailure = PersonnelFailure(
            PersonnelFailureKind.stateConflict,
            message: '已有此人（仍然在岗）',
            existingPerson: existing,
          );
    await pumpPage(tester, repository: repository, viewer: adminViewer);
    expect(find.byType(PersonnelRootSection), findsOneWidget);
    expect(find.text('管理员甲 · 管理员'), findsOneWidget);
    expect(find.text('创始人甲 · 创始人'), findsOneWidget);
    await tester.tap(find.byKey(const Key('personnel-create')));
    await pumpFrames(tester);
    await fillCreateForm(tester);
    await tester.tap(find.text('创建人员'));
    await pumpFrames(tester);
    expect(find.text('已有此人（仍然在岗）'), findsWidgets);
    expect(find.text('办理复职'), findsNothing);
    expect(repository.records, hasLength(3));
    expect(repository.reinstateCallCount, 0);
  });

  testWidgets('角色只读与复职提示 顶层独立于普通人员搜索空态', (tester) async {
    final repository = FakePersonnelRepository(
      records: [
        testPersonnel(id: 'admin', name: '管理员甲', position: PositionName.admin),
        testPersonnel(id: 'member', name: '成员甲'),
      ],
    );
    await pumpPage(tester, repository: repository, viewer: adminViewer);
    await tester.enterText(find.byKey(const Key('personnel-search')), '没有这个人');
    await tester.tap(find.byTooltip('搜索'));
    await pumpFrames(tester);
    expect(find.text('当前筛选条件下没有匹配的人员。'), findsOneWidget);
    expect(find.byType(PersonnelRootSection), findsOneWidget);
    expect(find.text('管理员甲 · 管理员'), findsOneWidget);
    expect(find.text('成员甲'), findsNothing);
  });

  group('列表形态与状态呈现', () {
    testWidgets('管理员以列表看到人员、职位、电话、MBTI 与在职/已离职', (WidgetTester tester) async {
      final FakePersonnelRepository repository = FakePersonnelRepository(
        records: <Personnel>[
          testPersonnel(
            id: 'u-1',
            name: '张三',
            position: PositionName.staff,
            phone: '010-0001',
            mbti: MbtiType.intj,
          ),
          testPersonnel(
            id: 'u-2',
            name: '李四',
            position: PositionName.departmentHead,
            phone: '+86 020-0002',
            status: PersonnelStatus.disabled,
          ),
        ],
      );
      await pumpPage(tester, repository: repository, viewer: adminViewer);

      expect(find.byType(PersonnelListView), findsOneWidget);
      expect(find.text('张三'), findsWidgets);
      expect(find.text('李四'), findsOneWidget);
      expect(find.text('部门老总'), findsWidgets);
      expect(find.text('INTJ'), findsOneWidget);
      expect(find.text('共 2 条'), findsOneWidget);
      expect(find.text('110101199001011234'), findsNothing);
      expect(
        find.descendant(
          of: find.byType(PersonnelListView),
          matching: find.text('INTJ'),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byType(PersonnelListView),
          matching: find.text('110101199001011237'),
        ),
        findsNothing,
      );

      // 状态带完整文字 + 图标，不靠颜色单独表意。
      expect(
        find.descendant(
          of: find.byType(PersonnelListView),
          matching: find.byType(PersonnelStatusChip),
        ),
        findsNWidgets(2),
      );
      expect(
        find.ancestor(
          of: find.text('已离职'),
          matching: find.byType(PersonnelStatusChip),
        ),
        findsOneWidget,
      );
      expect(
        find.ancestor(
          of: find.descendant(
            of: find.byType(PersonnelListView),
            matching: find.text('在职'),
          ),
          matching: find.byType(PersonnelStatusChip),
        ),
        findsOneWidget,
      );
    });

    testWidgets('按视口可见需求取下一页，末页由服务端 hasMore 显式给出后停止', (
      WidgetTester tester,
    ) async {
      final FakePersonnelRepository repository = FakePersonnelRepository(
        records: manyPeople(25),
      );
      await pumpPage(
        tester,
        repository: repository,
        viewer: adminViewer,
        surface: const Size(1200, 700),
      );

      expect(repository.calls.first, 'list(0,20)');
      expect(find.byKey(const Key('personnel-row-u-1')), findsOneWidget);

      // 滚到已加载末尾附近：无论第二页是首屏视口需求触发还是滚动触发，都只取一页。
      await tester.drag(find.byType(ListView), const Offset(0, -4000));
      await pumpFrames(tester);
      await tester.drag(find.byType(ListView), const Offset(0, -4000));
      await pumpFrames(tester);

      expect(
        repository.calls.where((call) => call.startsWith('list(')),
        <String>['list(0,20)', 'list(20,20)'],
        reason: '末页由 hasMore 显式给出，不再请求第三页',
      );
      expect(find.text('成员25'), findsOneWidget);
      expect(find.text('已到最后一页'), findsOneWidget);
    });

    testWidgets('空列表显示空态并可新建，不填充占位条目', (WidgetTester tester) async {
      final FakePersonnelRepository repository = FakePersonnelRepository();
      await pumpPage(tester, repository: repository, viewer: adminViewer);

      expect(find.text('还没有人员记录'), findsOneWidget);
      expect(find.text('新建人员'), findsWidgets);
      expect(find.byType(PersonnelStatusChip), findsNothing);
    });

    testWidgets('搜索与状态筛选作为查询条件交给数据层，可清除', (WidgetTester tester) async {
      final FakePersonnelRepository repository = FakePersonnelRepository(
        records: <Personnel>[
          testPersonnel(id: 'u-1', name: '张三'),
          testPersonnel(id: 'u-2', name: '李四'),
        ],
      );
      await pumpPage(tester, repository: repository, viewer: adminViewer);

      expect(find.text('搜索姓名、登录名或电话'), findsOneWidget);
      expect(find.text('姓名、电话或用户编号'), findsNothing);

      await tester.enterText(find.byKey(const Key('personnel-search')), '李');
      await tester.tap(find.byTooltip('搜索'));
      await pumpFrames(tester);

      expect(repository.listQueries.last.keyword, '李');
      expect(find.text('李四'), findsOneWidget);
      expect(find.byKey(const Key('personnel-row-u-1')), findsNothing);
      expect(find.text('共 1 条'), findsOneWidget);

      await tester.enterText(find.byKey(const Key('personnel-search')), '');
      await tester.tap(find.byTooltip('搜索'));
      await pumpFrames(tester);

      expect(find.text('张三'), findsWidgets);
      expect(repository.listQueries.last.keyword, '');
    });
  });

  group('权限：增删改与重置只限管理员', () {
    testWidgets('非管理员看不到任何写入口与合同入口，详情只读', (WidgetTester tester) async {
      final FakePersonnelRepository repository = FakePersonnelRepository(
        records: <Personnel>[testPersonnel(id: 'u-1', name: '张三')],
      );
      final FakeEmployeeContractRepository contracts =
          FakeEmployeeContractRepository();
      await pumpPage(
        tester,
        repository: repository,
        viewer: headViewer,
        contractRepository: contracts,
      );

      expect(find.text('张三'), findsWidgets);
      expect(find.text('新建人员'), findsNothing);
      expect(find.text('管理合同'), findsNothing);
      expect(find.byType(PersonnelDetailPane), findsOneWidget);

      expect(find.text('张三'), findsWidgets);
      expect(find.text('110101199001011237'), findsOneWidget);
      expect(find.byKey(const Key('personnel-form-name')), findsNothing);
      expect(find.byKey(const Key('personnel-form-idcard')), findsNothing);
      expect(find.text('保存'), findsNothing);
      expect(find.text('编辑资料'), findsNothing);
      expect(find.text('重置密码'), findsNothing);
      expect(find.text('离职'), findsNothing);
      expect(find.byType(PersonnelDetailPane), findsOneWidget);
      expect(repository.updateCallCount, 0);
      expect(repository.disableCallCount, 0);
      expect(repository.resetCallCount, 0);
      expect(contracts.listCallCount, 0, reason: '非管理员不请求合同列表');
      expect(contracts.remindersCallCount, 0, reason: '非管理员不请求合同提醒');
    });

    testWidgets('身份未知同样不提供写入口', (WidgetTester tester) async {
      final FakePersonnelRepository repository = FakePersonnelRepository(
        records: <Personnel>[testPersonnel(id: 'u-1', name: '张三')],
      );
      await pumpPage(tester, repository: repository, viewer: null);

      expect(find.text('新建人员'), findsNothing);

      expect(find.text('编辑资料'), findsNothing);
      expect(find.text('重置密码'), findsNothing);
      expect(find.text('离职'), findsNothing);
    });
  });

  group('新增人员与一次性初始密码', () {
    testWidgets('表单内没有新密码字段', (WidgetTester tester) async {
      final FakePersonnelRepository repository = FakePersonnelRepository();
      await pumpPage(tester, repository: repository, viewer: adminViewer);

      await tester.tap(find.byKey(const Key('personnel-create')));
      await pumpFrames(tester);

      final Iterable<TextField> fields = tester.widgetList<TextField>(
        find.byType(TextField),
      );
      expect(fields.where((TextField field) => field.obscureText), isEmpty);
      expect(find.byKey(const Key('personnel-form-password')), findsNothing);
      expect(find.textContaining('密码由系统生成'), findsOneWidget);
    });

    testWidgets('新建人员默认员工与跳转', (WidgetTester tester) async {
      final FakePersonnelRepository repository = FakePersonnelRepository()
        ..generatedPassword = 'Init#2026';
      await pumpPage(tester, repository: repository, viewer: adminViewer);

      await tester.tap(find.byKey(const Key('personnel-create')));
      await pumpFrames(tester);
      await fillCreateForm(tester);

      await tester.tap(find.text('创建人员'));
      await pumpFrames(tester);

      expect(repository.createCallCount, 1);
      expect(repository.lastCreateDraft!.name, '李四');
      expect(repository.records.single.position, PositionName.staff);
      expect(repository.lastCreateDraft!.phone, '13800138000');
      expect(repository.lastCreateDraft!.firstContract, isNotNull);
      expect(
        repository.lastCreateDraft!.firstContract!.uploadReceipt,
        'receipt-1',
      );
      expect(repository.lastCreateDraft!.firstContract!.salary, '8000.00');

      // 一次性交付浮层：只有「我已交付，关闭」，没有取消。
      expect(find.text('人员已创建'), findsOneWidget);
      expect(readOnlyTexts(tester), contains('Init#2026'));
      expect(find.text('我已交付，关闭'), findsOneWidget);
      expect(find.text('取消'), findsNothing);

      await tester.tap(find.text('我已交付，关闭'));
      await pumpFrames(tester);

      expect(readOnlyTexts(tester), isNot(contains('Init#2026')));
      expect(find.text('Init#2026'), findsNothing);
      expect(find.text('人员已创建'), findsNothing);
      expect(repository.listCallCount, greaterThan(1), reason: '新建后刷新列表');
      expect(find.text('李四'), findsWidgets);
    });

    testWidgets('新增成功后交付初始密码并保留继续分配', (WidgetTester tester) async {
      final FakePersonnelRepository repository = FakePersonnelRepository()
        ..generatedPassword = 'Init#2026';
      String? assignedUserId;
      await pumpPage(
        tester,
        repository: repository,
        viewer: adminViewer,
        onOpenOrganization:
            ({String? userId, String? departmentId, String? teamId}) async {
              assignedUserId = userId;
            },
      );

      await tester.tap(find.byKey(const Key('personnel-create')));
      await pumpFrames(tester);
      await fillCreateForm(tester);
      await tester.tap(find.text('创建人员'));
      await pumpFrames(tester);

      expect(readOnlyTexts(tester), contains('Init#2026'));
      expect(repository.lastCreateDraft!.firstContract, isNotNull);
      expect(repository.lastCreateDraft!.firstContract!.salary, '8000.00');
      await tester.tap(find.text('我已交付，关闭'));
      await pumpFrames(tester);
      expect(
        find.byKey(const Key('personnel-assignment-continue')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('personnel-assignment-continue')));
      await pumpFrames(tester);
      expect(assignedUserId, 'u-new-1');
      expect(find.text('人员已创建'), findsNothing);
    });

    testWidgets('提交失败保留表单并给出错误文字，不出现成功浮层', (WidgetTester tester) async {
      final FakePersonnelRepository repository = FakePersonnelRepository()
        ..createFailure = const PersonnelFailure(
          PersonnelFailureKind.stateConflict,
        );
      await pumpPage(tester, repository: repository, viewer: adminViewer);

      await tester.tap(find.byKey(const Key('personnel-create')));
      await pumpFrames(tester);
      await fillCreateForm(tester);
      await tester.tap(find.text('创建人员'));
      await pumpFrames(tester);

      expect(find.byKey(const Key('personnel-form-name')), findsOneWidget);
      expect(find.textContaining('刷新后重试'), findsOneWidget);
      expect(find.text('人员已创建'), findsNothing);
      expect(find.text('我已交付，关闭'), findsNothing);
    });

    testWidgets('提交中显示进度、忽略重复提交并拒绝取消', (WidgetTester tester) async {
      final Completer<void> gate = Completer<void>();
      final FakePersonnelRepository repository = FakePersonnelRepository()
        ..createGate = gate;
      await pumpPage(tester, repository: repository, viewer: adminViewer);

      await tester.tap(find.byKey(const Key('personnel-create')));
      await pumpFrames(tester);
      await fillCreateForm(tester);

      await tester.tap(find.text('创建人员'));
      await tester.pump();

      expect(repository.createCallCount, 1);
      expect(find.byType(CircularProgressIndicator), findsWidgets);

      // 提交中不接受取消，也不接受重复提交。
      await tester.tap(find.text('取消'), warnIfMissed: false);
      await tester.pump();
      expect(find.byKey(const Key('personnel-form-name')), findsOneWidget);
      expect(repository.createCallCount, 1);

      gate.complete();
      await pumpFrames(tester);

      expect(find.text('人员已创建'), findsOneWidget);
    });
  });

  group('独立的重置密码动作', () {
    testWidgets('管理员确认后重置并一次性交付新密码，详情此后不回显', (WidgetTester tester) async {
      final FakePersonnelRepository repository = FakePersonnelRepository(
        records: <Personnel>[testPersonnel(id: 'u-1', name: '张三')],
      )..generatedPassword = 'Reset#2026';
      await pumpPage(tester, repository: repository, viewer: adminViewer);

      expect(find.text('重置密码'), findsOneWidget);

      await tester.tap(find.text('重置密码'));
      await pumpFrames(tester);
      expect(find.textContaining('旧密码立即失效'), findsOneWidget);

      await tester.tap(find.text('重置密码').last);
      await pumpFrames(tester);

      expect(repository.resetCallCount, 1);
      expect(find.text('密码已重置'), findsOneWidget);
      expect(readOnlyTexts(tester), contains('Reset#2026'));
      expect(find.text('取消'), findsNothing);

      await tester.tap(find.text('我已交付，关闭'));
      await pumpFrames(tester);

      expect(readOnlyTexts(tester), isNot(contains('Reset#2026')));
      expect(find.text('Reset#2026'), findsNothing);
      expect(find.textContaining('新密码只显示一次'), findsOneWidget);
    });

    testWidgets('取消确认不发起重置请求', (WidgetTester tester) async {
      final FakePersonnelRepository repository = FakePersonnelRepository(
        records: <Personnel>[testPersonnel(id: 'u-1', name: '张三')],
      );
      await pumpPage(tester, repository: repository, viewer: adminViewer);

      await tester.tap(find.text('重置密码'));
      await pumpFrames(tester);
      await tester.tap(find.text('取消'));
      await pumpFrames(tester);

      expect(repository.resetCallCount, 0);
      expect(find.text('密码已重置'), findsNothing);
    });
  });

  group('离职：DISABLED 且记录保留', () {
    testWidgets('确认后标记为已离职并保留记录，界面同步状态', (WidgetTester tester) async {
      final FakePersonnelRepository repository = FakePersonnelRepository(
        records: <Personnel>[testPersonnel(id: 'u-1', name: '张三')],
      );
      await pumpPage(tester, repository: repository, viewer: adminViewer);

      await tester.tap(find.text('离职'));
      await pumpFrames(tester);

      expect(find.textContaining('记录仍会保留'), findsOneWidget);
      await tester.tap(find.text('标记为已离职'));
      await pumpFrames(tester);

      expect(repository.disableCallCount, 1);
      expect(repository.records.length, 1, reason: '离职不删除记录');
      expect(repository.records.single.isDisabled, isTrue);
      expect(find.text('已标记为已离职，记录保留。'), findsOneWidget);
    });

    testWidgets('取消确认不发起离职请求', (WidgetTester tester) async {
      final FakePersonnelRepository repository = FakePersonnelRepository(
        records: <Personnel>[testPersonnel(id: 'u-1', name: '张三')],
      );
      await pumpPage(tester, repository: repository, viewer: adminViewer);

      await tester.tap(find.text('离职'));
      await pumpFrames(tester);
      await tester.tap(find.text('取消'));
      await pumpFrames(tester);

      expect(repository.disableCallCount, 0);
      expect(repository.records.single.isDisabled, isFalse);
    });
  });

  group('完整生命周期：变更资料', () {
    testWidgets('管理员变更资料走独立表单，不含密码字段', (WidgetTester tester) async {
      final FakePersonnelRepository repository = FakePersonnelRepository(
        records: <Personnel>[
          testPersonnel(
            id: 'u-1',
            name: '张三',
            position: PositionName.staff,
            phone: '+86 010-0001',
          ),
        ],
      );
      await pumpPage(tester, repository: repository, viewer: adminViewer);

      await tester.tap(find.text('编辑资料'));
      await pumpFrames(tester);

      expect(find.byType(PersonnelDetailPane), findsOneWidget);
      final Iterable<TextField> fields = tester.widgetList<TextField>(
        find.byType(TextField),
      );
      expect(fields.where((TextField field) => field.obscureText), isEmpty);

      await tester.enterText(
        find.byKey(const Key('personnel-inline-name')),
        '张新',
      );
      await tester.enterText(
        find.byKey(const Key('personnel-inline-idCard')),
        '110101199001011237',
      );
      await tester.enterText(
        find.byKey(const Key('personnel-inline-phone')),
        '13900139000',
      );
      await tester.enterText(
        find.byKey(const Key('personnel-inline-email')),
        'zhangsan@example.com',
      );
      await tester.tap(find.text('保存'));
      await pumpFrames(tester);

      expect(repository.updateCallCount, 1);
      expect(repository.lastUpdateUserId, 'u-1');
      expect(repository.lastUpdateDraft!.name, '张新');
      expect(repository.lastUpdateDraft!.idCard, '110101199001011237');
      expect(repository.lastUpdateDraft!.phone, '13900139000');
      expect(repository.lastUpdateDraft!.email, 'zhangsan@example.com');
      expect(find.text('资料已保存。'), findsOneWidget);
      expect(find.text('13900139000'), findsWidgets);
    });

    testWidgets('空身份证管理员仅改邮箱/电话/MBTI 成功，不发送空证件号', (WidgetTester tester) async {
      final FakePersonnelRepository repository = FakePersonnelRepository(
        records: <Personnel>[
          testPersonnel(
            id: '28',
            name: '管理员甲',
            position: PositionName.admin,
            idCard: '',
            email: '',
            phone: '',
          ),
        ],
      );
      await pumpPage(tester, repository: repository, viewer: adminViewer);

      await tester.tap(find.text('管理员甲 · 管理员'));
      await pumpFrames(tester);
      await tester.tap(find.text('编辑资料'));
      await pumpFrames(tester);

      expect(find.byKey(const Key('personnel-inline-idCard')), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('personnel-inline-email')),
        'admin@example.com',
      );
      await tester.enterText(
        find.byKey(const Key('personnel-inline-phone')),
        '13800138000',
      );
      await reveal(tester, find.byKey(const Key('personnel-inline-mbti')));
      await tester.tap(find.byKey(const Key('personnel-inline-mbti')));
      await pumpFrames(tester);
      await tester.tap(find.text('INTJ').hitTestable().last);
      await pumpFrames(tester);
      await tester.tap(find.text('保存'));
      await pumpFrames(tester);

      expect(repository.updateCallCount, 1);
      expect(repository.lastUpdateDraft!.idCard, isEmpty);
      expect(repository.lastUpdateDraft!.email, 'admin@example.com');
      expect(repository.lastUpdateDraft!.phone, '13800138000');
      expect(repository.lastUpdateDraft!.mbti, MbtiType.intj);
      expect(find.text('资料已保存。'), findsOneWidget);
      expect(find.text('管理合同'), findsNothing);
    });

    testWidgets('留空电话/MBTI 清除，生日以身份证推导展示且不单独提交', (WidgetTester tester) async {
      final FakePersonnelRepository repository = FakePersonnelRepository(
        records: <Personnel>[
          testPersonnel(
            id: 'u-1',
            name: '张三',
            idCard: '110101199001011237',
            birthday: DateTime(1980, 5, 6),
            position: PositionName.staff,
            phone: '010-0001',
            mbti: MbtiType.intj,
          ),
        ],
      );
      await pumpPage(tester, repository: repository, viewer: adminViewer);

      await tester.tap(find.text('编辑资料'));
      await pumpFrames(tester);

      await tester.enterText(
        find.byKey(const Key('personnel-inline-phone')),
        '',
      );
      await reveal(tester, find.byKey(const Key('personnel-inline-mbti')));
      await tester.tap(find.byKey(const Key('personnel-inline-mbti')));
      await pumpFrames(tester);
      await tester.tap(find.text('未填写').hitTestable().last);
      await pumpFrames(tester);
      await tester.tap(find.text('保存'));
      await pumpFrames(tester);

      expect(repository.updateCallCount, 1);
      expect(repository.lastUpdateDraft!.phone, isEmpty);
      expect(repository.lastUpdateDraft!.mbti, isNull);
      expect(
        repository.lastUpdateDraft.toString(),
        isNot(contains('1980')),
        reason: '生日没有写入形状，旧后端生日不会被提交',
      );
      expect(repository.records.single.birthday, DateTime(1980, 5, 6));
      expect(find.text('资料已保存。'), findsOneWidget);
      expect(find.text('1990.01.01'), findsWidgets);
      expect(find.text('1980.05.06'), findsNothing);
      // 电话与 MBTI 显示未填写；生日有推导值，因此恰好两处。
      expect(
        find.descendant(
          of: find.byType(PersonnelDetailPane),
          matching: find.text('未填写'),
        ),
        findsNWidgets(3),
      );
    });
  });

  group('读取失败与权限态', () {
    testWidgets('未连接后端时如实报错，不渲染任何人员', (WidgetTester tester) async {
      await pumpPage(
        tester,
        repository: const UnavailableAdminPersonnelRepository(),
        viewer: adminViewer,
      );

      expect(find.text('人员列表加载失败'), findsOneWidget);
      expect(find.textContaining('暂时无法访问人员数据'), findsWidgets);
      expect(find.text('重新读取'), findsOneWidget);
      expect(find.byType(PersonnelStatusChip), findsNothing);
    });

    testWidgets('无权限读取显示权限态，文案统一', (WidgetTester tester) async {
      final FakePersonnelRepository repository = FakePersonnelRepository()
        ..listFailure = const PersonnelFailure(PersonnelFailureKind.forbidden);
      await pumpPage(tester, repository: repository, viewer: headViewer);

      expect(find.text('没有查看人员资料的权限'), findsOneWidget);
      expect(find.text('没有执行该操作的权限。'), findsWidgets);
    });

    testWidgets('详情读取失败给出重试入口，重试后显示完整字段', (WidgetTester tester) async {
      final FakePersonnelRepository repository =
          FakePersonnelRepository(
              records: <Personnel>[
                testPersonnel(id: 'u-1', name: '张三', phone: '0000-1234'),
              ],
            )
            ..loadFailure = const PersonnelFailure(
              PersonnelFailureKind.backendUnavailable,
            );
      await pumpPage(tester, repository: repository, viewer: adminViewer);

      expect(find.textContaining('暂时无法访问人员数据'), findsWidgets);
      expect(find.text('编号'), findsNothing);

      repository.loadFailure = null;
      // 右栏详情的重试入口：与左栏新出现的合同到期提醒重试（同一文案）区分。
      await tester.tap(
        find.descendant(
          of: find.byType(PersonnelDetailPane),
          matching: find.text('重试'),
        ),
      );
      await pumpFrames(tester);

      expect(find.byKey(const Key('personnel-sort-username')), findsOneWidget);
      expect(find.text('0000-1234'), findsWidgets);
    });

    testWidgets('管理端准入被拒时上报外壳（降级退出管理端）', (WidgetTester tester) async {
      final RecordingAdminSessionPort port = RecordingAdminSessionPort();
      final AdminAccessGuard guard = AdminAccessGuard(port);
      addTearDown(port.dispose);
      addTearDown(guard.dispose);
      final FakePersonnelRepository repository = FakePersonnelRepository()
        ..listFailure = const PersonnelFailure(
          PersonnelFailureKind.admissionDenied,
        );

      await pumpPage(
        tester,
        repository: repository,
        viewer: adminViewer,
        wrap: (Widget child) =>
            AdminSessionScope(session: port, guard: guard, child: child),
      );

      expect(port.reportedDenials, <AdminDenialReason>[
        AdminDenialReason.downgradedToEmployee,
      ], reason: '只上报一次，且原因明确为降级');
      expect(find.textContaining('管理端登录资格已失效'), findsWidgets);
    });

    testWidgets('普通业务权限不足不上报外壳，避免误退出管理端', (WidgetTester tester) async {
      final RecordingAdminSessionPort port = RecordingAdminSessionPort();
      final AdminAccessGuard guard = AdminAccessGuard(port);
      addTearDown(port.dispose);
      addTearDown(guard.dispose);
      final FakePersonnelRepository repository = FakePersonnelRepository()
        ..listFailure = const PersonnelFailure(PersonnelFailureKind.forbidden);

      await pumpPage(
        tester,
        repository: repository,
        viewer: headViewer,
        wrap: (Widget child) =>
            AdminSessionScope(session: port, guard: guard, child: child),
      );

      expect(port.reportedDenials, isEmpty);
      expect(find.text('没有查看人员资料的权限'), findsOneWidget);
    });
  });

  group('长文本、主题与窄屏', () {
    testWidgets('长姓名与长电话号码可在浮层读到完整原值', (WidgetTester tester) async {
      const String longName = '欧阳长风测试超长姓名占位';
      const String longPhone = '+86 010-0000-1111-2222-3333-4444';
      final FakePersonnelRepository repository = FakePersonnelRepository(
        records: <Personnel>[
          testPersonnel(id: 'u-1', name: longName, phone: longPhone),
        ],
      );
      await pumpPage(
        tester,
        repository: repository,
        viewer: adminViewer,
        surface: const Size(1000, 800),
      );

      expect(find.text(longPhone), findsWidgets);

      final TestGesture gesture = await tester.createGesture(
        kind: PointerDeviceKind.mouse,
      );
      await gesture.addPointer(location: Offset.zero);
      addTearDown(gesture.removePointer);
      await tester.pump();
      await gesture.moveTo(
        tester.getCenter(
          find
              .descendant(
                of: find.byType(PersonnelListView),
                matching: find.text(longPhone),
              )
              .first,
        ),
      );
      await pumpFrames(tester);

      final Finder overlay = find.byKey(AdminFullTextOverlay.overlayKey);
      expect(overlay, findsOneWidget, reason: '悬停读出完整原文');
      expect(
        tester
            .widget<SelectableText>(
              find.descendant(
                of: overlay,
                matching: find.byType(SelectableText),
              ),
            )
            .data,
        longPhone,
      );
    });

    testWidgets('深色主题与放大文字下仍完整呈现列表', (WidgetTester tester) async {
      final FakePersonnelRepository repository = FakePersonnelRepository(
        records: <Personnel>[
          testPersonnel(id: 'u-1', name: '张三', mbti: MbtiType.estj),
        ],
      );
      await pumpPage(
        tester,
        repository: repository,
        viewer: adminViewer,
        theme: AppTheme.dark(),
        textScale: 1.3,
      );

      expect(find.text('张三'), findsWidgets);
      expect(find.text('ESTJ'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('窄屏可从人员列表进入完整详情并返回', (WidgetTester tester) async {
      final FakePersonnelRepository repository = FakePersonnelRepository(
        records: <Personnel>[testPersonnel(id: 'u-1', name: '张三')],
      );
      await pumpPage(
        tester,
        repository: repository,
        viewer: adminViewer,
        surface: const Size(600, 900),
      );

      expect(find.byKey(const Key('personnel-sort-username')), findsOneWidget);
      await tester.tap(find.byKey(const Key('personnel-row-u-1')));
      await pumpFrames(tester);
      expect(find.text('电话'), findsWidgets);
      expect(find.byType(PersonnelDetailPane), findsOneWidget);
      expect(find.text('姓名'), findsWidgets);
      await tester.tap(find.byKey(const Key('personnel-back-to-list')));
      await pumpFrames(tester);
      expect(find.byKey(const Key('personnel-row-u-1')), findsOneWidget);
    });
  });

  group('合同右栏与到期提醒', () {
    testWidgets('提醒加载中不伪称无合同', (tester) async {
      final gate = Completer<void>();
      final repository = FakePersonnelRepository(
        records: [testPersonnel(id: '1', name: '甲')],
      );
      final contracts = FakeEmployeeContractRepository(
        reminders: EmployeeContractReminderPage(
          asOfDate: DateTime(2026, 6, 1),
          items: const [],
        ),
      )..remindersGate = gate;
      await pumpPage(
        tester,
        repository: repository,
        viewer: adminViewer,
        contractRepository: contracts,
      );
      expect(find.text('合同信息读取中'), findsOneWidget);
      expect(find.text('无合同'), findsNothing);
      gate.complete();
      await pumpFrames(tester);
      expect(find.text('合同信息读取中'), findsNothing);
      expect(find.text('无合同'), findsNothing);
    });

    testWidgets('行末区分无合同、已到期和无有效合同', (tester) async {
      final repository = FakePersonnelRepository(
        records: [
          testPersonnel(id: '1', name: '甲'),
          testPersonnel(id: '2', name: '乙'),
          testPersonnel(id: '3', name: '丙'),
        ],
      );
      final contracts = FakeEmployeeContractRepository(
        reminders: EmployeeContractReminderPage(
          asOfDate: DateTime(2026, 6, 1),
          items: const [
            EmployeeContractReminder(
              userId: 1,
              contractId: null,
              daysRemaining: null,
              kind: EmployeeContractReminderKind.noContract,
            ),
            EmployeeContractReminder(
              userId: 2,
              contractId: 7,
              daysRemaining: null,
              kind: EmployeeContractReminderKind.expired,
            ),
            EmployeeContractReminder(
              userId: 3,
              contractId: null,
              daysRemaining: null,
              kind: EmployeeContractReminderKind.noValidContract,
            ),
          ],
        ),
      );
      await pumpPage(
        tester,
        repository: repository,
        viewer: adminViewer,
        contractRepository: contracts,
      );
      expect(find.text('无合同'), findsOneWidget);
      expect(find.text('合同已到期'), findsOneWidget);
      expect(find.text('无有效合同'), findsOneWidget);
    });

    testWidgets('仅停用历史显示无有效合同，其余无提醒人员不造状态', (tester) async {
      final repository = FakePersonnelRepository(
        records: [
          testPersonnel(id: '1', name: '未生效'),
          testPersonnel(id: '2', name: '无固定期限'),
          testPersonnel(id: '3', name: '仅停用历史'),
          testPersonnel(id: '4', name: '已离职', status: PersonnelStatus.disabled),
        ],
      );
      // 服务端已完成合同分类与账号过滤；页面只呈现其稀疏结果。
      final contracts = FakeEmployeeContractRepository(
        reminders: EmployeeContractReminderPage(
          asOfDate: DateTime(2026, 6, 1),
          items: const [
            EmployeeContractReminder(
              userId: 3,
              kind: EmployeeContractReminderKind.noValidContract,
              contractId: null,
              daysRemaining: null,
            ),
          ],
        ),
      );
      await pumpPage(
        tester,
        repository: repository,
        viewer: adminViewer,
        contractRepository: contracts,
      );
      for (final id in ['1', '2', '4']) {
        final row = find.byKey(Key('personnel-row-$id'));
        expect(
          find.descendant(of: row, matching: find.text('无合同')),
          findsNothing,
        );
        expect(
          find.descendant(of: row, matching: find.text('无有效合同')),
          findsNothing,
        );
        expect(
          find.descendant(of: row, matching: find.textContaining('到期')),
          findsNothing,
        );
      }
      expect(
        find.descendant(
          of: find.byKey(const Key('personnel-row-3')),
          matching: find.text('无有效合同'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('提醒读取失败独立提示并可重试，人员表保持可用', (WidgetTester tester) async {
      // 人员 id 为数字字符串，与合同提醒的 userId 语义一致。
      final FakePersonnelRepository repository = FakePersonnelRepository(
        records: <Personnel>[testPersonnel(id: '1', name: '张三')],
      );
      final FakeEmployeeContractRepository contracts =
          FakeEmployeeContractRepository(
            reminders: EmployeeContractReminderPage(
              asOfDate: DateTime(2026, 6, 1),
              items: [
                EmployeeContractReminder(
                  userId: 1,
                  contractId: 7,
                  daysRemaining: 30,
                ),
              ],
            ),
          )..nextRemindersFailure = AppFailure.network();
      await pumpPage(
        tester,
        repository: repository,
        viewer: adminViewer,
        contractRepository: contracts,
      );

      // 失败独立呈现；人员表不受影响，详情照常可读。
      expect(
        find.byKey(const Key('contract-reminder-failure')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('contract-reminder-retry')), findsOneWidget);
      expect(find.text('张三'), findsWidgets);
      expect(find.text('合同信息读取失败'), findsOneWidget);
      expect(find.text('无合同'), findsNothing);
      expect(find.byKey(const Key('personnel-sort-username')), findsOneWidget);

      // 重试成功后横幅消失，行级提醒 chip 出现。
      contracts.nextRemindersFailure = null;
      await tester.tap(find.byKey(const Key('contract-reminder-retry')));
      await pumpFrames(tester);
      expect(find.byKey(const Key('contract-reminder-failure')), findsNothing);
      expect(find.text('合同将在30天后到期'), findsOneWidget);
    });

    testWidgets('服务端返回 0 天时人员行显示合同今天到期', (WidgetTester tester) async {
      final FakePersonnelRepository repository = FakePersonnelRepository(
        records: <Personnel>[testPersonnel(id: '1', name: '张三')],
      );
      final contracts = FakeEmployeeContractRepository(
        reminders: EmployeeContractReminderPage(
          asOfDate: DateTime(2026, 6, 1),
          items: <EmployeeContractReminder>[
            EmployeeContractReminder(
              userId: 1,
              contractId: 7,
              daysRemaining: 0,
            ),
          ],
        ),
      );
      await pumpPage(
        tester,
        repository: repository,
        viewer: adminViewer,
        contractRepository: contracts,
      );

      expect(find.text('合同今天到期'), findsOneWidget);
    });

    testWidgets('命中提醒的员工行显示到期 chip；详情提供合同入口', (WidgetTester tester) async {
      // 人员 id 为数字字符串，与合同提醒的 userId 语义一致。
      final FakePersonnelRepository repository = FakePersonnelRepository(
        records: <Personnel>[testPersonnel(id: '1', name: '张三')],
      );
      final FakeEmployeeContractRepository contracts =
          FakeEmployeeContractRepository(
            reminders: EmployeeContractReminderPage(
              asOfDate: DateTime(2026, 6, 1),
              items: [
                EmployeeContractReminder(
                  userId: 1,
                  contractId: 7,
                  daysRemaining: 1,
                ),
              ],
            ),
          );
      await pumpPage(
        tester,
        repository: repository,
        viewer: adminViewer,
        contractRepository: contracts,
      );

      // 到期边界由服务端判定：服务端返回的提醒原样渲染。
      expect(find.text('合同将在1天后到期'), findsOneWidget);
      // 详情右栏提供劳动合同入口；进入后原位切换为合同窗格。
      final contractEntry = find.text('管理合同');
      expect(contractEntry, findsWidgets);
      await tester.tap(contractEntry.first);
      await pumpFrames(tester);
      expect(find.text('返回资料'), findsOneWidget);
      expect(find.text('合同管理 · 张三'), findsOneWidget);
    });

    testWidgets('管理员与创始人目标不显示合同状态与合同入口，资料编辑仍可用', (WidgetTester tester) async {
      final FakePersonnelRepository repository = FakePersonnelRepository(
        records: <Personnel>[
          testPersonnel(id: '1', name: '员工甲', phone: '13800138000'),
          testPersonnel(
            id: '8',
            name: '管理员甲',
            position: PositionName.admin,
            phone: '13800138000',
          ),
          testPersonnel(
            id: '9',
            name: '创始人甲',
            position: PositionName.founder,
            phone: '13800138000',
          ),
        ],
      );
      final FakeEmployeeContractRepository contracts =
          FakeEmployeeContractRepository(
            reminders: EmployeeContractReminderPage(
              asOfDate: DateTime(2026, 6, 1),
              items: <EmployeeContractReminder>[
                EmployeeContractReminder(
                  userId: 1,
                  contractId: 7,
                  daysRemaining: 1,
                ),
                EmployeeContractReminder(
                  userId: 8,
                  contractId: 8,
                  daysRemaining: 0,
                ),
                EmployeeContractReminder(
                  userId: 9,
                  contractId: 9,
                  daysRemaining: 0,
                ),
              ],
            ),
          );
      await pumpPage(
        tester,
        repository: repository,
        viewer: adminViewer,
        contractRepository: contracts,
      );

      // 普通员工既有状态与入口保持不变。
      expect(find.text('合同将在1天后到期'), findsOneWidget);
      expect(find.text('管理合同'), findsOneWidget);
      final Set<String> requested = <String>{
        for (final List<String> ids in contracts.remindersUserIds) ...ids,
      };
      expect(requested, contains('1'));
      expect(requested, isNot(contains('8')));
      expect(requested, isNot(contains('9')));

      // 顶层管理员/创始人行无任何合同状态。
      expect(
        find.ancestor(
          of: find.text('管理员甲 · 管理员'),
          matching: find.byType(PersonnelRootSection),
        ),
        findsOneWidget,
      );
      expect(find.text('合同已到期'), findsNothing);

      for (final String rootLabel in <String>['管理员甲 · 管理员', '创始人甲 · 创始人']) {
        await tester.tap(find.text(rootLabel));
        await pumpFrames(tester);
        expect(find.text('编辑资料'), findsOneWidget);
        expect(find.text('管理合同'), findsNothing);
      }

      // 管理员资料编辑仍可进入并保存。
      await tester.tap(find.text('管理员甲 · 管理员'));
      await pumpFrames(tester);
      await tester.tap(find.text('编辑资料'));
      await pumpFrames(tester);
      expect(find.byKey(const Key('personnel-inline-phone')), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('personnel-inline-phone')),
        '13900139000',
      );
      await tester.tap(find.text('保存'));
      await pumpFrames(tester);
      expect(repository.lastUpdateUserId, '8');
      expect(find.text('管理合同'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    /// 实际人员页使用的合同端口替身：空/有历史、上传凭据、创建结果与提醒。
    FakeEmployeeContractRepository buildContracts({
      List<EmployeeContract> items = const <EmployeeContract>[],
      EmployeeContractReminderPage? reminders,
    }) {
      final created = contractFixture(contractId: 9, contractNo: 'HT-NEW');
      final repository = FakeEmployeeContractRepository(
        pages: <int, EmployeeContractPage>{
          0: pageFixture(
            items: items,
            page: 0,
            total: items.length,
            defaultContractId: items.isEmpty ? null : items.first.contractId,
          ),
        },
        contracts: <int, EmployeeContract>{
          for (final EmployeeContract item in items) item.contractId: item,
          9: created,
        },
        receipts: <String, EmployeeContractUploadReceipt>{
          'contract.pdf': EmployeeContractUploadReceipt(
            receipt: 'receipt-1',
            fileName: 'contract.pdf',
            size: 6,
            expiresAt: DateTime.now().add(const Duration(days: 7)),
          ),
        },
        reminders:
            reminders ??
            EmployeeContractReminderPage(
              asOfDate: DateTime(2026, 6, 1),
              items: const <EmployeeContractReminder>[],
            ),
      )..createdContract = created;
      return repository;
    }

    Future<EmployeeContractFilePick?> Function() filePicker() =>
        () async => const EmployeeContractFilePick(
          fileName: 'contract.pdf',
          bytes: <int>[0x25, 0x50, 0x44, 0x46, 0x2d, 0x31],
        );

    /// 走真实表单填出一份可提交草稿（日期选与初值不同的日期才会写回）。
    Future<void> fillDraft(WidgetTester tester) async {
      await tester.enterText(
        find.byKey(const Key('employee-contract-salary')),
        '8500',
      );
      await tester.enterText(
        find.byKey(const Key('employee-contract-no')),
        'HT-NEW',
      );
      await pumpFrames(tester);
      await tester.tap(find.byKey(const Key('employee-contract-term-type')));
      await pumpFrames(tester);
      await tester.tap(find.text('无固定期限').last);
      await pumpFrames(tester);
      for (final String key in <String>[
        'employee-contract-signed-on',
        'employee-contract-starts-on',
      ]) {
        await tester.tap(find.byKey(Key(key)));
        await pumpFrames(tester);
        final Finder dialog = find.byType(DatePickerDialog);
        expect(dialog, findsOneWidget);
        await tester.tap(
          find.descendant(of: dialog, matching: find.text('2')).first,
        );
        await pumpFrames(tester);
        await tester.tap(
          find.descendant(of: dialog, matching: find.text('确定')),
        );
        await pumpFrames(tester);
      }
      await tester.ensureVisible(
        find.byKey(const Key('employee-contract-salary')),
      );
      await tester.enterText(
        find.byKey(const Key('employee-contract-salary')),
        '12000',
      );
      await pumpFrames(tester);
      await tester.tap(find.byKey(const Key('employee-contract-select-file')));
      await pumpFrames(tester);
      expect(
        find.byKey(const Key('employee-contract-attachment-state')),
        findsOneWidget,
      );
      expect(find.textContaining('上传成功'), findsOneWidget);
    }

    testWidgets('窄窗口返回列表前保护合同草稿', (tester) async {
      final repository = FakePersonnelRepository(
        records: [testPersonnel(id: '1', name: '张三')],
      );
      final contracts = buildContracts();
      await pumpPage(
        tester,
        repository: repository,
        viewer: adminViewer,
        contractRepository: contracts,
        surface: const Size(700, 800),
      );
      await tester.tap(find.byKey(const Key('personnel-row-1')));
      await pumpFrames(tester);
      await tester.tap(find.text('管理合同').first);
      await pumpFrames(tester);
      await tester.tap(find.byKey(const Key('employee-contract-empty-create')));
      await pumpFrames(tester);
      await tester.enterText(
        find.byKey(const Key('employee-contract-no')),
        '草稿合同',
      );
      await tester.tap(find.byKey(const Key('personnel-back-to-list')));
      await pumpFrames(tester);
      expect(find.text('放弃未提交的合同草稿？'), findsOneWidget);
      await tester.tap(find.byKey(const Key('contracts-leave-cancel')));
      await pumpFrames(tester);
      expect(find.text('草稿合同'), findsOneWidget);
      await tester.tap(find.byKey(const Key('personnel-back-to-list')));
      await pumpFrames(tester);
      await tester.tap(find.byKey(const Key('contracts-leave-discard')));
      await pumpFrames(tester);
      expect(find.byKey(const Key('personnel-row-1')), findsOneWidget);
      expect(contracts.createCallCount, 0);
      expect(tester.takeException(), isNull);
    });

    testWidgets('实际人员页停用后到期提醒变为无有效合同', (WidgetTester tester) async {
      final FakePersonnelRepository repository = FakePersonnelRepository(
        records: <Personnel>[testPersonnel(id: '1', name: '张三')],
      );
      final contracts = buildContracts(
        items: <EmployeeContract>[contractFixture(contractId: 7)],
        reminders: EmployeeContractReminderPage(
          asOfDate: DateTime(2026, 6, 1),
          items: <EmployeeContractReminder>[
            EmployeeContractReminder(
              userId: 1,
              contractId: 7,
              daysRemaining: 30,
            ),
          ],
        ),
      );
      await pumpPage(
        tester,
        repository: repository,
        viewer: adminViewer,
        contractRepository: contracts,
      );
      expect(find.text('合同将在30天后到期'), findsOneWidget);

      await tester.tap(find.text('管理合同').first);
      await pumpFrames(tester);
      expect(
        find.byKey(const Key('employee-contract-disable')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('employee-contract-disable')));
      await pumpFrames(tester);
      expect(find.text('停用后不可恢复，合同与附件保留。'), findsOneWidget);
      await tester.tap(find.byKey(const Key('contracts-disable-cancel')));
      await pumpFrames(tester);
      expect(contracts.disableCallCount, 0);

      await tester.tap(find.byKey(const Key('employee-contract-disable')));
      await pumpFrames(tester);
      contracts.reminders = EmployeeContractReminderPage(
        asOfDate: DateTime(2026, 6, 1),
        items: const <EmployeeContractReminder>[
          EmployeeContractReminder(
            userId: 1,
            contractId: null,
            daysRemaining: null,
            kind: EmployeeContractReminderKind.noValidContract,
          ),
        ],
      );
      await tester.tap(find.byKey(const Key('contracts-disable-confirm')));
      await pumpFrames(tester, frames: 40);
      expect(contracts.disableCallCount, 1);
      expect(find.text('合同将在30天后到期'), findsNothing);
      expect(find.text('无有效合同'), findsOneWidget);
      expect(
        find.byKey(const Key('employee-contract-history-7')),
        findsOneWidget,
      );
    });

    testWidgets('返回资料保存并离开：创建成功后重查该员工提醒', (WidgetTester tester) async {
      final FakePersonnelRepository repository = FakePersonnelRepository(
        records: <Personnel>[testPersonnel(id: '1', name: '张三')],
      );
      final contracts = buildContracts(
        reminders: EmployeeContractReminderPage(
          asOfDate: DateTime(2026, 6, 1),
          items: <EmployeeContractReminder>[
            EmployeeContractReminder(
              userId: 1,
              contractId: 7,
              daysRemaining: 30,
            ),
          ],
        ),
      );
      await pumpPage(
        tester,
        repository: repository,
        viewer: adminViewer,
        contractRepository: contracts,
        contractFilePicker: filePicker(),
      );
      expect(find.text('合同将在30天后到期'), findsOneWidget);

      await tester.tap(find.text('管理合同').first);
      await pumpFrames(tester);
      await tester.tap(find.byKey(const Key('employee-contract-empty-create')));
      await pumpFrames(tester);
      contracts.onRecognize = () async =>
          const EmployeeContractRecognition(name: '李明', idCard: '5678X');
      await fillDraft(tester);
      expect(find.text('姓名与当前员工不一致：识别值 李明，员工值 张三'), findsOneWidget);
      expect(find.textContaining('员工值 110101199001011237'), findsOneWidget);

      contracts.reminders = EmployeeContractReminderPage(
        asOfDate: DateTime(2026, 6, 1),
        items: <EmployeeContractReminder>[
          EmployeeContractReminder(userId: 1, contractId: 9, daysRemaining: 5),
        ],
      );
      await tester.tap(find.byKey(const Key('employee-contract-back')));
      await pumpFrames(tester);
      await tester.tap(find.byKey(const Key('employee-contract-leave-save')));
      await pumpFrames(tester, frames: 40);

      expect(contracts.createCallCount, 1);
      expect(repository.updateCallCount, 0);
      expect(find.text('合同将在5天后到期'), findsOneWidget);
      expect(find.byKey(const Key('personnel-sort-username')), findsOneWidget);
    });

    testWidgets('切员工保存并离开：创建成功后共用写后提醒刷新', (WidgetTester tester) async {
      final FakePersonnelRepository repository = FakePersonnelRepository(
        records: <Personnel>[
          testPersonnel(id: '1', name: '张三'),
          testPersonnel(id: '2', name: '李四'),
        ],
      );
      final contracts = buildContracts(
        reminders: EmployeeContractReminderPage(
          asOfDate: DateTime(2026, 6, 1),
          items: <EmployeeContractReminder>[
            EmployeeContractReminder(
              userId: 1,
              contractId: 7,
              daysRemaining: 30,
            ),
          ],
        ),
      );
      await pumpPage(
        tester,
        repository: repository,
        viewer: adminViewer,
        contractRepository: contracts,
        contractFilePicker: filePicker(),
      );
      await tester.tap(find.text('管理合同').first);
      await pumpFrames(tester);
      await tester.tap(find.byKey(const Key('employee-contract-empty-create')));
      await pumpFrames(tester);
      await fillDraft(tester);

      contracts.reminders = EmployeeContractReminderPage(
        asOfDate: DateTime(2026, 6, 1),
        items: <EmployeeContractReminder>[
          EmployeeContractReminder(userId: 1, contractId: 9, daysRemaining: 3),
        ],
      );
      await tester.tap(find.byKey(const Key('personnel-row-2')));
      await pumpFrames(tester);
      expect(find.byKey(const Key('contracts-leave-save')), findsOneWidget);
      await tester.tap(find.byKey(const Key('contracts-leave-save')));
      await pumpFrames(tester, frames: 40);

      expect(contracts.createCallCount, 1);
      expect(find.text('合同将在3天后到期'), findsOneWidget);
      expect(find.text('合同管理 · 张三'), findsNothing);
    });

    testWidgets('路由离开保存并离开：创建成功后共用写后提醒刷新', (WidgetTester tester) async {
      final guard = PersonnelLeaveGuard();
      final FakePersonnelRepository repository = FakePersonnelRepository(
        records: <Personnel>[testPersonnel(id: '1', name: '张三')],
      );
      final contracts = buildContracts(
        reminders: EmployeeContractReminderPage(
          asOfDate: DateTime(2026, 6, 1),
          items: <EmployeeContractReminder>[
            EmployeeContractReminder(
              userId: 1,
              contractId: 7,
              daysRemaining: 30,
            ),
          ],
        ),
      );
      await pumpPage(
        tester,
        repository: repository,
        viewer: adminViewer,
        contractRepository: contracts,
        contractFilePicker: filePicker(),
        wrap: (Widget child) => PersonnelLeaveScope(guard: guard, child: child),
      );
      await tester.tap(find.text('管理合同').first);
      await pumpFrames(tester);
      await tester.tap(find.byKey(const Key('employee-contract-empty-create')));
      await pumpFrames(tester);
      await fillDraft(tester);

      contracts.reminders = EmployeeContractReminderPage(
        asOfDate: DateTime(2026, 6, 1),
        items: <EmployeeContractReminder>[
          EmployeeContractReminder(userId: 1, contractId: 9, daysRemaining: 1),
        ],
      );
      final Future<bool> leaving = guard.confirm();
      await pumpFrames(tester);
      expect(find.byKey(const Key('contracts-leave-save')), findsOneWidget);
      await tester.tap(find.byKey(const Key('contracts-leave-save')));
      await pumpFrames(tester, frames: 40);

      expect(await leaving, isTrue);
      expect(contracts.createCallCount, 1);
      expect(find.text('合同将在1天后到期'), findsOneWidget);
    });

    testWidgets('提醒请求失权联动清除已打开合同与草稿', (WidgetTester tester) async {
      final FakePersonnelRepository repository = FakePersonnelRepository(
        records: <Personnel>[testPersonnel(id: '1', name: '张三')],
      );
      final contracts = buildContracts(
        items: <EmployeeContract>[contractFixture(contractId: 7)],
        reminders: EmployeeContractReminderPage(
          asOfDate: DateTime(2026, 6, 1),
          items: <EmployeeContractReminder>[
            EmployeeContractReminder(
              userId: 1,
              contractId: 7,
              daysRemaining: 30,
            ),
          ],
        ),
      );
      // 初始提醒请求挂起，先让实际页面打开合同并形成草稿。
      contracts.remindersGate = Completer<void>();
      await pumpPage(
        tester,
        repository: repository,
        viewer: adminViewer,
        contractRepository: contracts,
        contractFilePicker: filePicker(),
      );
      await tester.tap(find.text('管理合同').first);
      await pumpFrames(tester);
      await tester.tap(find.byKey(const Key('employee-contract-create')));
      await pumpFrames(tester);
      await tester.enterText(
        find.byKey(const Key('employee-contract-no')),
        'HT-DRAFT',
      );
      await tester.tap(find.byKey(const Key('employee-contract-select-file')));
      await pumpFrames(tester);
      expect(find.textContaining('上传成功'), findsOneWidget);

      // 提醒查询返回失权：合同内容、附件入口与草稿一并收束。
      contracts.nextRemindersFailure = AppFailure.forbidden(
        message: '无权查看合同到期信息。',
      );
      contracts.remindersGate?.complete();
      await pumpFrames(tester, frames: 40);

      expect(find.text('没有劳动合同权限'), findsWidgets);
      expect(find.byKey(const Key('employee-contract-no')), findsNothing);
      expect(
        find.byKey(const Key('employee-contract-attachment-state')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('contract-reminder-failure')),
        findsOneWidget,
      );
    });

    testWidgets('页面刷新自动核对服务端业务日并更新行提醒', (WidgetTester tester) async {
      final FakePersonnelRepository repository = FakePersonnelRepository(
        records: <Personnel>[testPersonnel(id: '1', name: '张三')],
      );
      final contracts = buildContracts(
        reminders: EmployeeContractReminderPage(
          asOfDate: DateTime(2026, 6, 1),
          items: <EmployeeContractReminder>[
            EmployeeContractReminder(
              userId: 1,
              contractId: 7,
              daysRemaining: 30,
            ),
          ],
        ),
      );
      await pumpPage(
        tester,
        repository: repository,
        viewer: adminViewer,
        contractRepository: contracts,
      );
      expect(find.text('合同将在30天后到期'), findsOneWidget);

      // 服务端已进入新业务日；页面自身刷新条件（非手工调用控制器）重新核对。
      contracts.reminders = EmployeeContractReminderPage(
        asOfDate: DateTime(2026, 6, 2),
        items: <EmployeeContractReminder>[
          EmployeeContractReminder(userId: 1, contractId: 7, daysRemaining: 29),
        ],
      );
      await tester.enterText(find.byKey(const Key('personnel-search')), '张');
      await tester.tap(find.byTooltip('搜索'));
      await pumpFrames(tester, frames: 40);

      expect(contracts.remindersCallCount, greaterThan(1));
      expect(find.text('合同将在29天后到期'), findsOneWidget);
    });
  });
}
