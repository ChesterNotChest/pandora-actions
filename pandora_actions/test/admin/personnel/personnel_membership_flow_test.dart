import 'package:pandora_actions/admin/features/personnel/widgets/personnel_detail_pane.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/admin/features/organization/organization_failure.dart';
import 'package:pandora_actions/admin/features/organization/organization_models.dart';
import 'package:pandora_actions/admin/features/personnel/contract_file_picker.dart';
import 'package:pandora_actions/admin/features/personnel/employee_contract_models.dart';
import 'package:pandora_actions/admin/features/personnel/employee_contract_repository.dart';
import 'package:pandora_actions/admin/features/personnel/personnel_models.dart';
import 'package:pandora_actions/admin/features/personnel/personnel_affiliation_controller.dart';
import 'package:pandora_actions/admin/features/personnel/personnel_detail_controller.dart';
import 'package:pandora_actions/admin/pages/admin_personnel_page.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import '../organization/organization_test_support.dart' hide adminViewer;
import 'support/fake_employee_contract_repository.dart';
import 'support/fake_personnel_repository.dart';

void main() {
  Future<void> pumpFrames(WidgetTester tester, {int frames = 30}) async {
    for (int i = 0; i < frames; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> pumpPage(
    WidgetTester tester, {
    required FakePersonnelRepository repository,
    required OrganizationOverview overview,
    PersonnelOperator? viewer = adminViewer,
    String? initialUserId,
    Future<void> Function({
      String? userId,
      String? departmentId,
      String? teamId,
    })?
    onOpenOrganization,
    OrganizationRepositoryOverride? organizationOverride,
    EmployeeContractRepository contractRepository =
        const UnavailableEmployeeContractRepository(),
    Future<EmployeeContractFilePick?> Function()? contractFilePicker,
    Size viewportSize = const Size(1400, 900),
  }) async {
    tester.view.physicalSize = viewportSize;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final organization =
        organizationOverride?.repository ??
        FakeOrganizationRepository(overview: overview);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: MediaQuery(
          data: MediaQueryData(size: viewportSize),
          child: AdminPersonnelPage(
            repository: repository,
            viewer: viewer,
            organizationRepository: organization,
            contractRepository: contractRepository,
            contractFilePicker: contractFilePicker,
            initialUserId: initialUserId,
            onOpenOrganization: onOpenOrganization,
          ),
        ),
      ),
    );
    await pumpFrames(tester);
  }

  const orgAdminViewer = OrganizationViewer(
    userId: 'u-admin',
    displayName: '安管',
    position: OrgPosition.admin,
  );

  OrganizationOverview overviewFor({
    OrganizationViewer viewer = orgAdminViewer,
    bool includeMember = true,
    String memberId = 'u-1',
    String memberName = '张三',
    OrgPosition memberPosition = OrgPosition.employee,
  }) {
    final member = OrgPerson(
      id: memberId,
      name: memberName,
      position: memberPosition,
      departmentId: includeMember ? 'd1' : null,
      teamId: includeMember ? 't1' : null,
    );
    final team = OrgTeam(
      id: 't1',
      name: 'A 组',
      departmentId: 'd1',
      leader: personLead1,
      members: includeMember ? <OrgPerson>[member] : const <OrgPerson>[],
    );
    final department = OrgDepartment(
      id: 'd1',
      name: '研发部',
      leader: personDeptHead,
      teams: <OrgTeam>[team],
      members: includeMember
          ? <OrgPerson>[personDeptHead, personLead1, member]
          : <OrgPerson>[personDeptHead, personLead1],
    );
    return OrganizationOverview(
      viewer: viewer,
      snapshot: OrganizationSnapshot(
        departments: <OrgDepartment>[department],
        directory: <OrgPerson>[personDeptHead, personLead1, member],
      ),
    );
  }

  test('归属刷新失败不显示旧归属', () async {
    final repository = FakeOrganizationRepository(overview: overviewFor());
    final controller = PersonnelAffiliationController(repository: repository);
    addTearDown(controller.dispose);
    await controller.load('u-1');
    expect(controller.affiliation!.departments.single.id, 'd1');
    repository.overviewError = AppFailure.network();
    await controller.retry();
    expect(controller.affiliation, isNull);
    expect(controller.failure!.kind, FailureKind.network);
    repository.overviewError = null;
    await controller.retry();
    expect(controller.affiliation!.departments.single.id, 'd1');
  });

  test('复职清池与生命周期', () async {
    final repository = FakePersonnelRepository(
      records: [
        testPersonnel(
          id: 'u-1',
          status: PersonnelStatus.disabled,
          position: PositionName.teamLead,
        ),
      ],
    );
    final detail = PersonnelDetailController(
      repository: repository,
      access: PersonnelAccess.forOperator(adminViewer),
    );
    addTearDown(detail.dispose);
    await detail.load('u-1');
    expect(detail.canReinstate, isTrue);
    expect(await detail.reinstate(), isTrue);
    expect(detail.personnel!.position, PositionName.staff);
    expect(detail.personnel!.status, PersonnelStatus.active);
    expect(repository.resetCallCount, 0);
    expect(repository.createCallCount, 0);
    final organization = FakeOrganizationRepository(
      overview: overviewFor(includeMember: false),
    );
    final affiliation = PersonnelAffiliationController(
      repository: organization,
    );
    addTearDown(affiliation.dispose);
    await affiliation.load('u-1');
    expect(affiliation.affiliation!.isEmpty, isTrue);
    expect(affiliation.affiliation!.canAssignAnyDepartment, isTrue);
  });

  testWidgets('roleReadOnlyNoControl', (tester) async {
    final person = testPersonnel(id: 'u-1', position: PositionName.teamLead);
    final repository = FakePersonnelRepository(records: [person]);
    await pumpPage(
      tester,
      repository: repository,
      overview: overviewFor(),
      initialUserId: person.id,
      onOpenOrganization: ({
        String? userId,
        String? departmentId,
        String? teamId,
      }) async {},
    );
    await tester.tap(find.text('编辑资料'));
    await pumpFrames(tester);
    expect(find.byType(PaperDropdownField<PositionName>), findsNothing);
    expect(find.text('角色由组织任命决定'), findsOneWidget);
    expect(find.text('前往组织页任命'), findsOneWidget);
    expect(find.byKey(const Key('personnel-form-department')), findsNothing);
    expect(repository.updateCallCount, 0);
  });

  group('人员详情部门与团队归属', () {
    testWidgets('singleAffiliationDetail', (tester) async {
      final repository = FakePersonnelRepository(
        records: <Personnel>[
          testPersonnel(id: 'u-2', name: '李四'),
          testPersonnel(id: 'u-1', name: '张三'),
        ],
      );
      final calls = <Map<String, String?>>[];
      await pumpPage(
        tester,
        repository: repository,
        overview: overviewFor(),
        initialUserId: 'u-1',
        onOpenOrganization:
            ({String? userId, String? departmentId, String? teamId}) async {
              calls.add(<String, String?>{
                'userId': userId,
                'departmentId': departmentId,
                'teamId': teamId,
              });
            },
      );

      final pane = find.byType(PersonnelDetailPane);
      expect(pane, findsOneWidget);
      expect(
        find.descendant(of: pane, matching: find.text('张三')),
        findsWidgets,
        reason: '按 userId 直接打开指定人员，而不是列表首位',
      );
      expect(find.text('部门与团队归属'), findsOneWidget);
      expect(find.textContaining('研发部 · 部门成员'), findsOneWidget);
      expect(find.textContaining('A 组（研发部）· 团队成员'), findsOneWidget);

      await tester.tap(
        find.byKey(const Key('personnel-affiliation-department-d1')),
      );
      await pumpFrames(tester);
      expect(calls.single['userId'], 'u-1');
      expect(calls.single['departmentId'], 'd1');
      expect(repository.listCallCount, greaterThan(1), reason: '返回后刷新列表');

      await tester.tap(find.byKey(const Key('personnel-affiliation-team-t1')));
      await pumpFrames(tester);
      expect(calls.last['teamId'], 't1');
    });

    testWidgets('空归属显示成功空结果与分配入口，不提供失败重试', (tester) async {
      final repository = FakePersonnelRepository(
        records: <Personnel>[testPersonnel(id: 'u-1', name: '张三')],
      );
      final calls = <String?>[];
      await pumpPage(
        tester,
        repository: repository,
        overview: overviewFor(includeMember: false),
        initialUserId: 'u-1',
        onOpenOrganization:
            ({String? userId, String? departmentId, String? teamId}) async {
              calls.add(userId);
            },
      );

      expect(
        find.byKey(const Key('personnel-affiliation-empty')),
        findsOneWidget,
      );
      expect(find.text('该人员暂无部门或团队归属。'), findsOneWidget);
      expect(
        find.byKey(const Key('personnel-affiliation-retry')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('personnel-affiliation-assign')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('personnel-affiliation-assign')));
      await pumpFrames(tester);
      expect(calls.single, 'u-1');
    });

    testWidgets('归属读取失败显示真实失败并可重试恢复', (tester) async {
      final repository = FakePersonnelRepository(
        records: <Personnel>[testPersonnel(id: 'u-1', name: '张三')],
      );
      final organization = FakeOrganizationRepository(
        overview: overviewFor(),
        overviewError: OrganizationFailures.backendUnavailable,
      );
      await pumpPage(
        tester,
        repository: repository,
        overview: overviewFor(),
        initialUserId: 'u-1',
        organizationOverride: OrganizationRepositoryOverride(organization),
      );

      expect(find.textContaining('组织数据暂时不可用'), findsOneWidget);
      final retry = find.byKey(const Key('personnel-affiliation-retry'));
      expect(retry, findsOneWidget);

      organization.overviewError = null;
      await tester.tap(retry);
      await pumpFrames(tester);
      expect(find.textContaining('研发部 · 部门成员'), findsOneWidget);
      expect(
        find.byKey(const Key('personnel-affiliation-retry')),
        findsNothing,
      );
    });

    testWidgets('部门团队维护入口与负责人调任', (tester) async {
      final repository = FakePersonnelRepository(
        records: <Personnel>[testPersonnel(id: 'u-1', name: '张三')],
      );
      await pumpPage(
        tester,
        repository: repository,
        overview: overviewFor(
          viewer: const OrganizationViewer(
            userId: 'u-head1',
            displayName: '老总甲',
            position: OrgPosition.departmentHead,
          ),
        ),
        initialUserId: 'u-1',
        onOpenOrganization: ({
          String? userId,
          String? departmentId,
          String? teamId,
        }) async {},
      );

      expect(
        find.byKey(const Key('personnel-affiliation-department-d1')),
        findsOneWidget,
      );
    });

    testWidgets('部门老总可把普通无归属人员指向本人部门分配入口', (tester) async {
      final repository = FakePersonnelRepository(
        records: <Personnel>[testPersonnel(id: 'u-1', name: '张三')],
      );
      await pumpPage(
        tester,
        repository: repository,
        overview: overviewFor(
          viewer: const OrganizationViewer(
            userId: 'u-head1',
            displayName: '老总甲',
            position: OrgPosition.departmentHead,
          ),
          includeMember: false,
        ),
        initialUserId: 'u-1',
        onOpenOrganization: ({
          String? userId,
          String? departmentId,
          String? teamId,
        }) async {},
      );

      expect(
        find.byKey(const Key('personnel-affiliation-empty')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('personnel-affiliation-assign')),
        findsOneWidget,
        reason: '普通员工在本人负责部门的合法分配范围',
      );
    });

    testWidgets('部门老总可维护本部门团队的普通成员', (tester) async {
      final repository = FakePersonnelRepository(
        records: <Personnel>[testPersonnel(id: 'u-1', name: '张三')],
      );
      await pumpPage(
        tester,
        repository: repository,
        viewer: headViewer,
        overview: overviewFor(
          viewer: const OrganizationViewer(
            userId: 'u-head1',
            displayName: '老总甲',
            position: OrgPosition.departmentHead,
          ),
        ),
        initialUserId: 'u-1',
        onOpenOrganization: ({
          String? userId,
          String? departmentId,
          String? teamId,
        }) async {},
      );

      expect(
        find.byKey(const Key('personnel-affiliation-department-d1')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('personnel-affiliation-team-t1')),
        findsOneWidget,
      );
    });

    testWidgets('无维护资格时只呈现归属文本，不提供部门或团队写入口', (tester) async {
      final repository = FakePersonnelRepository(
        records: <Personnel>[testPersonnel(id: 'u-1', name: '张三')],
      );
      await pumpPage(
        tester,
        repository: repository,
        viewer: headViewer,
        overview: overviewFor(
          viewer: const OrganizationViewer(
            userId: 'u-employee',
            displayName: '员工甲',
            position: OrgPosition.employee,
          ),
        ),
        initialUserId: 'u-1',
        onOpenOrganization: ({
          String? userId,
          String? departmentId,
          String? teamId,
        }) async {},
      );

      expect(find.textContaining('研发部 · 部门成员'), findsOneWidget);
      expect(find.textContaining('A 组（研发部）· 团队成员'), findsOneWidget);
      expect(
        find.byKey(const Key('personnel-affiliation-department-d1')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('personnel-affiliation-team-t1')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('personnel-affiliation-assign')),
        findsNothing,
      );
    });

    testWidgets('部门老总对其他部门的归属不提供写入口', (tester) async {
      final repository = FakePersonnelRepository(
        records: <Personnel>[testPersonnel(id: 'u-other', name: '外部己')],
      );
      await pumpPage(
        tester,
        repository: repository,
        viewer: headViewer,
        overview: overviewFixture(
          viewer: departmentHeadViewer,
          departments: const <OrgDepartment>[departmentD1, departmentD2],
        ),
        initialUserId: 'u-other',
        onOpenOrganization: ({
          String? userId,
          String? departmentId,
          String? teamId,
        }) async {},
      );

      expect(find.textContaining('市场部 · 部门成员'), findsOneWidget);
      expect(find.textContaining('C 组（市场部）· 团队成员'), findsOneWidget);
      expect(
        find.byKey(const Key('personnel-affiliation-department-d2')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('personnel-affiliation-team-t3')),
        findsNothing,
      );
    });

    testWidgets('团队长对本人负责团队显示成员维护入口', (tester) async {
      final repository = FakePersonnelRepository(
        records: <Personnel>[testPersonnel(id: 'u-1', name: '张三')],
      );
      await pumpPage(
        tester,
        repository: repository,
        overview: overviewFor(
          viewer: const OrganizationViewer(
            userId: 'u-lead1',
            displayName: '队长乙',
            position: OrgPosition.teamLeader,
          ),
        ),
        initialUserId: 'u-1',
        onOpenOrganization: ({
          String? userId,
          String? departmentId,
          String? teamId,
        }) async {},
      );

      expect(
        find.byKey(const Key('personnel-affiliation-team-t1')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('personnel-affiliation-department-d1')),
        findsNothing,
      );
    });

    testWidgets('管理员/创始人目标不提供部门或团队维护入口', (tester) async {
      final repository = FakePersonnelRepository(
        records: <Personnel>[testPersonnel(id: 'u-1', name: '张三')],
      );
      await pumpPage(
        tester,
        repository: repository,
        overview: overviewFor(memberPosition: OrgPosition.admin),
        initialUserId: 'u-1',
        onOpenOrganization: ({
          String? userId,
          String? departmentId,
          String? teamId,
        }) async {},
      );

      expect(find.textContaining('研发部 · 部门成员'), findsOneWidget);
      expect(
        find.byKey(const Key('personnel-affiliation-department-d1')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('personnel-affiliation-team-t1')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('personnel-affiliation-assign')),
        findsNothing,
      );
    });

    testWidgets('角色只读人员页不按旧角色阻止合法组织调任', (tester) async {
      final repository = FakePersonnelRepository(
        records: <Personnel>[testPersonnel(id: 'u-1', name: '张三')],
      );
      await pumpPage(
        tester,
        repository: repository,
        overview: overviewFor(memberPosition: OrgPosition.departmentHead),
        initialUserId: 'u-1',
        onOpenOrganization: ({
          String? userId,
          String? departmentId,
          String? teamId,
        }) async {},
      );

      expect(
        find.byKey(const Key('personnel-affiliation-department-d1')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('personnel-affiliation-team-t1')),
        findsOneWidget,
      );
    });
  });

  const List<int> validPdfBytes = <int>[
    0x25,
    0x50,
    0x44,
    0x46,
    0x2d,
    0x31,
    0x2e,
    0x37,
  ];

  FakeEmployeeContractRepository contractRepositoryFixture() =>
      FakeEmployeeContractRepository(
          receipts: <String, EmployeeContractUploadReceipt>{
            'contract.pdf': EmployeeContractUploadReceipt(
              receipt: 'receipt-1',
              fileName: 'contract.pdf',
              size: validPdfBytes.length,
              expiresAt: DateTime.now().add(const Duration(hours: 1)),
            ),
          },
        )
        ..recognition = EmployeeContractRecognition(
          startsOn: DateTime(2026, 1, 1),
          endsOn: DateTime(2026, 12, 31),
          salary: '8000.00',
        );

  Future<EmployeeContractFilePick?> pickContractPdf() async =>
      const EmployeeContractFilePick(
        fileName: 'contract.pdf',
        bytes: validPdfBytes,
      );

  group('新增后继续分配', () {
    testWidgets('新增人员继续分配上下文', (tester) async {
      final repository = FakePersonnelRepository();
      final calls = <String?>[];
      await pumpPage(
        tester,
        repository: repository,
        overview: overviewFor(includeMember: false),
        contractRepository: contractRepositoryFixture(),
        contractFilePicker: pickContractPdf,
        viewportSize: const Size(1400, 1400),
        onOpenOrganization:
            ({String? userId, String? departmentId, String? teamId}) async {
              calls.add(userId);
            },
      );

      await tester.tap(find.widgetWithText(PaperButton, '新建人员').first);
      await pumpFrames(tester);
      await tester.enterText(
        find.byKey(const Key('personnel-form-username')),
        'wang-wu',
      );
      await tester.enterText(
        find.byKey(const Key('personnel-form-name')),
        '王五',
      );
      await tester.enterText(
        find.byKey(const Key('personnel-form-idcard')),
        '110101199001011237',
      );
      expect(find.byType(PaperDropdownField<PositionName>), findsNothing);
      final contractPicker = find.byKey(
        const Key('personnel-form-contract-select-file'),
      );
      await tester.tap(contractPicker);
      await pumpFrames(tester);
      await tester.tap(find.widgetWithText(PaperButton, '创建人员'));
      await pumpFrames(tester, frames: 40);

      expect(find.textContaining('生成初始密码'), findsOneWidget);
      expect(find.text('人员已创建'), findsOneWidget);
      await tester.tap(find.widgetWithText(PaperButton, '我已交付，关闭'));
      await pumpFrames(tester);

      expect(find.text('继续分配部门与团队？'), findsOneWidget);
      await tester.tap(find.byKey(const Key('personnel-assignment-continue')));
      await pumpFrames(tester);

      expect(calls.single, 'u-new-1');
      expect(repository.createCallCount, 1);
    });

    testWidgets('选择稍后分配不影响人员创建结果', (tester) async {
      final repository = FakePersonnelRepository();
      await pumpPage(
        tester,
        repository: repository,
        overview: overviewFor(includeMember: false),
        contractRepository: contractRepositoryFixture(),
        contractFilePicker: pickContractPdf,
        viewportSize: const Size(1400, 1400),
        onOpenOrganization: ({
          String? userId,
          String? departmentId,
          String? teamId,
        }) async {},
      );

      await tester.tap(find.widgetWithText(PaperButton, '新建人员').first);
      await pumpFrames(tester);
      await tester.enterText(
        find.byKey(const Key('personnel-form-username')),
        'zhao-liu',
      );
      await tester.enterText(
        find.byKey(const Key('personnel-form-name')),
        '赵六',
      );
      await tester.enterText(
        find.byKey(const Key('personnel-form-idcard')),
        '110101199001011237',
      );
      expect(find.byType(PaperDropdownField<PositionName>), findsNothing);
      final contractPicker = find.byKey(
        const Key('personnel-form-contract-select-file'),
      );
      await tester.tap(contractPicker);
      await pumpFrames(tester);
      await tester.tap(find.widgetWithText(PaperButton, '创建人员'));
      await pumpFrames(tester, frames: 40);
      await tester.tap(find.widgetWithText(PaperButton, '我已交付，关闭'));
      await pumpFrames(tester);
      await tester.tap(find.byKey(const Key('personnel-assignment-later')));
      await pumpFrames(tester);

      expect(repository.records.map((person) => person.name), contains('赵六'));
      expect(find.text('继续分配部门与团队？'), findsNothing);
    });
  });
}

class OrganizationRepositoryOverride {
  OrganizationRepositoryOverride(this.repository);

  final FakeOrganizationRepository repository;
}
