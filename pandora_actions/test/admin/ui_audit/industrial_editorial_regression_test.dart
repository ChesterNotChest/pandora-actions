import 'dart:async';

import 'package:flutter/services.dart';
import 'package:pandora_actions/admin/features/audit/audit_models.dart';
import 'package:pandora_actions/admin/features/audit/widgets/audit_stats_panel.dart';
import 'package:pandora_actions/admin/features/audit/widgets/audit_filter_bar.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import '../goal/fake_goal_repository.dart';

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/audit/audit_stats_models.dart';
import 'package:pandora_actions/admin/pages/admin_audit_page.dart';
import 'package:pandora_actions/admin/pages/admin_goal_archive_page.dart';
import 'package:pandora_actions/admin/pages/admin_goal_page.dart';
import 'package:pandora_actions/admin/features/customer_import/customer_import_page.dart';
import 'package:pandora_actions/admin/pages/admin_organization_page.dart';
import 'package:pandora_actions/admin/pages/admin_personnel_page.dart';
import 'package:pandora_actions/admin/shell/admin_routes.dart';

import '../audit/audit_test_support.dart'
    show
        FakeAdminAuditRepository,
        auditBusinessTime,
        auditClock,
        auditPageOf,
        auditZeroStats,
        auditStatsWith,
        passwordResetEntry,
        membershipEntry,
        tagRelationEntry,
        commentEntry,
        truncatedEntry,
        taskUpdateEntry,
        failedCreateEntry;
import '../goal_archive/goal_archive_test_doubles.dart';
import '../organization/organization_test_support.dart';
import 'web_final_audit_fixtures.dart';
import 'web_ui_audit_support.dart';

import 'package:pandora_actions/admin/pages/admin_task_history_page.dart';
import 'package:pandora_actions/admin/features/personnel/employee_contract_models.dart';
import 'package:pandora_actions/admin/features/customer_import/customer_import.dart';
import 'package:pandora_actions/admin/features/home/widgets/metric_card.dart';
import 'package:pandora_actions/admin/features/goal/widgets/goal_column_frame.dart';
import 'package:pandora_actions/admin/shell/admin_nav_rail.dart';
import 'package:pandora_actions/core/auth/login/shared_login_page.dart';
import 'package:pandora_actions/core/runtime/client_endpoint.dart';

import '../../core/auth/fakes.dart';
import '../customers/import_test_support.dart';
import '../personnel/support/fake_employee_contract_repository.dart';
import '../personnel/support/fake_personnel_repository.dart';

import 'package:pandora_actions/admin/features/personnel/contract_file_pick.dart';

import 'task_history_preview_test.dart' show PreviewHistory;

const screens = [
  '00-login',
  '01-goals',
  '02-customer-import',
  '03-personnel',
  '03b-personnel-contract',
  '04-organization',
  '04b-org-archive',
  '05-goal-archive',
  '06-audit',
  '07-task-history',
];
const desktop = Size(1600, 1000);

class _PreviewGateway implements CustomerImportGateway {
  @override
  Future<Map<String, dynamic>> previewCustomerImport(
    List<Map<String, Object?>> rows,
  ) async => {
    'rows': [
      for (final row in rows)
        if ((row['row'] as int) % 4 == 1)
          {
            ...previewProjection(row['row'] as int),
            'matchedCustomerId': row['row'],
          }
        else
          {'row': row['row'], 'status': 'CREATE', 'errors': <String, String>{}},
    ],
  };
  @override
  Future<Map<String, dynamic>> commitCustomerImport(
    List<Map<String, Object?>> rows,
  ) async => throw StateError('截图不提交导入');
}

Future<void> render(
  WidgetTester tester,
  int index, {
  Size size = desktop,
  Brightness brightness = Brightness.light,
  double scale = 1,
  String? capture,
}) async {
  await tester.pumpWidget(const SizedBox.shrink());
  final contract = contractFixture(
    contractId: 7,
    userId: 1001,
    contractNo: 'HT-007',
    endsOn: DateTime(2026, 6, 13),
  );
  final (location, page) = switch (index) {
    0 => (
      AdminRoutes.login,
      SharedLoginPage(
        variant: LoginVariant.admin,
        sessionController: fakeRuntimeHandle(endpoint: ClientEndpoint.admin)
            .session,
      ),
    ),
    1 => (AdminRoutes.goals, AdminGoalPage(repository: auditGoalRepository())),
    2 => (
      AdminRoutes.customerImport,
      CustomerImportPage(
        metrics: auditHomeRepository(),
        gateway: _PreviewGateway(),
        pickFile: () async => importFixture(),
        parseFile: (_) async => [
          for (int n = 1; n <= 18; n++)
            CustomerImportRow(
              number: n + 3,
              source: [
                '客户 $n',
                '2028-01-01',
                '30',
                '8',
                '2',
                '2026-10-01 08:30:00',
              ],
              membershipExpiresOn: DateTime.utc(2028),
              sourceOrderAt: 1790814600000,
              errors: const {},
            ),
        ],
      ),
    ),
    3 || 4 => (
      AdminRoutes.personnel,
      AdminPersonnelPage(
        repository: FakePersonnelRepository(
          records: [
            for (final person in auditPersonnelRepository().records)
              person.copyWith(id: person.id.replaceFirst('u-', '')),
          ],
        ),
        contractFilePicker: () async => const EmployeeContractFilePick(
          fileName: 'contract.pdf',
          bytes: [0x25, 0x50, 0x44, 0x46, 0x2d, 0x31],
        ),
        viewer: auditAdminViewer,
        contractRepository: FakeEmployeeContractRepository(
          receipts: {
            'contract.pdf': EmployeeContractUploadReceipt(
              receipt: 'receipt-1',
              fileName: 'contract.pdf',
              size: 6,
              expiresAt: DateTime.now().add(const Duration(days: 7)),
            ),
          },
          reminders: EmployeeContractReminderPage(
            asOfDate: DateTime(2026, 6, 1),
            items: const [
              EmployeeContractReminder(
                userId: 1001,
                contractId: 7,
                daysRemaining: 12,
              ),
              EmployeeContractReminder(
                userId: 1002,
                contractId: 8,
                daysRemaining: null,
                kind: EmployeeContractReminderKind.expired,
              ),
              EmployeeContractReminder(
                userId: 1003,
                contractId: null,
                daysRemaining: null,
                kind: EmployeeContractReminderKind.noContract,
              ),
              EmployeeContractReminder(
                userId: 1005,
                contractId: null,
                daysRemaining: null,
                kind: EmployeeContractReminderKind.noValidContract,
              ),
            ],
          ),
          pages: {
            0: pageFixture(items: [contract], page: 0, defaultContractId: 7),
          },
          contracts: {7: contract},
        ),
      ),
    ),
    5 || 6 => (
      AdminRoutes.organization,
      AdminOrganizationPage(
        repository: index == 6
            ? BoardArchiveRepository()
            : FakeOrganizationRepository(overview: auditOrganizationOverview()),
      ),
    ),
    7 => (
      AdminRoutes.goalArchive,
      AdminGoalArchivePage(
        repository: ScriptedGoalArchiveRepository([
          readPage(
            auditArchivedGoals(),
            hasMore: false,
            total: auditArchivedGoals().length,
          ),
        ]),
        onBack: () {},
      ),
    ),
    8 => (
      AdminRoutes.audit,
      AdminAuditPage(
        repository: FakeAdminAuditRepository(
          handler: (q) async {
            final items = [
              taskUpdateEntry(),
              failedCreateEntry(),
              passwordResetEntry(),
              membershipEntry(),
              tagRelationEntry(),
              commentEntry(),
              truncatedEntry(),
            ];
            return auditPageOf(
              items.skip(q.page * q.size).take(q.size).toList(),
              page: q.page,
              size: q.size,
              total: items.length,
              last: (q.page + 1) * q.size >= items.length,
            );
          },
          statsHandler: () async => auditStatsWith({
            for (final day in auditZeroStats().days)
              if (!day.future && day.date.weekday < 6)
                AuditStats.dateKey(day.date): (
                  success: (day.date.day * day.date.month) % 10,
                  failed: day.date.day % 11 == 0 ? 1 : 0,
                ),
          }),
        ),
        clock: auditClock,
        businessTime: auditBusinessTime,
      ),
    ),
    _ => (
      AdminRoutes.taskHistory,
      AdminTaskHistoryPage(repository: PreviewHistory()),
    ),
  };
  await pumpAuditPage(
    tester,
    viewport: size,
    location: location,
    page: page,
    adminDensity: true,
    standalone: index == 0,
    brightness: brightness,
    textScale: scale,
  );
  Future<void> tap(String label) async {
    final item = find.text(label).first;
    await tester.ensureVisible(item);
    await tester.pumpAndSettle();
    await tester.tap(item);
    await tester.pumpAndSettle();
  }

  switch (index) {
    case 0:
      expect(find.byKey(LoginKeys.submitButton), findsOneWidget);
    case 2:
      expect(find.byType(MetricCard), findsNWidgets(4));
      await tap('选择 Excel');
      await tap('预览');
      expect(find.textContaining('预览：新建'), findsOneWidget);
      expect(find.text('确认导入'), findsOneWidget);
    case 4:
      if (find.text('管理合同').evaluate().isEmpty) {
        await tester.tap(find.byKey(const Key('personnel-row-1001')));
        await tester.pumpAndSettle();
      }
      await tap('管理合同');
      expect(find.textContaining('合同管理 ·'), findsOneWidget);
    case 6:
      await tap('部门归档');
      await tap('旧研发部');
      await tap('历史任务');
      expect(find.text('历史正文'), findsOneWidget);
      expect(find.text('历史记录'), findsOneWidget);
      expect(find.text('恢复到此版本'), findsNothing);
    case 8:
      final toggle = find.byKey(const Key('audit-detail-toggle-6'));
      if (toggle.hitTestable().evaluate().isEmpty) {
        await tester.ensureVisible(toggle);
      }
      await tester.pumpAndSettle();
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(find.text('操作详情'), findsOneWidget);
      expect(find.byType(Dialog), findsNothing);
      expect(find.text('状态 · '), findsNWidgets(2));
    case 9:
      await tap('完成客户服务平台首页优化');
      await tap('V2 · 林雨');
      expect(find.text('恢复到此版本'), findsOneWidget);
  }
  if (index != 0) {
    expect(find.byType(AdminNavRail), findsOneWidget);
    expect(find.text('首页'), findsNothing);
    expect(find.text('Pandora'), findsOneWidget);
  }
  if (index == 1 && size.width == 1600 && scale == 1) {
    final frames = find.byType(GoalColumnFrame);
    expect(frames, findsNWidgets(2));
    expect(
      tester.getSize(frames.first).height,
      tester.getSize(frames.last).height,
    );
  }
  expect(
    drainLayoutExceptions(tester),
    isEmpty,
    reason: '${screens[index]} $size $scale $brightness',
  );
  if (capture != null) {
    await captureAuditPng(
      tester,
      capture,
      directory: Directory('../.cache/review136')..createSync(recursive: true),
    );
  }
}

Future<void> press(WidgetTester tester, Finder target) async {
  if (target.hitTestable().evaluate().isEmpty) {
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
  }
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  group('desktop', () {
    testWidgets('目标与归档', (tester) async {
      await render(tester, 1);
      final repo =
          tester.widget<AdminGoalPage>(find.byType(AdminGoalPage)).repository
              as FakeAdminGoalRepository;
      Finder config(String id) => find.byKey(Key('goal-config-row-$id'));
      await press(tester, find.byKey(const Key('goal-config-remove-g-3')));
      expect(config('g-3'), findsNothing);
      expect(find.byKey(const Key('goal-pool-row-g-3')), findsOneWidget);
      await press(tester, find.text('撤销修改'));
      expect(config('g-3'), findsOneWidget);
      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(const Key('goal-config-handle-g-3'))),
      );
      await tester.pump(const Duration(milliseconds: 40));
      for (int i = 0; i < 7; i++) {
        await gesture.moveBy(const Offset(0, -20));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await gesture.up();
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(config('g-3')).dy,
        lessThan(tester.getTopLeft(config('g-long-2')).dy),
      );
      await press(tester, find.text('保存配置'));
      expect(
        repo.lastSavedConfigIds.indexOf('g-3'),
        lessThan(repo.lastSavedConfigIds.indexOf('g-long-2')),
      );
      await press(tester, find.byKey(const Key('goal-pool-add-g-7')));
      expect(find.text('有未保存的修改'), findsOneWidget);
      await render(tester, 7);
      expect(find.byTooltip('返回目标管理'), findsOneWidget);
      for (final action in ['编辑', '删除', '恢复', '新建目标']) {
        expect(find.text(action), findsNothing);
      }
    });
    for (final brightness in Brightness.values) {
      testWidgets('操作统计独立卡在加载、失败和重试成功时保留圆角 $brightness', (tester) async {
        final pending = Completer<AuditStats>();
        final repo = FakeAdminAuditRepository(
          statsHandler: () => pending.future,
        );
        await pumpAuditPage(
          tester,
          viewport: desktop,
          location: AdminRoutes.audit,
          page: AdminAuditPage(
            repository: repo,
            clock: auditClock,
            businessTime: auditBusinessTime,
          ),
          adminDensity: true,
          brightness: brightness,
        );

        void checkCard() {
          final card = find.descendant(
            of: find.byType(AuditStatsPanel),
            matching: find.byType(PaperCard),
          );
          final frame = tester.widget<AnimatedContainer>(
            find
                .descendant(of: card, matching: find.byType(AnimatedContainer))
                .first,
          );
          final box = frame.decoration! as BoxDecoration;
          expect(box.borderRadius, AppRadius.cardBorder);
          expect(box.border, isNotNull);
          expect(
            (frame.foregroundDecoration as BoxDecoration?)?.border,
            isNull,
          );
        }

        expect(find.byKey(AuditStatsPanel.skeletonKey), findsOneWidget);
        checkCard();
        pending.completeError(const AuditFailure(AuditFailureKind.server));
        await tester.pumpAndSettle();
        expect(find.byKey(AuditStatsPanel.errorKey), findsOneWidget);
        checkCard();
        repo.statsHandler = () async => auditZeroStats();
        await press(tester, find.byKey(AuditStatsPanel.retryKey));
        expect(find.byType(AuditResultWall), findsOneWidget);
        checkCard();
      });
    }
    testWidgets('系统日志及任务历史 · 汇总卡扩大并对齐', (tester) async {
      await render(tester, 8);
      for (final key in [
        AuditFilterBar.startDateKey,
        AuditFilterBar.endDateKey,
        AuditFilterBar.keywordKey,
        AuditFilterBar.actionKey,
        AuditFilterBar.targetTypeKey,
        AuditFilterBar.resultKey,
        AuditFilterBar.pageSizeKey,
      ]) {
        expect(find.byKey(key), findsOneWidget);
      }
      final summary = find.byKey(AuditStatsPanel.summaryKey);
      final size = tester.getSize(summary);
      expect(size.width, 312);
      expect(size.height, greaterThanOrEqualTo(208));
      expect(
        tester.getTopLeft(summary).dy,
        closeTo(tester.getTopLeft(find.text('操作统计')).dy, 2),
      );
      final stats = tester
          .widget<AuditStatsSummary>(find.byType(AuditStatsSummary))
          .stats;
      expect(stats.days, hasLength(52 * 7));
      expect(stats.total, stats.succeeded + stats.failed);
      final repo =
          tester.widget<AdminAuditPage>(find.byType(AdminAuditPage)).repository
              as FakeAdminAuditRepository;
      await press(tester, find.byKey(AuditFilterBar.applyKey));
      expect(repo.statsCalls, 1);
      await render(tester, 9);
      final widths = [
        '任务',
        '版本时间线',
        '版本详情',
      ].map((name) => tester.getSize(find.text(name).first).width);
      expect(widths.toSet(), hasLength(1));
      expect(find.text('恢复到此版本'), findsOneWidget);
    });
    testWidgets('展开日志', (tester) async {
      String? copied;
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = call.arguments['text'] as String;
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      await render(tester, 8);
      final panel = find.byKey(const Key('audit-detail-panel-6'));
      expect(
        tester.getTopLeft(panel).dx,
        greaterThan(
          tester.getTopRight(find.byKey(const Key('audit-row-6'))).dx,
        ),
      );
      await press(tester, find.byKey(const Key('audit-copy-6')));
      expect(copied, contains('PENDING_REVIEW'));
      for (final forbidden in ['requestBody', 'password', 'token', '状态 · ']) {
        expect(copied, isNot(contains(forbidden)));
      }
      await press(tester, find.byKey(const Key('audit-detail-toggle-5')));
      expect(panel, findsNothing);
      expect(find.text('提交内容未通过校验'), findsOneWidget);
      await press(tester, find.byTooltip('关闭详情'));
      expect(find.text('操作详情'), findsNothing);
      await render(tester, 8, size: const Size(960, 720), scale: 1.5);
      final repo =
          tester.widget<AdminAuditPage>(find.byType(AdminAuditPage)).repository
              as FakeAdminAuditRepository;
      await press(tester, find.byTooltip('关闭详情'));
      await tester.enterText(find.byKey(AuditFilterBar.keywordKey), '管理员');
      await tester.pumpAndSettle();
      await tester.drag(find.byType(AuditFilterBar), const Offset(-950, 0));
      await tester.pumpAndSettle();
      await press(tester, find.byKey(AuditFilterBar.applyKey));
      await press(tester, find.byKey(AdminAuditPage.nextPageKey));
      final query = repo.lastQuery;
      expect(query.page, 1);
      expect(query.filters.keyword, '管理员');
      final toggle = find.byKey(const Key('audit-detail-toggle-1'));
      final onPage = find
          .byWidgetPredicate(
            (w) => w.key.toString().contains('audit-detail-toggle-'),
          )
          .first;
      final action = toggle.evaluate().isEmpty ? onPage : toggle;
      await press(tester, action);
      expect(find.text('操作详情'), findsOneWidget);
      expect(find.byType(Dialog), findsNothing);
      await press(tester, find.byTooltip('关闭详情'));
      expect(repo.lastQuery, same(query));
      expect(repo.statsCalls, 1);
      expect(action.hitTestable(), findsOneWidget);
    });
    testWidgets('浏览管理端 · 参考桌面尺寸', (tester) async {
      for (final i in [1, 2, 3, 5, 7, 8, 9]) {
        await render(tester, i);
        expect(find.byType(AdminNavTile), findsNWidgets(6));
        expect(tester.getSize(find.byType(AdminNavRail)).width, 232);
        expect(find.textContaining('管理后台 /'), findsWidgets);
        if (i == 7) expect(find.textContaining('目标管理 / 已归档目标'), findsOneWidget);
      }
    });
    testWidgets('登录与客户导入', (tester) async {
      await render(tester, 0);
      expect(
        tester.getTopRight(find.byKey(LoginKeys.brandWhitespace)).dx,
        lessThanOrEqualTo(
          tester.getTopLeft(find.byKey(LoginKeys.passwordField)).dx,
        ),
      );
      await press(tester, find.byTooltip('显示密码'));
      expect(find.byTooltip('隐藏密码'), findsOneWidget);
      await render(tester, 2);
      expect(
        tester.getBottomLeft(find.byType(MetricCard).first).dy,
        lessThan(tester.getTopLeft(find.text('客户名称')).dy),
      );
      expect(find.textContaining('将更新'), findsWidgets);
      expect(
        tester
            .widget<PaperButton>(find.widgetWithText(PaperButton, '确认导入'))
            .onPressed,
        isNotNull,
      );
    });
    testWidgets('人员及合同', (tester) async {
      await render(tester, 3);
      final page = tester.widget<AdminPersonnelPage>(
        find.byType(AdminPersonnelPage),
      );
      final repo = page.repository as FakePersonnelRepository;
      void statuses() {
        for (final text in ['合同状态', '合同将在12天后到期', '合同已到期', '无合同', '无有效合同']) {
          expect(find.text(text), findsOneWidget, reason: text);
        }
        expect(
          find.descendant(
            of: find.byKey(const Key('personnel-row-1004')),
            matching: find.textContaining('合同'),
          ),
          findsNothing,
        );
      }

      statuses();
      expect(
        tester.getTopRight(find.byKey(const Key('personnel-row-1001'))).dx,
        lessThan(tester.getTopLeft(find.text('管理合同')).dx),
      );
      await press(tester, find.text('管理合同'));
      statuses();
      await press(tester, find.text('返回资料'));
      statuses();
      await press(tester, find.byKey(const Key('personnel-sort-realName')));
      expect(repo.listQueries.last.sortBy, isNotNull);
      await tester.enterText(find.byKey(const Key('personnel-search')), '上官');
      await press(tester, find.byTooltip('搜索'));
      expect(repo.listQueries.last.keyword, '上官');
      await press(tester, find.byTooltip('筛选状态'));
      await press(tester, find.text('在职').last);
      await press(tester, find.text('应用'));
      expect(repo.listQueries.last.statuses, hasLength(1));
      expect(find.byKey(const Key('personnel-row-1003')), findsOneWidget);
      await pumpAuditPage(
        tester,
        viewport: desktop,
        location: AdminRoutes.personnel,
        page: AdminPersonnelPage(repository: auditPersonnelRepository()),
        adminDensity: true,
      );
      expect(find.text('合同状态'), findsNothing);
      expect(find.text('管理合同'), findsNothing);
    });
    testWidgets('授权人员编辑离职与重置密码', (tester) async {
      await render(tester, 3);
      final repo =
          tester
                  .widget<AdminPersonnelPage>(find.byType(AdminPersonnelPage))
                  .repository
              as FakePersonnelRepository;
      await press(tester, find.text('编辑资料'));
      await tester.enterText(
        find.byKey(const Key('personnel-inline-name')),
        '诸葛云帆',
      );
      await tester.enterText(
        find.byKey(const Key('personnel-inline-phone')),
        '13800138000',
      );
      await press(tester, find.text('保存'));
      expect(repo.lastUpdateUserId, '1001');
      expect(repo.lastUpdateDraft!.name, '诸葛云帆');
      await press(tester, find.text('重置密码'));
      await press(tester, find.widgetWithText(PaperButton, '重置密码').last);
      expect(repo.lastResetUserId, '1001');
      await press(tester, find.text('我已交付，关闭'));
      await press(tester, find.text('离职'));
      await press(tester, find.text('标记为已离职'));
      expect(repo.lastDisabledUserId, '1001');
      expect(find.text('已标记为已离职，记录保留。'), findsOneWidget);
    });
    testWidgets('合同历史与附件操作', (tester) async {
      await render(tester, 4);
      final repo =
          tester
                  .widget<AdminPersonnelPage>(find.byType(AdminPersonnelPage))
                  .contractRepository
              as FakeEmployeeContractRepository;
      await press(tester, find.byKey(const Key('employee-contract-history-7')));
      expect(find.textContaining('HT-007'), findsWidgets);
      expect(repo.uploadCallCount, 0);
      await press(tester, find.byKey(const Key('employee-contract-create')));
      await press(tester, find.text('选择 PDF'));
      expect(repo.uploadCallCount, 1);
      expect(find.textContaining('contract.pdf'), findsWidgets);
    });
    testWidgets('组织及部门归档 · 组织各分区可辨识 · 部门归档只读历史', (tester) async {
      await render(tester, 5);
      expect(
        tester.getTopLeft(find.text('用户池')).dx,
        greaterThan(tester.getTopLeft(find.text('组织架构').last).dx),
      );
      expect(find.text('负责人'), findsWidgets);
      expect(find.text('团队成员'), findsWidgets);
      await render(tester, 6);
      expect(find.text('历史正文'), findsOneWidget);
      for (final action in ['编辑', '恢复到此版本', '任命', '拖入']) {
        expect(
          find.descendant(of: find.byType(Dialog), matching: find.text(action)),
          findsNothing,
        );
      }
    });
    testWidgets('组织拖动及任命权限', (tester) async {
      final r = BoardPlacementRepository();
      await pumpAuditPage(
        tester,
        viewport: const Size(1600, 1800),
        location: AdminRoutes.organization,
        page: AdminOrganizationPage(repository: r),
        adminDensity: true,
      );
      Future<void> move(String key) async {
        final target = find.byKey(Key(key));
        final source = find.text(personNoDepartment.name).hitTestable().first;
        await tester.dragFrom(
          tester.getCenter(source),
          tester.getCenter(target) - tester.getCenter(source),
        );
        await tester.pumpAndSettle();
      }

      await tester.enterText(
        find.byKey(const Key('org.search.pool')),
        personNoDepartment.name,
      );
      await tester.pumpAndSettle();
      expect(find.text(personNoDepartment.name), findsWidgets);
      await tester.enterText(find.byKey(const Key('org.search.pool')), '');
      await tester.pumpAndSettle();
      final toggle = find.byKey(const Key('org.toggle.department.d1'));
      await press(tester, toggle);
      expect(
        find.byKey(const Key('org.drop.departmentLeader.d1')),
        findsNothing,
      );
      await press(tester, toggle);
      await move('org.drop.departmentLeader.d1');
      expect(
        r.overview!.snapshot.departmentOf('d1')!.leader?.id,
        personNoDepartment.id,
      );
      await move('org.drop.pool.pool');
      expect(r.overview!.snapshot.departmentOf('d1')!.leader, isNull);
      expect(r.moves, hasLength(2));
      expect(r.loadCount, 3);
      final before = r.overview;
      r.mutationError = AppFailure.forbidden(message: '人员已变动');
      await move('org.drop.departmentLeader.d1');
      expect(r.overview, same(before));
    });
  });
  for (int i = 0; i < screens.length; i++) {
    testWidgets(
      '十画面截图 ${screens[i]}',
      (tester) => render(tester, i, capture: screens[i]),
    );
  }
  for (final size in [
    desktop,
    const Size(1600, 900),
    const Size(1366, 768),
    const Size(1284, 800),
    const Size(1024, 768),
    const Size(960, 720),
    const Size(800, 600),
  ]) {
    for (final brightness in Brightness.values) {
      for (final scale in [1.0, 1.3, 1.5, if (size.width == 800) 2.0]) {
        testWidgets('主题或可用空间变化 $size $brightness $scale', (tester) async {
          for (int i = 0; i < screens.length; i++) {
            final save =
                (size == desktop &&
                    brightness == Brightness.dark &&
                    scale == 1) ||
                (size.width == 800 &&
                    scale == 2 &&
                    brightness == Brightness.light);
            await render(
              tester,
              i,
              size: size,
              brightness: brightness,
              scale: scale,
              capture: save ? '${screens[i]}-${brightness.name}-$scale' : null,
            );
          }
        });
      }
    }
  }
}
