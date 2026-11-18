import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/profile/profile_activity_heatmap.dart';
import 'package:pandora_actions/field/features/profile/profile_edit_section.dart';
import 'package:pandora_actions/field/features/profile/profile_models.dart';
import 'package:pandora_actions/field/features/profile/profile_overview.dart';
import 'package:pandora_actions/field/features/profile/profile_password_section.dart';
import 'package:pandora_actions/field/features/profile/profile_repository.dart';
import 'package:pandora_actions/field/features/profile/profile_section.dart';
import 'package:pandora_actions/field/navigation/field_page_dependencies.dart';
import 'package:pandora_actions/field/navigation/field_page_visibility.dart';
import 'package:pandora_actions/field/pages/field_profile_page.dart';

import 'profile_test_doubles.dart';

void main() {
  const ProfileMonth february = ProfileMonth(2026, 2);

  void setSurface(WidgetTester tester, Size size) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
  }

  Future<void> pumpProfile(
    WidgetTester tester, {
    ProfileRepository? repository,
    ProfileSessionPort? session,
    ProfileClock? clock,
    ThemeData? theme,
    double textScale = 1.0,
    Size surface = const Size(900, 1600),
  }) async {
    setSurface(tester, surface);
    await tester.pumpWidget(
      MaterialApp(
        theme: theme ?? AppTheme.light(),
        home: Builder(
          builder: (BuildContext context) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: FieldProfilePage(
              repository: repository,
              session: session,
              clock: clock ?? fixedClock(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// 在起点处向下拖动（多步小位移：一次大跳会绕过手势竞技场，见公共控件的测试约定）。
  Future<void> pullDown(
    WidgetTester tester,
    Offset start,
    double distance, {
    int steps = 12,
  }) async {
    final TestGesture gesture = await tester.startGesture(start);
    await tester.pump(const Duration(milliseconds: 16));
    final double step = distance / steps;
    for (int i = 0; i < steps; i++) {
      await gesture.moveBy(Offset(0, step));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await gesture.up();
    await tester.pumpAndSettle();
  }

  /// 触发页面下拉刷新（调用公共刷新容器的真实刷新动作；手势路径另有独立测试）。
  Future<void> triggerRefresh(WidgetTester tester) async {
    final PullToRefresh refresh = tester.widget<PullToRefresh>(
      find.byType(PullToRefresh),
    );
    await refresh.onRefresh!();
    await tester.pumpAndSettle();
  }

  Future<void> openEdit(WidgetTester tester) async {
    await tester.tap(find.byKey(ProfileOverviewSection.editEntryKey));
    await tester.pumpAndSettle();
  }

  Future<void> openPassword(WidgetTester tester) async {
    await tester.tap(find.byKey(ProfileOverviewSection.passwordEntryKey));
    await tester.pumpAndSettle();
  }

  /// 子页页眉的返回动作（`PageHeader` 的返回控件带可发现文字说明）。
  Future<void> tapHeaderBack(WidgetTester tester) async {
    await tester.tap(find.byTooltip('返回上一页'));
    await tester.pumpAndSettle();
  }

  /// 数据区失败重试：公共 `AsyncRegion` 在同一区域里给出「重新读取」。
  Future<void> tapRegionRetry(WidgetTester tester, Key regionKey) async {
    await tester.tap(
      find.descendant(of: find.byKey(regionKey), matching: find.text('重新读取')),
    );
    await tester.pumpAndSettle();
  }

  String fieldText(WidgetTester tester, Key key) =>
      tester.widget<PaperTextField>(find.byKey(key)).controller!.text;

  /// 表单字段标签（用于结构性断言：废除字段不得作为表单字段出现）。
  List<String> fieldLabels(WidgetTester tester) => tester
      .widgetList<PaperTextField>(find.byType(PaperTextField))
      .map((PaperTextField field) => field.label ?? '')
      .toList();

  Text workloadValue(WidgetTester tester) =>
      tester.widget<Text>(find.byKey(ProfileOverviewSection.workloadValueKey));

  Finder heatmapChecks() => find.descendant(
    of: find.byType(ProfileActivityHeatmap),
    matching: find.byWidgetPredicate(
      (Widget widget) =>
          widget is PaperIcon && widget.glyph == PaperGlyph.check,
    ),
  );

  /// 当前树上所有**用户可见**文字：Text / SelectableText / 语义标签与提示。
  List<String> visibleUserTexts(WidgetTester tester) {
    final List<String> values = <String>[];
    for (final Text text in tester.widgetList<Text>(find.byType(Text))) {
      final String? data = text.data;
      if (data != null) values.add(data);
      final InlineSpan? span = text.textSpan;
      if (span != null) values.add(span.toPlainText());
    }
    for (final EditableText editable in tester.widgetList<EditableText>(
      find.byType(EditableText),
    )) {
      values.add(editable.controller.text);
    }
    for (final Semantics semantics in tester.widgetList<Semantics>(
      find.byType(Semantics),
    )) {
      final String? label = semantics.properties.label;
      if (label != null) values.add(label);
      final String? hint = semantics.properties.hint;
      if (hint != null) values.add(hint);
    }
    return values;
  }

  /// 界面上不得出现实现/契约/异常/诊断细节。
  void expectNoImplementationLeak(
    WidgetTester tester, {
    required String state,
  }) {
    const List<String> leakTerms = <String>[
      'OpenAPI',
      '契约',
      '端口',
      '后端',
      '服务端',
      '存储',
      '本机',
      '推测',
      'Q-7',
      'Q-8',
      'DTO',
      'Exception',
      'Stack',
      'BackendUnavailable',
      'ProfileFailure',
      'UnavailableProfile',
      '诊断',
      '凭据',
    ];
    final List<String> offenders = <String>[];
    for (final String value in visibleUserTexts(tester)) {
      for (final String term in leakTerms) {
        if (value.contains(term)) offenders.add('$term ← $value');
      }
    }
    expect(offenders, isEmpty, reason: '$state 出现了实现/契约细节');
  }

  group('默认数据源不可用（业务数据端口按 Q-96 后置）', () {
    testWidgets('资料与统计都给出普通「暂不可用」文案与重试，不显示任何推测数据', (tester) async {
      await pumpProfile(tester);

      expect(find.text('本人资料读取失败'), findsOneWidget);
      expect(find.text('本月统计读取失败'), findsOneWidget);
      // 普通用户文案：能看懂「暂不可用、请稍后重试」，不含契约/异常细节。
      expect(find.textContaining('暂不可用，请稍后重试'), findsNWidgets(2));
      expect(
        find.byKey(ProfileOverviewSection.identityRegionKey),
        findsOneWidget,
      );
      expect(find.byKey(ProfileOverviewSection.statsRegionKey), findsOneWidget);
      expect(find.text('重新读取'), findsNWidgets(2));
      // 失败不等于空：既不显示 0，也不显示空态文案。
      expect(find.byKey(ProfileOverviewSection.workloadValueKey), findsNothing);
      expect(find.byKey(ProfileOverviewSection.zeroNoteKey), findsNothing);
      expect(find.textContaining('暂无数据'), findsNothing);
      expect(find.text('张三'), findsNothing);
      expect(find.text('未填写'), findsNothing);
      expectNoImplementationLeak(tester, state: '概览读取失败');
    });

    testWidgets('入口与底部退出按钮不因数据源缺失而消失', (tester) async {
      await pumpProfile(tester);

      expect(find.byKey(ProfileOverviewSection.editEntryKey), findsOneWidget);
      expect(
        find.byKey(ProfileOverviewSection.passwordEntryKey),
        findsOneWidget,
      );
      expect(
        find.byKey(ProfileOverviewSection.logoutButtonKey),
        findsOneWidget,
      );
      expect(find.text('退出登录'), findsWidgets);
      expect(
        tester
            .widget<PaperButton>(
              find.byKey(ProfileOverviewSection.logoutButtonKey),
            )
            .variant,
        PaperButtonVariant.danger,
      );
    });

    testWidgets('失败后重试会重新读取，成功后呈现真实资料', (tester) async {
      final FakeProfileRepository repo = FakeProfileRepository(
        profileError: const BackendUnavailable('读取本人资料'),
      );
      await pumpProfile(tester, repository: repo);
      expect(repo.readProfileCalls, 1);

      repo.profileError = null;
      await tapRegionRetry(tester, ProfileOverviewSection.identityRegionKey);

      expect(repo.readProfileCalls, 2);
      expect(find.text('张三'), findsWidgets);
    });
  });

  group('陈列个人信息', () {
    testWidgets('呈现头像姓名，陈列区只有职位与在职天数', (tester) async {
      final FakeProfileRepository repo = FakeProfileRepository(
        stats: ProfileMonthlyStats.of(
          month: february,
          savedDays: <int>[3, 5],
          referencedTaskIds: <String>['t-1', 't-2', 't-1'],
        ),
      );
      await pumpProfile(tester, repository: repo);

      expect(find.text('张'), findsOneWidget); // 姓名首字头像标识
      expect(find.text('张三'), findsWidgets);
      expect(find.text('u-1001'), findsNothing, reason: '用户 id 不面向用户展示');
      expect(find.text('用户标识'), findsNothing);
      // 陈列区只剩两行：职位、在职天数。
      expect(find.text('职位'), findsOneWidget);
      expect(find.text('在职天数'), findsOneWidget);
      expect(find.text('0年2月28天'), findsOneWidget);
      // 其余资料字段不再陈列。
      for (final String hidden in <String>[
        '110101199001011234',
        'zhangsan@example.com',
        '1990.01.01',
        '13800000000',
        'INTJ',
        '邮箱',
        '生日',
        '电话号码',
        'MBTI',
        '身份证号',
      ]) {
        expect(find.text(hidden), findsNothing, reason: '$hidden 不应陈列');
      }
      // 年龄已删除：概览不再出现它，也不出现由它派生的数字。
      expect(find.text('年龄'), findsNothing);
      // 只读标志不再常驻显示；不可编辑事实改由 tooltip + 非可见语义表达。
      expect(find.text('只读'), findsNothing);
      expect(find.byType(PaperTextField), findsNothing);
      for (final String hint in <String>[
        '职位由管理员维护，本人不能修改',
        '在职天数按账号开通日期自动计算',
      ]) {
        expect(find.byTooltip(hint), findsOneWidget, reason: hint);
        expect(
          find.byWidgetPredicate(
            (Widget widget) =>
                widget is Semantics && widget.properties.hint == hint,
          ),
          findsOneWidget,
          reason: '$hint 的只读语义必须保留',
        );
      }
      // 废除字段不得作为标签或字段出现（说明文字里提到它们是刻意的）。
      expect(find.text('职称'), findsNothing);
      expect(find.text('晋升通道'), findsNothing);
      expect(find.text('入职时间'), findsNothing);

      // 用户 id 也不得通过语义树暴露。
      final SemanticsHandle handle = tester.ensureSemantics();
      try {
        expect(find.bySemanticsLabel(RegExp('u-1001')), findsNothing);
      } finally {
        handle.dispose();
      }
    });

    testWidgets('在职天数缺失时如实显示未记录，不伪造数值', (tester) async {
      final FakeProfileRepository repo = FakeProfileRepository(
        user: userZhang(employmentDays: null, employmentDuration: null),
      );
      await pumpProfile(tester, repository: repo);

      expect(find.text('在职天数'), findsOneWidget);
      expect(find.text('未记录'), findsOneWidget);
    });

    testWidgets('概览 SafeArea 保留：紧凑留白从安全区下方开始，子页返回栏恢复', (tester) async {
      setSurface(tester, const Size(390, 844));
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          builder: (BuildContext context, Widget? child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: const TextScaler.linear(1.3),
              padding: const EdgeInsets.only(top: 24),
              viewPadding: const EdgeInsets.only(top: 24),
            ),
            child: child ?? const SizedBox.shrink(),
          ),
          home: FieldProfilePage(
            repository: FakeProfileRepository(),
            clock: fixedClock(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final Finder topWhitespace = find.byKey(
        FieldProfilePage.topWhitespaceKey,
      );
      expect(tester.getRect(topWhitespace).top, 24, reason: '系统 SafeArea 不变');
      expect(tester.getRect(topWhitespace).height, 24);
      expect(find.byType(PageHeader), findsNothing);

      await openEdit(tester);
      final Finder header = find.byType(PageHeader);
      expect(header, findsOneWidget);
      expect(
        tester.getSize(header).height,
        PageHeader.standardHeight + 24,
        reason: '子页保留标准返回栏并自行消费系统安全区',
      );
      expect(find.byTooltip('返回上一页'), findsOneWidget);
      expect(
        find.descendant(of: header, matching: find.text('张三')),
        findsOneWidget,
      );

      await tapHeaderBack(tester);
      expect(find.byType(PageHeader), findsNothing);
      expect(tester.getRect(topWhitespace).top, 24);
    });

    testWidgets('概览不保留完整空页眉：24px 紧凑留白，无栏目名/返回/刷新', (tester) async {
      await pumpProfile(tester, repository: FakeProfileRepository());

      // 顶层概览不再生成完整空 PageHeader，只保留与首页一致的 24px 留白。
      expect(find.byType(PageHeader), findsNothing);
      expect(find.byType(AppBar), findsNothing);
      final Finder topWhitespace = find.byKey(
        FieldProfilePage.topWhitespaceKey,
      );
      expect(topWhitespace, findsOneWidget);
      expect(tester.getSize(topWhitespace).height, 24);
      expect(find.byTooltip('返回上一页'), findsNothing);
      expect(find.text('我的'), findsNothing);
      expect(find.byType(PullToRefresh), findsOneWidget);
      expect(
        tester.getRect(topWhitespace).bottom,
        lessThanOrEqualTo(
          tester
              .getRect(find.byKey(ProfileOverviewSection.identityRegionKey))
              .top,
        ),
        reason: '概览内容必须从紧凑留白下方开始',
      );
      // 页眉永不提供刷新动作（公共契约）。
      expect(PageHeader.exposesRefreshAction, isFalse);
    });
  });

  group('活跃度与工作量', () {
    testWidgets('活跃度按日二值（越界与重复被收敛），工作量按去重任务数', (tester) async {
      final FakeProfileRepository repo = FakeProfileRepository(
        stats: ProfileMonthlyStats.of(
          month: february,
          savedDays: <int>[3, 3, 5, 40],
          referencedTaskIds: <String>['t-1', 't-2', 't-1', ' '],
        ),
      );
      await pumpProfile(tester, repository: repo);

      expect(heatmapChecks(), findsNWidgets(2)); // 3 与 5
      expect(workloadValue(tester).data, '2');
      expect(find.text('本月已保存 2 天（共 28 天）'), findsOneWidget);

      final Semantics saved = tester.widget<Semantics>(
        find.byKey(ProfileActivityHeatmap.dayKey(3)),
      );
      expect(saved.properties.label, '2026.02.03 周二 已保存日志');
      final Semantics unsaved = tester.widget<Semantics>(
        find.byKey(ProfileActivityHeatmap.dayKey(4)),
      );
      expect(unsaved.properties.label, '2026.02.04 周三 未保存日志');
    });

    testWidgets('真实零值显示 0 且不冒充读取失败或解释性空态', (tester) async {
      await pumpProfile(tester, repository: FakeProfileRepository());

      expect(workloadValue(tester).data, '0');
      expect(find.text('本月已保存 0 天（共 28 天）'), findsOneWidget);
      // 现行规格不显示「本月没有保存过日志」等解释性空态文案。
      expect(find.byKey(ProfileOverviewSection.zeroNoteKey), findsNothing);
      expect(find.text('本月统计读取失败'), findsNothing);
    });

    testWidgets('工作量无法统计时只给短提示，不解释存储契约或后端', (tester) async {
      final FakeProfileRepository repo = FakeProfileRepository(
        stats: ProfileMonthlyStats.of(
          month: february,
          savedDays: <int>[3],
          referencedTaskIds: <String>['t-1'],
          workloadAvailable: false,
        ),
      );
      await pumpProfile(tester, repository: repo);

      expect(find.text('本月工作量暂无法统计。'), findsOneWidget);
      expect(
        find.byKey(ProfileOverviewSection.workloadValueKey),
        findsOneWidget,
      );
      expect(find.textContaining('契约'), findsNothing);
      expect(find.textContaining('后端'), findsNothing);
      expect(find.textContaining('存储'), findsNothing);
    });

    testWidgets('统计读取失败时不显示任何数字（失败与零值可区分）', (tester) async {
      final FakeProfileRepository repo = FakeProfileRepository();
      await pumpProfile(tester, repository: repo);
      expect(workloadValue(tester).data, '0');

      repo.statsError = const ProfileFailure(ProfileFailureKind.network);
      await triggerRefresh(tester);

      expect(find.byKey(ProfileOverviewSection.workloadValueKey), findsNothing);
      expect(find.byKey(ProfileOverviewSection.zeroNoteKey), findsNothing);
      expect(find.text('本月统计读取失败'), findsOneWidget);
      expect(find.textContaining('网络不可用'), findsOneWidget);
    });

    testWidgets('数据变化后刷新呈现当前值，不保留过期数值', (tester) async {
      final FakeProfileRepository repo = FakeProfileRepository(
        stats: ProfileMonthlyStats.of(
          month: february,
          savedDays: <int>[3],
          referencedTaskIds: <String>['t-1'],
        ),
      );
      await pumpProfile(tester, repository: repo);
      expect(workloadValue(tester).data, '1');
      expect(find.text('本月已保存 1 天（共 28 天）'), findsOneWidget);

      repo.setStats(
        ProfileMonthlyStats.of(
          month: february,
          savedDays: <int>[3, 4, 5],
          referencedTaskIds: <String>['t-1', 't-2', 't-3'],
        ),
      );
      await triggerRefresh(tester);

      expect(repo.readStatsCalls, 2);
      expect(workloadValue(tester).data, '3');
      expect(find.text('本月已保存 3 天（共 28 天）'), findsOneWidget);
    });

    testWidgets('下拉手势触发重新读取，且与刷新入口复用同一协调', (tester) async {
      final FakeProfileRepository repo = FakeProfileRepository();
      // 默认测试窗口（800x600）；公共刷新阈值 kPullToRefreshThreshold = 72px。
      await pumpProfile(
        tester,
        repository: repo,
        surface: const Size(800, 600),
      );
      expect(repo.readProfileCalls, 1);
      expect(kPullToRefreshThreshold, PullToRefresh.threshold);

      // 起点处从卡片内部向下拖动，越过共用阈值后释放 → 触发一次真实重新读取。
      await pullDown(
        tester,
        tester.getCenter(find.byKey(ProfileOverviewSection.scrollKey)),
        kPullToRefreshThreshold + 60,
      );

      expect(repo.readProfileCalls, 2);
      expect(repo.readStatsCalls, 2);
      expect(tester.takeException(), isNull);
      expect(find.text('正在读取本人资料'), findsNothing);
      expect(find.text('张三'), findsWidgets);

      // 可访问/程序化刷新入口与下拉共用同一协调：再刷新一次只增加一次读取。
      await triggerRefresh(tester);
      expect(repo.readProfileCalls, 3);
      expect(repo.readStatsCalls, 3);
      expect(tester.takeException(), isNull);
    });

    testWidgets('页面不可见时不发请求，重新可见后读取', (tester) async {
      setSurface(tester, const Size(900, 1600));
      final FakeProfileRepository repo = FakeProfileRepository();
      final FieldPageVisibilityController visibility =
          FieldPageVisibilityController(visible: false);
      addTearDown(visibility.dispose);

      Widget build({required bool visible}) => MaterialApp(
        theme: AppTheme.light(),
        home: FieldPageScope(
          controller: visibility,
          isVisible: visible,
          child: FieldProfilePage(repository: repo, clock: fixedClock()),
        ),
      );

      await tester.pumpWidget(build(visible: false));
      await tester.pumpAndSettle();
      expect(repo.readProfileCalls, 0);
      expect(repo.readStatsCalls, 0);

      await tester.pumpWidget(build(visible: true));
      await tester.pumpAndSettle();
      expect(repo.readProfileCalls, 1);
      expect(find.text('张三'), findsWidgets);
    });
  });

  group('修改个人信息', () {
    testWidgets('入口进入表单：三个可写字段 + 身份字段与职位只读 + 子页页眉为本人上下文', (tester) async {
      await pumpProfile(tester, repository: FakeProfileRepository());
      await openEdit(tester);

      expect(find.text('修改个人信息'), findsOneWidget);
      expect(find.byType(PaperTextField), findsNWidgets(3));
      expect(fieldLabels(tester), <String>['邮箱', '电话号码', 'MBTI']);
      // 生日已退出本人可写形状：表单不出现日期控件，只展示身份证推导值。
      expect(find.byType(PaperOptionalDateField), findsNothing);
      expect(
        find.byKey(ProfileEditSection.birthdayReadOnlyKey),
        findsOneWidget,
      );
      expect(find.text('1990.01.01'), findsOneWidget);
      expect(
        fieldText(tester, ProfileEditSection.emailFieldKey),
        'zhangsan@example.com',
      );
      expect(
        fieldText(tester, ProfileEditSection.phoneFieldKey),
        '13800000000',
      );
      expect(fieldText(tester, ProfileEditSection.mbtiFieldKey), 'INTJ');
      expect(find.text('u-1001'), findsNothing, reason: '编辑页也不展示用户 id');
      expect(find.text('用户标识'), findsNothing);
      // 身份字段只读：姓名、身份证号与推导生日只有文本，没有输入控件。
      expect(find.text('110101199001011237'), findsOneWidget);
      expect(find.text('只读'), findsNothing);
      for (final String hint in <String>[
        '姓名仅管理员可修改',
        '身份证号仅管理员可修改',
        '生日只从有效身份证号推导，本人不能修改',
        '职位由管理员维护，本人不能修改',
      ]) {
        expect(find.byTooltip(hint), findsOneWidget, reason: hint);
        expect(
          find.byWidgetPredicate(
            (Widget widget) =>
                widget is Semantics && widget.properties.hint == hint,
          ),
          findsOneWidget,
          reason: '$hint 的只读语义必须保留',
        );
      }
      expect(find.text('职称'), findsNothing);
      expect(find.text('年龄'), findsNothing);

      // 子页页眉只承载返回与真实上下文（本人姓名），不放刷新入口。
      final PageHeader header = tester.widget<PageHeader>(
        find.byType(PageHeader),
      );
      expect(header.showBack, isTrue);
      expect(header.contextLabel, '张三');
      expect(header.actions, isEmpty);
    });

    testWidgets('保存成功：服务端确认后提示已保存，概览同步更新', (tester) async {
      final FakeProfileRepository repo = FakeProfileRepository();
      await pumpProfile(tester, repository: repo);
      await openEdit(tester);

      await tester.enterText(
        find.byKey(ProfileEditSection.emailFieldKey),
        'zhangsanfeng@example.com',
      );
      await tester.tap(find.byKey(ProfileEditSection.saveButtonKey));
      await tester.pumpAndSettle();

      expect(repo.updateCalls, 1);
      expect(find.byKey(ProfileEditSection.saveSuccessKey), findsOneWidget);
      expect(find.byKey(ProfileEditSection.saveErrorKey), findsNothing);

      await tapHeaderBack(tester);
      // 概览不再陈列邮箱：以服务端确认值与在职天数行为准。
      expect(repo.currentUser.email, 'zhangsanfeng@example.com');
      expect(find.text('0年2月28天'), findsOneWidget);
    });

    testWidgets('留空电话/邮箱/MBTI 清除，生日不在本人可写形状', (tester) async {
      final FakeProfileRepository repo = FakeProfileRepository();
      await pumpProfile(tester, repository: repo);
      await openEdit(tester);

      await tester.enterText(find.byKey(ProfileEditSection.emailFieldKey), '');
      await tester.enterText(find.byKey(ProfileEditSection.phoneFieldKey), '');
      await tester.enterText(find.byKey(ProfileEditSection.mbtiFieldKey), '');
      await tester.tap(find.byKey(ProfileEditSection.saveButtonKey));
      await tester.pumpAndSettle();

      expect(repo.updateCalls, 1);
      expect(repo.lastDraft?.email, '', reason: '邮箱留空提交空文本表示清除');
      expect(repo.lastDraft?.phone, '', reason: '电话留空提交空文本表示清除');
      expect(repo.lastDraft?.mbti, '', reason: 'MBTI 留空提交空文本表示清除');
      expect(
        repo.currentUser.birthday,
        DateTime(1990, 1, 1),
        reason: '本人请求不改生日',
      );
      expect(find.byKey(ProfileEditSection.saveSuccessKey), findsOneWidget);
      expect(find.byKey(ProfileEditSection.saveErrorKey), findsNothing);

      expect(fieldText(tester, ProfileEditSection.emailFieldKey), '');
      expect(fieldText(tester, ProfileEditSection.phoneFieldKey), '');
      expect(fieldText(tester, ProfileEditSection.mbtiFieldKey), '');
      // 生日没有清除语义：编辑页不出现额外的清空入口。
      expect(find.text('清空'), findsNothing);
      expect(find.text('清除'), findsNothing);

      await tapHeaderBack(tester);
      // 概览只陈列职位与在职天数：清空的邮箱/电话/MBTI 不出现在陈列区。
      expect(find.text('0年2月28天'), findsOneWidget);
      expect(find.text('未填写'), findsNothing);
      expect(find.text('1990.01.01'), findsNothing);
    });

    testWidgets('校验失败不发请求，并聚焦枚举顺序里第一个出错字段', (tester) async {
      final FakeProfileRepository repo = FakeProfileRepository();
      await pumpProfile(tester, repository: repo);
      await openEdit(tester);

      await tester.enterText(
        find.byKey(ProfileEditSection.phoneFieldKey),
        '123',
      );
      // 最后输入的是邮箱（形状非法），但邮箱先于电话出错。
      await tester.enterText(
        find.byKey(ProfileEditSection.emailFieldKey),
        'abc@def',
      );
      await tester.tap(find.byKey(ProfileEditSection.saveButtonKey));
      await tester.pumpAndSettle();

      expect(repo.updateCalls, 0);
      expect(find.text('邮箱请填写如 name@example.com 的地址'), findsOneWidget);
      expect(find.byKey(ProfileEditSection.saveErrorKey), findsOneWidget);

      final TextField emailField = tester.widget<TextField>(
        find.descendant(
          of: find.byKey(ProfileEditSection.emailFieldKey),
          matching: find.byType(TextField),
        ),
      );
      final TextField phoneField = tester.widget<TextField>(
        find.descendant(
          of: find.byKey(ProfileEditSection.phoneFieldKey),
          matching: find.byType(TextField),
        ),
      );
      expect(emailField.focusNode?.hasFocus, isTrue);
      expect(phoneField.focusNode?.hasFocus, isFalse);
    });

    testWidgets('邮箱非法时给出文字且不影响其它字段输入', (tester) async {
      final FakeProfileRepository repo = FakeProfileRepository();
      await pumpProfile(tester, repository: repo);
      await openEdit(tester);

      await tester.enterText(
        find.byKey(ProfileEditSection.emailFieldKey),
        'abc@def',
      );
      await tester.enterText(
        find.byKey(ProfileEditSection.mbtiFieldKey),
        'enfp',
      );
      await tester.tap(find.byKey(ProfileEditSection.saveButtonKey));
      await tester.pumpAndSettle();

      expect(repo.updateCalls, 0);
      expect(find.text('邮箱请填写如 name@example.com 的地址'), findsOneWidget);
      expect(fieldText(tester, ProfileEditSection.mbtiFieldKey), 'enfp');
    });

    testWidgets('边界：邮箱超 128、电话非法给出字段错误且不发请求', (tester) async {
      final FakeProfileRepository repo = FakeProfileRepository();
      await pumpProfile(tester, repository: repo);
      await openEdit(tester);

      await tester.enterText(
        find.byKey(ProfileEditSection.emailFieldKey),
        'a${'a' * 116}@example.com',
      );
      await tester.enterText(
        find.byKey(ProfileEditSection.phoneFieldKey),
        '123',
      );
      await tester.enterText(
        find.byKey(ProfileEditSection.mbtiFieldKey),
        'intj',
      );
      await tester.tap(find.byKey(ProfileEditSection.saveButtonKey));
      await tester.pumpAndSettle();

      expect(repo.updateCalls, 0);
      expect(find.text('邮箱请填写如 name@example.com 的地址'), findsOneWidget);
      expect(find.text('请填写11位中国大陆手机号'), findsOneWidget);
      expect(find.byKey(ProfileEditSection.saveErrorKey), findsOneWidget);
      expect(find.byKey(ProfileEditSection.saveSuccessKey), findsNothing);
    });

    testWidgets('Q-97 边界：电话控制字符给出字段错误且不发请求', (tester) async {
      final FakeProfileRepository repo = FakeProfileRepository();
      await pumpProfile(tester, repository: repo);
      await openEdit(tester);

      await tester.enterText(
        find.byKey(ProfileEditSection.phoneFieldKey),
        '010\u007f123',
      );
      await tester.tap(find.byKey(ProfileEditSection.saveButtonKey));
      await tester.pumpAndSettle();

      expect(repo.updateCalls, 0);
      expect(find.text('请填写11位中国大陆手机号'), findsOneWidget);
    });

    testWidgets('MBTI 非 16 型：给出文字且不发请求', (tester) async {
      final FakeProfileRepository repo = FakeProfileRepository();
      await pumpProfile(tester, repository: repo);
      await openEdit(tester);

      await tester.enterText(
        find.byKey(ProfileEditSection.mbtiFieldKey),
        'IIII',
      );
      await tester.tap(find.byKey(ProfileEditSection.saveButtonKey));
      await tester.pumpAndSettle();

      expect(repo.updateCalls, 0);
      expect(find.text('MBTI 请填写 16 型之一，如 INTJ'), findsOneWidget);
      expect(find.byKey(ProfileEditSection.saveErrorKey), findsOneWidget);
    });

    testWidgets('服务端失败：显示字段错误、保留输入、不伪装成功', (tester) async {
      final FakeProfileRepository repo = FakeProfileRepository(
        updateError: const ProfileFailure(
          ProfileFailureKind.validation,
          message: '字段校验失败',
          fieldErrors: <String, String>{'phone': '号码格式不正确'},
        ),
      );
      await pumpProfile(tester, repository: repo);
      await openEdit(tester);

      await tester.enterText(
        find.byKey(ProfileEditSection.phoneFieldKey),
        '13900139000',
      );
      await tester.tap(find.byKey(ProfileEditSection.saveButtonKey));
      await tester.pumpAndSettle();

      expect(find.byKey(ProfileEditSection.saveErrorKey), findsOneWidget);
      expect(find.byKey(ProfileEditSection.saveSuccessKey), findsNothing);
      expect(find.text('号码格式不正确'), findsOneWidget);
      expect(
        fieldText(tester, ProfileEditSection.phoneFieldKey),
        '13900139000',
      );
    });

    testWidgets('提交中忽略重复点击，只提交一次', (tester) async {
      final FakeProfileRepository repo = FakeProfileRepository();
      repo.updateGate = Completer<void>();
      await pumpProfile(tester, repository: repo);
      await openEdit(tester);
      await tester.enterText(
        find.byKey(ProfileEditSection.emailFieldKey),
        'zhangsanfeng@example.com',
      );

      await tester.tap(find.byKey(ProfileEditSection.saveButtonKey));
      await tester.pump();
      // 提交中：动作文字让位给进度，按钮不再接收第二次提交。
      expect(find.text('保存'), findsNothing);

      await tester.tap(
        find.byKey(ProfileEditSection.saveButtonKey),
        warnIfMissed: false,
      );
      await tester.pump();
      expect(repo.updateCalls, 1);

      repo.updateGate!.complete();
      await tester.pumpAndSettle();
      expect(find.byKey(ProfileEditSection.saveSuccessKey), findsOneWidget);
    });

    testWidgets('刷新保留未保存草稿，返回后再进入仍是草稿', (tester) async {
      final FakeProfileRepository repo = FakeProfileRepository();
      await pumpProfile(tester, repository: repo);
      await openEdit(tester);

      await tester.enterText(
        find.byKey(ProfileEditSection.emailFieldKey),
        'zhangsanfeng@example.com',
      );
      await triggerRefresh(tester); // 在编辑页刷新：读取结果不得覆盖草稿

      expect(repo.readProfileCalls, 2);
      expect(
        fieldText(tester, ProfileEditSection.emailFieldKey),
        'zhangsanfeng@example.com',
      );

      await tapHeaderBack(tester);
      await openEdit(tester);
      expect(
        fieldText(tester, ProfileEditSection.emailFieldKey),
        'zhangsanfeng@example.com',
      );
    });

    testWidgets('放弃修改清掉草稿并回到概览', (tester) async {
      await pumpProfile(tester, repository: FakeProfileRepository());
      await openEdit(tester);

      await tester.enterText(
        find.byKey(ProfileEditSection.emailFieldKey),
        '临时名字',
      );
      await tester.tap(find.byKey(ProfileEditSection.discardButtonKey));
      await tester.pumpAndSettle();

      expect(find.text('temp@example.com'), findsNothing);
      // 概览只陈列职位与在职天数：邮箱不再出现，回读以编辑页为准。
      expect(find.text('zhangsan@example.com'), findsNothing);
      expect(find.text('0年2月28天'), findsOneWidget);

      await openEdit(tester);
      expect(
        fieldText(tester, ProfileEditSection.emailFieldKey),
        'zhangsan@example.com',
      );
    });

    testWidgets('返回键回到概览而不是弹出页面', (tester) async {
      await pumpProfile(tester, repository: FakeProfileRepository());
      await openEdit(tester);
      // 编辑区内只有区块标题带「修改个人信息」字样。
      expect(find.text('修改个人信息'), findsOneWidget);
      expect(find.byType(PaperTextField), findsNWidgets(3));
      // 生日已退出本人可写形状：表单没有日期控件。
      expect(find.byType(PaperOptionalDateField), findsNothing);

      await tapHeaderBack(tester);

      // 回到概览：编辑表单消失，子页页眉与返回消失；恢复 24px 紧凑留白。
      expect(find.byType(PaperTextField), findsNothing);
      expect(find.byType(PageHeader), findsNothing);
      expect(find.byTooltip('返回上一页'), findsNothing);
      expect(
        tester.getSize(find.byKey(FieldProfilePage.topWhitespaceKey)).height,
        24,
      );
      expect(find.byKey(ProfileOverviewSection.editEntryKey), findsOneWidget);
    });

    testWidgets('section 参数可直达子页（供 /profile/edit 等路由接线）', (tester) async {
      setSurface(tester, const Size(900, 1600));
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: FieldProfilePage(
            repository: FakeProfileRepository(),
            clock: fixedClock(),
            section: ProfileSection.edit,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('修改个人信息'), findsOneWidget);
      expect(
        fieldText(tester, ProfileEditSection.emailFieldKey),
        'zhangsan@example.com',
      );

      await tapHeaderBack(tester);
      expect(find.byKey(ProfileOverviewSection.editEntryKey), findsOneWidget);
    });
  });

  group('修改本人密码', () {
    testWidgets('入口存在：三个遮蔽字段、无账号选择、显示当前账号', (tester) async {
      await pumpProfile(tester, repository: FakeProfileRepository());
      await openPassword(tester);

      expect(find.byType(PaperTextField), findsNWidgets(3));
      expect(fieldLabels(tester), <String>['当前密码', '新密码', '确认新密码']);
      expect(find.text('当前账号'), findsOneWidget);
      // 当前账号只是只读信息，不显示常驻「只读」标志，也不能切换账号。
      expect(find.text('只读'), findsNothing);
      expect(find.byTooltip('只能修改当前登录账号的密码'), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (Widget widget) =>
              widget is DropdownButton ||
              widget is DropdownButtonFormField ||
              widget is DropdownMenu,
        ),
        findsNothing,
      );
      for (final Key fieldKey in <Key>[
        ProfilePasswordSection.currentFieldKey,
        ProfilePasswordSection.newFieldKey,
        ProfilePasswordSection.confirmFieldKey,
      ]) {
        expect(
          tester.widget<PaperTextField>(find.byKey(fieldKey)).obscureText,
          isTrue,
        );
      }
      expect(find.text('当前密码'), findsOneWidget);
      expect(find.text('新密码'), findsOneWidget);
      expect(find.text('确认新密码'), findsOneWidget);
    });

    testWidgets('校验失败不发请求；两次输入不一致有文字', (tester) async {
      final FakeProfileRepository repo = FakeProfileRepository();
      await pumpProfile(tester, repository: repo);
      await openPassword(tester);

      await tester.tap(find.byKey(ProfilePasswordSection.submitButtonKey));
      await tester.pumpAndSettle();
      expect(repo.passwordCalls, 0);
      expect(find.text('请输入当前密码'), findsOneWidget);

      await tester.enterText(
        find.byKey(ProfilePasswordSection.currentFieldKey),
        'old-pass-1',
      );
      await tester.enterText(
        find.byKey(ProfilePasswordSection.newFieldKey),
        'new-pass-1',
      );
      await tester.enterText(
        find.byKey(ProfilePasswordSection.confirmFieldKey),
        'new-pass-2',
      );
      await tester.tap(find.byKey(ProfilePasswordSection.submitButtonKey));
      await tester.pumpAndSettle();

      expect(repo.passwordCalls, 0);
      expect(find.text('两次输入的新密码不一致'), findsOneWidget);
    });

    testWidgets('新密码不足 8 个字符或超过 72 字节时给出字段错误', (tester) async {
      final FakeProfileRepository repo = FakeProfileRepository();
      await pumpProfile(tester, repository: repo);
      await openPassword(tester);

      await tester.enterText(
        find.byKey(ProfilePasswordSection.currentFieldKey),
        'old-pass-1',
      );
      await tester.enterText(
        find.byKey(ProfilePasswordSection.newFieldKey),
        '1234567',
      );
      await tester.enterText(
        find.byKey(ProfilePasswordSection.confirmFieldKey),
        '1234567',
      );
      await tester.tap(find.byKey(ProfilePasswordSection.submitButtonKey));
      await tester.pumpAndSettle();

      expect(repo.passwordCalls, 0);
      expect(find.text('新密码至少 8 个字符'), findsOneWidget);

      await tester.enterText(
        find.byKey(ProfilePasswordSection.newFieldKey),
        'a' * 73,
      );
      await tester.enterText(
        find.byKey(ProfilePasswordSection.confirmFieldKey),
        'a' * 73,
      );
      await tester.tap(find.byKey(ProfilePasswordSection.submitButtonKey));
      await tester.pumpAndSettle();

      expect(repo.passwordCalls, 0);
      expect(find.text('新密码不能超过 72 字节'), findsOneWidget);
    });

    testWidgets('成功后提示已修改、请求带当前密码核验、界面不回显并清空输入', (tester) async {
      final FakeProfileRepository repo = FakeProfileRepository();
      final FakeProfileSession session = FakeProfileSession();
      await pumpProfile(tester, repository: repo, session: session);
      await openPassword(tester);

      await tester.enterText(
        find.byKey(ProfilePasswordSection.currentFieldKey),
        'old-pass-1',
      );
      await tester.enterText(
        find.byKey(ProfilePasswordSection.newFieldKey),
        'new-pass-1',
      );
      await tester.enterText(
        find.byKey(ProfilePasswordSection.confirmFieldKey),
        'new-pass-1',
      );
      await tester.tap(find.byKey(ProfilePasswordSection.submitButtonKey));
      await tester.pumpAndSettle();

      expect(repo.passwordCalls, 1);
      expect(repo.lastPasswordChange?.currentPassword, 'old-pass-1');
      expect(repo.lastPasswordChange?.newPassword, 'new-pass-1');
      expect(find.byKey(ProfilePasswordSection.successKey), findsOneWidget);
      expect(find.textContaining('密码已修改'), findsOneWidget);
      expect(find.byKey(ProfilePasswordSection.errorKey), findsNothing);
      expect(session.clearAfterPasswordCalls, 1);
      expect(session.revokeCalls, 0);

      final Iterable<String> leaked = tester
          .widgetList<Text>(find.byType(Text))
          .map((Text text) => text.data ?? '')
          .where(
            (String value) =>
                value.contains('old-pass-1') || value.contains('new-pass-1'),
          );
      expect(leaked, isEmpty);
      // 成功后三个输入框立即清空，界面不留密码内容。
      for (final Key fieldKey in <Key>[
        ProfilePasswordSection.currentFieldKey,
        ProfilePasswordSection.newFieldKey,
        ProfilePasswordSection.confirmFieldKey,
      ]) {
        expect(fieldText(tester, fieldKey), isEmpty);
      }
    });

    testWidgets('改密成功但本机会话清除失败：保留改密成功并要求重新登录', (tester) async {
      final FakeProfileRepository repo = FakeProfileRepository();
      final FakeProfileSession session = FakeProfileSession(
        clearAfterPasswordError: StateError('storage unavailable'),
      );
      await pumpProfile(tester, repository: repo, session: session);
      await openPassword(tester);

      await tester.enterText(
        find.byKey(ProfilePasswordSection.currentFieldKey),
        'old-pass-1',
      );
      await tester.enterText(
        find.byKey(ProfilePasswordSection.newFieldKey),
        'new-pass-1',
      );
      await tester.enterText(
        find.byKey(ProfilePasswordSection.confirmFieldKey),
        'new-pass-1',
      );
      await tester.tap(find.byKey(ProfilePasswordSection.submitButtonKey));
      await tester.pumpAndSettle();

      expect(repo.passwordCalls, 1);
      expect(
        find.byKey(ProfilePasswordSection.reauthRequiredKey),
        findsOneWidget,
      );
      expect(find.byKey(ProfilePasswordSection.successKey), findsNothing);
      expect(find.text('密码已修改，请重新登录'), findsOneWidget);
      expect(session.clearAfterPasswordCalls, 1);
    });

    testWidgets('当前密码核验失败：如实失败、原密码未变更、可修正重试', (tester) async {
      final FakeProfileRepository repo = FakeProfileRepository(
        passwordError: const ProfileFailure(
          ProfileFailureKind.unauthenticated,
          message: '当前密码不正确',
        ),
      );
      final FakeProfileSession session = FakeProfileSession();
      await pumpProfile(tester, repository: repo, session: session);
      await openPassword(tester);

      await tester.enterText(
        find.byKey(ProfilePasswordSection.currentFieldKey),
        'wrong-pass',
      );
      await tester.enterText(
        find.byKey(ProfilePasswordSection.newFieldKey),
        'new-pass-1',
      );
      await tester.enterText(
        find.byKey(ProfilePasswordSection.confirmFieldKey),
        'new-pass-1',
      );
      await tester.tap(find.byKey(ProfilePasswordSection.submitButtonKey));
      await tester.pumpAndSettle();

      expect(find.byKey(ProfilePasswordSection.errorKey), findsOneWidget);
      expect(find.byKey(ProfilePasswordSection.successKey), findsNothing);
      expect(find.text('当前密码核验失败'), findsOneWidget);
      expect(find.textContaining('原密码未变更'), findsOneWidget);
      expect(session.clearAfterPasswordCalls, 0);

      repo.passwordError = null;
      await tester.enterText(
        find.byKey(ProfilePasswordSection.currentFieldKey),
        'old-pass-1',
      );
      await tester.tap(find.byKey(ProfilePasswordSection.submitButtonKey));
      await tester.pumpAndSettle();
      expect(find.byKey(ProfilePasswordSection.successKey), findsOneWidget);
      expect(session.clearAfterPasswordCalls, 1);
    });

    testWidgets('改密页不接刷新手势，返回回到概览', (tester) async {
      await pumpProfile(tester, repository: FakeProfileRepository());
      await openPassword(tester);

      expect(find.byType(PullToRefresh), findsNothing);
      expect(find.byType(PageHeader), findsOneWidget);

      await tapHeaderBack(tester);
      expect(
        find.byKey(ProfileOverviewSection.passwordEntryKey),
        findsOneWidget,
      );
    });
  });

  group('退出登录', () {
    testWidgets('底部危险按钮文案明确，位置在内容底部', (tester) async {
      await pumpProfile(tester, repository: FakeProfileRepository());

      final Finder button = find.byKey(ProfileOverviewSection.logoutButtonKey);
      expect(button, findsOneWidget);

      final PaperButton paper = tester.widget<PaperButton>(button);
      expect(paper.label, '退出登录');
      expect(paper.variant, PaperButtonVariant.danger);
      expect(
        tester.getTopLeft(button).dy,
        greaterThan(
          tester
              .getTopLeft(find.byKey(ProfileOverviewSection.workloadValueKey))
              .dy,
        ),
      );
    });

    testWidgets('点击后弹确认；取消不动凭据、仍保持登录', (tester) async {
      final FakeProfileSession session = FakeProfileSession();
      await pumpProfile(
        tester,
        repository: FakeProfileRepository(),
        session: session,
      );

      await tester.tap(find.byKey(ProfileOverviewSection.logoutButtonKey));
      await tester.pumpAndSettle();
      expect(find.text('退出登录？'), findsOneWidget);
      expect(find.text('取消'), findsOneWidget);
      expect(find.text('确认退出'), findsOneWidget);
      expect(session.calls, isEmpty);

      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();

      expect(find.text('退出登录？'), findsNothing);
      expect(session.calls, isEmpty);
      expect(find.text('张三'), findsWidgets);
    });

    testWidgets('确认退出：先服务端撤销、后本机清理、返回登录页，返回导航不回到已登出页面', (tester) async {
      setSurface(tester, const Size(900, 1600));
      final FakeProfileRepository repo = FakeProfileRepository();
      final FakeProfileSession session = FakeProfileSession();
      final GoRouter router = GoRouter(
        initialLocation: '/profile',
        routes: <RouteBase>[
          GoRoute(
            path: '/profile',
            builder: (BuildContext context, GoRouterState state) =>
                FieldProfilePage(
                  repository: repo,
                  session: session,
                  clock: fixedClock(),
                ),
          ),
          GoRoute(
            path: '/login',
            builder: (BuildContext context, GoRouterState state) =>
                const Scaffold(body: Center(child: Text('登录页'))),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        MaterialApp.router(theme: AppTheme.light(), routerConfig: router),
      );
      await tester.pumpAndSettle();
      expect(find.text('张三'), findsWidgets);

      await tester.tap(find.byKey(ProfileOverviewSection.logoutButtonKey));
      await tester.pumpAndSettle();
      expect(session.calls, isEmpty); // 确认前不动凭据

      await tester.tap(find.text('确认退出'));
      await tester.pumpAndSettle();

      expect(session.calls, <String>['revoke', 'clear']);
      expect(find.text('登录页'), findsOneWidget);
      expect(router.canPop(), isFalse);
      expect(find.text('张三'), findsNothing);
    });

    testWidgets('撤销失败：如实提示、保留登录状态、可重试且重试后完成', (tester) async {
      final FakeProfileSession session = FakeProfileSession(
        revokeError: const BackendUnavailable('退出登录', detail: '诊断细节不该出现'),
      );
      await pumpProfile(
        tester,
        repository: FakeProfileRepository(),
        session: session,
      );

      await tester.tap(find.byKey(ProfileOverviewSection.logoutButtonKey));
      await tester.pumpAndSettle();
      await tester.tap(find.text('确认退出'));
      await tester.pumpAndSettle();

      expect(session.clearCalls, 0);
      expect(find.text('退出未完成'), findsOneWidget);
      expect(find.textContaining('退出没有完成，当前仍处于登录状态'), findsOneWidget);
      // 普通用户文案；诊断 detail 不回显。
      expect(find.textContaining('退出登录暂不可用，请稍后重试'), findsOneWidget);
      expect(find.textContaining('诊断细节不该出现'), findsNothing);
      expect(find.text('张三'), findsWidgets); // 仍是登录状态
      expect(find.byKey(ProfileOverviewSection.logoutRetryKey), findsOneWidget);

      session.revokeError = null;
      await tester.tap(find.byKey(ProfileOverviewSection.logoutRetryKey));
      await tester.pumpAndSettle();

      expect(session.calls, <String>['revoke', 'revoke', 'clear']);
      expect(find.text('已退出登录'), findsOneWidget);
      expect(find.text('张三'), findsNothing); // 上一用户资料不再显示
      expect(find.byKey(ProfileOverviewSection.signInKey), findsOneWidget);
    });

    testWidgets('退出提交中按钮进入提交态并忽略重复点击', (tester) async {
      final FakeProfileSession session = FakeProfileSession();
      session.revokeGate = Completer<void>();
      await pumpProfile(
        tester,
        repository: FakeProfileRepository(),
        session: session,
      );

      await tester.tap(find.byKey(ProfileOverviewSection.logoutButtonKey));
      await tester.pumpAndSettle();
      await tester.tap(find.text('确认退出'));
      await tester.pump();
      await tester.pump();

      expect(find.text('正在退出'), findsOneWidget);
      // 提交中按钮被禁用：界面层面不接受第二次提交。
      expect(
        tester
            .widget<PaperButton>(
              find.byKey(ProfileOverviewSection.logoutButtonKey),
            )
            .onPressed,
        isNull,
      );
      expect(session.revokeCalls, 1);

      session.revokeGate!.complete();
      await tester.pumpAndSettle();
      expect(session.clearCalls, 1);
      expect(session.revokeCalls, 1);
    });

    testWidgets('运行时会话：未注入 session 时从外壳依赖解析并完成退出', (tester) async {
      setSurface(tester, const Size(900, 1600));
      final FakeProfileRepository repo = FakeProfileRepository();
      final FakeProfileSession runtimeSession = FakeProfileSession();

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: FieldPageDependenciesScope(
            // 真实外壳这里放的是会话控制器上的适配器（服务端撤销 + 清本端凭据）。
            dependencies: FieldPageDependencies(profileSession: runtimeSession),
            child: FieldProfilePage(repository: repo, clock: fixedClock()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('张三'), findsWidgets);

      await tester.tap(find.byKey(ProfileOverviewSection.logoutButtonKey));
      await tester.pumpAndSettle();
      await tester.tap(find.text('确认退出'));
      await tester.pumpAndSettle();

      expect(runtimeSession.calls, <String>['revoke', 'clear']);
      expect(find.text('已退出登录'), findsOneWidget);
    });

    testWidgets('显式注入的 session 优先于运行时依赖', (tester) async {
      setSurface(tester, const Size(900, 1600));
      final FakeProfileSession injected = FakeProfileSession();
      final FakeProfileSession runtimeSession = FakeProfileSession();

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: FieldPageDependenciesScope(
            dependencies: FieldPageDependencies(profileSession: runtimeSession),
            child: FieldProfilePage(
              repository: FakeProfileRepository(),
              session: injected,
              clock: fixedClock(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(ProfileOverviewSection.logoutButtonKey));
      await tester.pumpAndSettle();
      await tester.tap(find.text('确认退出'));
      await tester.pumpAndSettle();

      expect(injected.calls, <String>['revoke', 'clear']);
      expect(runtimeSession.calls, isEmpty);
    });
  });

  group('用户可见文案：不泄漏实现与契约细节', () {
    testWidgets('数据源不可用时打开修改资料/修改密码：普通文案且无泄漏', (tester) async {
      await pumpProfile(tester); // 不注入 → 显式失败（当前生产默认）

      await openEdit(tester);
      expectNoImplementationLeak(tester, state: '修改资料（数据源不可用）');

      await tester.enterText(
        find.byKey(ProfileEditSection.emailFieldKey),
        'zhangsan@example.com',
      );
      await tester.tap(find.byKey(ProfileEditSection.saveButtonKey));
      await tester.pumpAndSettle();
      expect(find.textContaining('保存本人资料暂不可用，请稍后重试'), findsOneWidget);
      expect(find.byKey(ProfileEditSection.saveSuccessKey), findsNothing);
      expectNoImplementationLeak(tester, state: '保存失败');

      await tapHeaderBack(tester);
      await openPassword(tester);
      await tester.enterText(
        find.byKey(ProfilePasswordSection.currentFieldKey),
        'old-pass',
      );
      await tester.enterText(
        find.byKey(ProfilePasswordSection.newFieldKey),
        'new-pass',
      );
      await tester.enterText(
        find.byKey(ProfilePasswordSection.confirmFieldKey),
        'new-pass',
      );
      await tester.tap(find.byKey(ProfilePasswordSection.submitButtonKey));
      await tester.pumpAndSettle();
      expect(find.textContaining('修改本人密码暂不可用，请稍后重试'), findsOneWidget);
      expect(find.byKey(ProfilePasswordSection.successKey), findsNothing);
      expectNoImplementationLeak(tester, state: '改密失败');
    });

    testWidgets('退出确认与退出失败：文案普通，诊断 detail 不回显', (tester) async {
      final FakeProfileSession session = FakeProfileSession(
        revokeError: const BackendUnavailable('退出登录', detail: '诊断细节不该出现'),
      );
      await pumpProfile(
        tester,
        repository: FakeProfileRepository(),
        session: session,
      );

      await tester.tap(find.byKey(ProfileOverviewSection.logoutButtonKey));
      await tester.pumpAndSettle();
      expect(find.text('退出登录？'), findsOneWidget);
      expectNoImplementationLeak(tester, state: '退出确认对话框');

      await tester.tap(find.text('确认退出'));
      await tester.pumpAndSettle();
      expect(find.text('退出未完成'), findsOneWidget);
      expect(find.textContaining('诊断细节不该出现'), findsNothing);
      expectNoImplementationLeak(tester, state: '退出失败');
    });

    testWidgets('服务端字段错误与服务端文案同样按用户语言呈现', (tester) async {
      final FakeProfileRepository repo = FakeProfileRepository(
        updateError: const ProfileFailure(
          ProfileFailureKind.validation,
          message: '请检查电话号码',
          fieldErrors: <String, String>{'phone': '号码格式不正确'},
        ),
      );
      await pumpProfile(tester, repository: repo);
      await openEdit(tester);
      await tester.tap(find.byKey(ProfileEditSection.saveButtonKey));
      await tester.pumpAndSettle();

      expect(find.text('号码格式不正确'), findsOneWidget);
      expect(find.textContaining('请检查电话号码'), findsOneWidget);
      expectNoImplementationLeak(tester, state: '服务端字段错误');
    });
  });

  group('主题、字号与小屏', () {
    testWidgets('深色主题 + 1.3 字号仍完整呈现真实数据，无溢出异常', (tester) async {
      final FakeProfileRepository repo = FakeProfileRepository(
        stats: ProfileMonthlyStats.of(
          month: february,
          savedDays: <int>[3, 5, 6],
          referencedTaskIds: <String>['t-1'],
        ),
      );
      await pumpProfile(
        tester,
        repository: repo,
        theme: AppTheme.dark(),
        textScale: 1.3,
      );

      expect(tester.takeException(), isNull);
      expect(find.text('张三'), findsWidgets);
      expect(workloadValue(tester).data, '1');
      expect(find.text('本月已保存 3 天（共 28 天）'), findsOneWidget);
    });

    testWidgets('360x720 小屏：内容不溢出，滚动后退出入口仍可达', (tester) async {
      await pumpProfile(
        tester,
        repository: FakeProfileRepository(),
        surface: const Size(360, 720),
      );

      expect(tester.takeException(), isNull);
      expect(find.text('张三'), findsWidgets);

      await tester.drag(
        find.byKey(ProfileOverviewSection.scrollKey),
        const Offset(0, -600),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(ProfileOverviewSection.logoutButtonKey),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  });
}
