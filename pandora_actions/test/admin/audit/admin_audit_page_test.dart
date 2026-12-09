import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/admin_app.dart';
import 'package:pandora_actions/admin/features/audit/audit_models.dart';
import 'package:pandora_actions/admin/features/audit/audit_texts.dart';
import 'package:pandora_actions/admin/features/audit/widgets/audit_filter_bar.dart';
import 'package:pandora_actions/admin/features/goal/goal_repository.dart';
import 'package:pandora_actions/admin/features/goal_archive/goal_archive_repository.dart';
import 'package:pandora_actions/admin/features/home/admin_home_repository.dart';
import 'package:pandora_actions/admin/features/organization/organization_repository.dart';
import 'package:pandora_actions/admin/features/personnel/personnel_repository.dart';
import 'package:pandora_actions/admin/pages/admin_audit_page.dart';
import 'package:pandora_actions/admin/shell/admin_page_bindings.dart';
import 'package:pandora_actions/admin/shell/admin_page_dependencies.dart';
import 'package:pandora_actions/admin/shell/admin_routes.dart';
import 'package:pandora_actions/admin/shell/admin_session.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import '../shell/support/admin_shell_test_support.dart';
import 'audit_test_support.dart';

Future<void> _pumpProductionAuditRoute(
  WidgetTester tester,
  FakeAdminAuditRepository repository, {
  AdminPosition position = AdminPosition.administrator,
}) async {
  tester.view.physicalSize = const Size(1280, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final AdminPageDependencies dependencies = AdminPageDependencies(
    home: const UnconnectedAdminHomeRepository(),
    organization: const UnconnectedOrganizationRepository(),
    personnel: const UnavailableAdminPersonnelRepository(),
    goals: const UnavailableAdminGoalRepository(),
    goalArchive: const UnavailableGoalArchiveRepository(),
    audit: repository,
  );
  await tester.pumpWidget(
    AdminApp(
      session: admittedSession(position: position),
      dependencies: dependencies,
      bindings: AdminPageBindings.production,
      initialLocation: AdminRoutes.audit,
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('migrationActorSnapshotHasNoPersonnelActions', (
    WidgetTester tester,
  ) async {
    final repository = FakeAdminAuditRepository(
      handler: (_) async => auditPageOf([
        AuditEntry(
          id: '900',
          occurredAt: DateTime.utc(2026, 11, 21),
          actorUserId: '0',
          actorName: '数据迁移',
          actorPosition: 'SYSTEM',
          actionCode: 'LEGACY_AFFILIATION_EXPORT',
          targetTypeCode: 'DEPARTMENT',
          targetId: '1',
        ),
      ]),
    );
    await pumpAuditPage(tester, repository: repository);

    // 迁移操作者按「姓名（系统）」显示中文职位，不暴露 SYSTEM 内部码。
    expect(find.text('数据迁移（系统）'), findsWidgets);
    expect(find.text('编辑人员'), findsNothing);
    expect(find.text('分配部门'), findsNothing);
  });

  setUpAll(() async {
    await loadAuditNotoFont();
  });

  testWidgets('adminRouteShowsSystemLogListNotRuntimeFacts', (
    WidgetTester tester,
  ) async {
    final FakeAdminAuditRepository repository = FakeAdminAuditRepository(
      handler: (AuditQuery query) => Future<AuditPage>.value(
        auditPageOf(<AuditEntry>[passwordResetEntry()]),
      ),
    );
    await _pumpProductionAuditRoute(tester, repository);

    expect(find.text('系统日志'), findsWidgets);
    expect(find.text(AuditTexts.startDateLabel), findsOneWidget);
    expect(find.text(AuditTexts.endDateLabel), findsOneWidget);
    expect(find.text(AuditTexts.actorLabel), findsOneWidget);
    expect(find.byKey(AuditFilterBar.actionKey), findsOneWidget);
    expect(find.byKey(AuditFilterBar.targetTypeKey), findsOneWidget);
    expect(find.text('管理员甲（管理员）'), findsOneWidget);
    expect(find.text('重置人员密码'), findsOneWidget);
    expect(find.text('目标：人员'), findsOneWidget);
    expect(find.textContaining('#42'), findsNothing, reason: '目标不得展示数据库标识');

    // 不复制 /system 的运行环境读数。
    for (final String forbidden in <String>[
      '运行平台',
      '构建模式',
      '渲染器',
      'CanvasKit',
      'debug',
    ]) {
      expect(
        find.textContaining(forbidden),
        findsNothing,
        reason: '系统日志页不应出现运行环境信息：$forbidden',
      );
    }
  });

  testWidgets('nonAdminDeepLinkStillRendersServerDenied', (
    WidgetTester tester,
  ) async {
    final FakeAdminAuditRepository repository = FakeAdminAuditRepository(
      handler: (AuditQuery query) async {
        throw const AuditFailure(AuditFailureKind.forbidden);
      },
    );
    await _pumpProductionAuditRoute(
      tester,
      repository,
      position: AdminPosition.founder,
    );

    // 创始人不是管理员：导航不出现入口，但直接访问仍由服务端拒绝。
    expect(find.byKey(const ValueKey<String>('admin-nav-audit')), findsNothing);
    expect(find.text(AuditTexts.deniedTitle), findsOneWidget);
    expect(find.text(AuditTexts.deniedMessage), findsOneWidget);
    expect(find.byKey(AdminAuditPage.returnHomeKey), findsOneWidget);
  });

  testWidgets('forbiddenClearsRowsTotalAndLoading', (
    WidgetTester tester,
  ) async {
    int backCount = 0;
    bool forbidden = false;
    final FakeAdminAuditRepository repository = FakeAdminAuditRepository(
      handler: (AuditQuery query) {
        if (forbidden) {
          throw const AuditFailure(AuditFailureKind.forbidden);
        }
        return Future<AuditPage>.value(
          auditPageOf(<AuditEntry>[passwordResetEntry()], total: 3),
        );
      },
    );
    await pumpAuditPage(
      tester,
      repository: repository,
      onBack: () => backCount += 1,
    );
    expect(find.byKey(const ValueKey<String>('audit-row-1')), findsOneWidget);
    expect(find.textContaining('共 3 条'), findsOneWidget);

    forbidden = true;
    await tester.enterText(find.byKey(AuditFilterBar.keywordKey), '没有权限');
    await tester.tap(find.byKey(AuditFilterBar.applyKey));
    await tester.pumpAndSettle();

    expect(find.text(AuditTexts.deniedTitle), findsOneWidget);
    expect(find.text(AuditTexts.deniedMessage), findsOneWidget);
    expect(find.byKey(AdminAuditPage.returnHomeKey), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('audit-row-1')), findsNothing);
    expect(find.textContaining('共 3 条'), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    // 无权限时只显示说明与返回入口，不保留筛选控件的旧查询上下文。
    expect(find.byKey(AuditFilterBar.startDateKey), findsNothing);
    expect(find.byKey(AuditFilterBar.applyKey), findsNothing);

    await tester.tap(find.byKey(AdminAuditPage.returnHomeKey));
    await tester.pumpAndSettle();
    expect(backCount, 1);
  });

  testWidgets('systemLogPageHasNoEditDeleteClearOrExportActions', (
    WidgetTester tester,
  ) async {
    final FakeAdminAuditRepository repository = FakeAdminAuditRepository(
      handler: (AuditQuery query) => Future<AuditPage>.value(
        auditPageOf(<AuditEntry>[passwordResetEntry()]),
      ),
    );
    await pumpAuditPage(tester, repository: repository);

    const Set<String> allowed = <String>{
      AuditTexts.applyLabel,
      AuditTexts.resetLabel,
      AuditTexts.previousPageLabel,
      AuditTexts.nextPageLabel,
      AuditTexts.retryLabel,
      AuditTexts.returnHomeLabel,
      AuditTexts.detailToggle,
      AuditTexts.detailCollapse,
      AuditTexts.copyLabel,
    };
    final Set<String> buttonLabels = tester
        .widgetList<PaperButton>(find.byType(PaperButton))
        .map((PaperButton button) => button.label)
        .toSet();
    expect(find.byKey(AuditFilterBar.applyKey), findsOneWidget);
    // 页码指示本身是翻页动作的一部分，按实际页码数字变化。
    final RegExp pageIndicator = RegExp(r'^第\d+页/共.+页$');
    expect(
      buttonLabels
          .where(
            (String label) =>
                !allowed.contains(label) && !pageIndicator.hasMatch(label),
          )
          .toSet(),
      isEmpty,
      reason: '系统日志页只应有筛选、翻页与读取恢复动作：$buttonLabels',
    );
    for (final String text in <String>['导出', '清空', '编辑记录', '删除记录']) {
      expect(find.text(text), findsNothing);
    }
  });

  testWidgets('emptyResultIsNotPermissionOrFailure', (
    WidgetTester tester,
  ) async {
    final FakeAdminAuditRepository repository = FakeAdminAuditRepository();
    await pumpAuditPage(tester, repository: repository);

    expect(find.text(AuditTexts.emptyTitle), findsOneWidget);
    expect(find.text(AuditTexts.emptyMessage), findsOneWidget);
    expect(find.text(AuditTexts.deniedTitle), findsNothing);
    expect(find.text(AuditTexts.errorTitle), findsNothing);
    expect(find.textContaining('共 0 条'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('audit-row-1')), findsNothing);
    // 空态下筛选仍可用，不显示占位记录。
    expect(find.byKey(AuditFilterBar.startDateKey), findsOneWidget);
    expect(find.byKey(AuditFilterBar.applyKey), findsOneWidget);
    expect(
      find.byKey(AuditFilterBar.applyKey).evaluate().length,
      greaterThan(0),
    );
  });

  testWidgets('failureKeepsFiltersAndShowsRetry', (WidgetTester tester) async {
    bool failedOnce = false;
    bool retried = false;
    final FakeAdminAuditRepository repository = FakeAdminAuditRepository(
      handler: (AuditQuery query) {
        if (query.filters.normalizedKeyword == '保留我') {
          if (!failedOnce) {
            failedOnce = true;
            throw const AuditFailure(AuditFailureKind.server);
          }
          retried = true;
        }
        return Future<AuditPage>.value(
          auditPageOf(<AuditEntry>[passwordResetEntry()]),
        );
      },
    );
    await pumpAuditPage(tester, repository: repository);
    expect(find.byKey(const ValueKey<String>('audit-row-1')), findsOneWidget);

    await tester.enterText(find.byKey(AuditFilterBar.keywordKey), '保留我');
    await tester.tap(find.byKey(AuditFilterBar.applyKey));
    await tester.pumpAndSettle();

    expect(find.text(AuditTexts.errorTitle), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('audit-row-1')), findsNothing);
    final PaperTextField keyword = tester.widget<PaperTextField>(
      find.byKey(AuditFilterBar.keywordKey),
    );
    expect(keyword.controller?.text, '保留我');
    expect(find.byKey(AuditFilterBar.startDateKey), findsOneWidget);

    await tester.ensureVisible(find.text(AuditTexts.retryLabel));
    await tester.tap(find.text(AuditTexts.retryLabel));
    await tester.pumpAndSettle();

    expect(retried, isTrue);
    expect(repository.lastQuery.filters.normalizedKeyword, '保留我');
    expect(find.byKey(const ValueKey<String>('audit-row-1')), findsOneWidget);
    expect(find.text(AuditTexts.errorTitle), findsNothing);
  });

  testWidgets('relatedTypeAndIdAreRenderedForMembershipTagAndComment', (
    WidgetTester tester,
  ) async {
    final FakeAdminAuditRepository repository = FakeAdminAuditRepository(
      handler: (AuditQuery query) => Future<AuditPage>.value(
        auditPageOf(<AuditEntry>[
          membershipEntry(),
          tagRelationEntry(),
          commentEntry(),
        ]),
      ),
    );
    await pumpAuditPage(tester, repository: repository);

    expect(find.text('目标：部门'), findsOneWidget);
    expect(find.text('关联：人员'), findsOneWidget);
    expect(find.text('目标：任务'), findsOneWidget);
    expect(find.text('关联：标签'), findsOneWidget);
    expect(find.text('目标：评论'), findsOneWidget);
    expect(find.text('关联：日志'), findsOneWidget);
    // 目标与关联只用中文类型名，不出现内部类型码或数据库标识。
    for (final String leaked in <String>[
      '#5',
      '#42',
      '#9',
      '#3',
      '#11',
      '#8',
      'DEPARTMENT',
      'MEMBERSHIP',
      'COMMENT',
    ]) {
      expect(
        find.textContaining(leaked),
        findsNothing,
        reason: '目标/关联不得展示内部码或数据库标识：$leaked',
      );
    }
    expect(find.text('添加部门成员'), findsOneWidget);
    expect(find.text('添加标签'), findsOneWidget);
    expect(find.text('发表评论'), findsOneWidget);
  });

  testWidgets('resultColumnAndActionIconKeepTextSemantics', (
    WidgetTester tester,
  ) async {
    final FakeAdminAuditRepository repository = FakeAdminAuditRepository(
      handler: (AuditQuery query) => Future<AuditPage>.value(
        auditPageOf(<AuditEntry>[
          passwordResetEntry(),
          failedCreateEntry(),
          taskUpdateEntry(),
        ]),
      ),
    );
    await pumpAuditPage(tester, repository: repository);

    expect(find.text(AuditTexts.resultColumn), findsWidgets);
    expect(find.text('成功'), findsWidgets);
    expect(find.text('失败'), findsWidgets);
    expect(find.byIcon(Icons.check_circle_outline), findsWidgets);
    expect(find.byIcon(Icons.error_outline), findsWidgets);
    // 动作文字仍存在，图标不是唯一语义。
    expect(find.text('重置人员密码'), findsOneWidget);
    expect(find.text('新增人员'), findsOneWidget);
    expect(find.text('修改任务'), findsOneWidget);
    expect(find.byIcon(Icons.person_outline), findsWidgets);
    expect(find.byIcon(Icons.task_alt), findsWidgets);
  });

  testWidgets('pageSizeAutomaticallyFitsViewport', (tester) async {
    final repository = FakeAdminAuditRepository();
    await pumpAuditPage(tester, repository: repository);
    expect(repository.lastQuery.size, inInclusiveRange(1, 100));
    expect(find.byKey(AuditFilterBar.pageSizeKey), findsOneWidget);
    expect(find.byType(DropdownButtonFormField<int>), findsNothing);
    expect(find.text('${repository.lastQuery.size}条/页'), findsOneWidget);
  });

  for (final double width in <double>[1600, 1280, 800, 600]) {
    testWidgets('filtersShowFullDatesAndKeepExplicitApplyAt$width', (
      WidgetTester tester,
    ) async {
      final FakeAdminAuditRepository repository = FakeAdminAuditRepository();
      await pumpAuditPage(
        tester,
        repository: repository,
        viewport: Size(width, 900),
      );

      for (final Key key in <Key>[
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
      for (final Key key in <Key>[
        AuditFilterBar.startDateKey,
        AuditFilterBar.endDateKey,
      ]) {
        final Finder input = find.descendant(
          of: find.byKey(key),
          matching: find.byType(EditableText),
        );
        final EditableText editable = tester.widget<EditableText>(input);
        final TextPainter painter = TextPainter(
          text: TextSpan(text: editable.controller.text, style: editable.style),
          textDirection: TextDirection.ltr,
        )..layout();
        // Compare the complete date to the actual editable area, excluding both icons.
        expect(editable.controller.text, matches(RegExp(r'2026\.10\.\d{2}')));
        expect(
          tester.getSize(input).width,
          greaterThanOrEqualTo(painter.width),
        );
        painter.dispose();
      }
      expect(find.byKey(AuditFilterBar.applyKey), findsOneWidget);
      expect(find.byKey(AuditFilterBar.resetKey), findsOneWidget);
    });
  }

  testWidgets('goalHomeWithoutTargetIdShowsTypeWithoutFabricatedId', (
    WidgetTester tester,
  ) async {
    final FakeAdminAuditRepository repository = FakeAdminAuditRepository(
      handler: (AuditQuery query) => Future<AuditPage>.value(
        auditPageOf(<AuditEntry>[
          AuditEntry(
            id: '6',
            occurredAt: DateTime.utc(2026, 10, 25, 1),
            actorUserId: '7',
            actorName: '管理员甲',
            actorPosition: '管理员',
            actionCode: AuditAction.goalHomeUpdate.code,
            targetTypeCode: AuditTargetType.goalHome.code,
          ),
        ]),
      ),
    );
    await pumpAuditPage(tester, repository: repository);

    expect(find.text('目标：目标首页'), findsOneWidget);
    expect(find.textContaining('#null'), findsNothing);
  });

  testWidgets('timeUsesBusinessTimeFormatAndActorSnapshot', (
    WidgetTester tester,
  ) async {
    final FakeAdminAuditRepository repository = FakeAdminAuditRepository(
      handler: (AuditQuery query) => Future<AuditPage>.value(
        auditPageOf(<AuditEntry>[passwordResetEntry()]),
      ),
    );
    await pumpAuditPage(tester, repository: repository);

    final DateTime wall = auditBusinessTime.toWall(
      DateTime.utc(2026, 10, 25, 2, 15),
    );
    expect(find.text(AppDate.dateTime(wall)), findsOneWidget);
    expect(find.text('管理员甲（管理员）'), findsOneWidget);
  });

  testWidgets('narrowDesktopDarkThemeKeepsFiltersAndRowsReadable', (
    WidgetTester tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final FakeAdminAuditRepository repository = FakeAdminAuditRepository(
      handler: (AuditQuery query) => Future<AuditPage>.value(
        auditPageOf(<AuditEntry>[membershipEntry(), tagRelationEntry()]),
      ),
    );
    await pumpAuditPage(
      tester,
      repository: repository,
      brightness: Brightness.dark,
      viewport: const Size(560, 900),
    );

    expect(tester.takeException(), isNull);
    expect(find.byKey(AuditFilterBar.applyKey), findsOneWidget);
    expect(find.byKey(AuditFilterBar.startDateKey), findsOneWidget);
    expect(find.byKey(AuditFilterBar.applyKey), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('目标：部门'),
      300,
      scrollable: find
          .descendant(
            of: find.byKey(AdminAuditPage.listKey),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(find.text('目标：部门'), findsOneWidget);
    expect(find.text('关联：标签'), findsOneWidget);
  });
}
