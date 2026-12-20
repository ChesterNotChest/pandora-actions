import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/admin_app.dart';
import 'package:pandora_actions/admin/features/personnel/employee_contract_models.dart';
import 'package:pandora_actions/admin/features/personnel/widgets/personnel_list_view.dart';
import 'package:pandora_actions/admin/pages/admin_personnel_page.dart';
import 'package:pandora_actions/admin/shell/admin_page_bindings.dart';
import 'package:pandora_actions/core/theme/visual_brightness.dart';

import 'support/admin_shell_test_support.dart';
import '../personnel/support/fake_employee_contract_repository.dart';
import '../personnel/support/fake_personnel_repository.dart';

import 'package:pandora_actions/admin/shell/admin_long_text.dart';
import 'package:pandora_actions/admin/shell/admin_nav_rail.dart';
import 'package:pandora_actions/admin/shell/admin_routes.dart';
import 'package:pandora_actions/admin/shell/admin_session.dart';
import 'package:pandora_actions/admin/shell/admin_shell.dart';
import 'package:pandora_actions/admin/shell/admin_work_area.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

/// 管理端外壳的浅深色回归：
/// - 浅色保持参考图取色；
/// - 深色导航、选中项、账户区与工作区不再串入浅色硬编码；
/// - 不同窗口宽度下仍保留左导航、工作区和账户区。
void main() {
  testWidgets('已准入用户可见并可用 · 管理端没有风格切换', (tester) async {
    for (final position in AdminPosition.values) {
      final session = admittedSession(position: position);
      final before = session.snapshot.value;
      await pumpAdminApp(tester, session: session);
      final toggle = find.byKey(AdminSessionFooter.brightnessButtonKey);
      final ctx = tester.element(find.byType(ShellTestPage));
      final brightness = Theme.of(ctx).brightness;
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(Theme.of(ctx).brightness, isNot(brightness));
      expect(Theme.of(ctx).extension<CheerfulSkin>(), isNull);
      expect(find.textContaining('风格'), findsNothing);
      expect(
        find.byWidgetPredicate((w) => w is PaperButton && w.cartoon),
        findsNothing,
      );
      expect(session.snapshot.value, same(before));
      expect(find.text('职位：${position.label}'), findsOneWidget);
    }
  });
  testWidgets('加载、登录、准备和工作区主题连贯', (tester) async {
    final brightness = VisualBrightnessController(VisualBrightness.dark);
    addTearDown(brightness.dispose);
    final session = FakeAdminSessionPort(
      initial: AdminSessionSnapshot.signedOut,
    );
    final preparation = FakeAdminWorkspacePreparation(ready: false);
    await tester.pumpWidget(
      AdminApp(
        session: session,
        preparation: preparation,
        bindings: shellTestBindings(),
        visualBrightness: brightness,
        loginBuilder: (_) => const Text('共享登录'),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      Theme.of(tester.element(find.text('共享登录'))).brightness,
      Brightness.dark,
    );
    session.emit(admittedSession().snapshot.value);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      Theme.of(tester.element(find.text('正在准备工作区'))).brightness,
      Brightness.dark,
    );
    brightness.value = VisualBrightness.light;
    preparation.setReady(true);
    await tester.pumpAndSettle();
    expect(
      AppTheme.colors(tester.element(find.byType(ShellTestPage))),
      AppColors.adminLight,
    );
  });
  testWidgets('切换明暗保留页面状态 · 切换明暗保留人员查询和合同草稿且不重读', (tester) async {
    tester.view.physicalSize = const Size(1600, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final brightness = VisualBrightnessController(VisualBrightness.light);
    addTearDown(brightness.dispose);
    final people = FakePersonnelRepository(
      records: [
        testPersonnel(id: '1', name: '张三'),
        testPersonnel(id: '2', name: '张三乙'),
      ],
    );
    final contract = contractFixture(contractId: 7, contractNo: 'HT-007');
    final contracts = FakeEmployeeContractRepository(
      pages: {
        0: pageFixture(items: [contract], page: 0, defaultContractId: 7),
      },
      contracts: {7: contract},
      reminders: EmployeeContractReminderPage(
        asOfDate: DateTime(2026, 6, 1),
        items: const [],
      ),
    );
    final session = admittedSession();
    await tester.pumpWidget(
      AdminApp(
        session: session,
        visualBrightness: brightness,
        initialLocation: AdminRoutes.personnel,
        preparation: FakeAdminWorkspacePreparation(),
        bindings: AdminPageBindings(
          personnel: (context, state) => AdminPersonnelPage(
            repository: people,
            viewer: adminViewer,
            contractRepository: contracts,
            pageSize: 1,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('personnel-search')), '张三');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(people.listQueries.last.keyword, '张三');
    final list = tester.widget<PersonnelListView>(
      find.byType(PersonnelListView),
    );
    await list.controller.loadMore();
    await tester.pumpAndSettle();
    expect(list.controller.paged.items.map((p) => p.id), ['1', '2']);
    await tester.tap(find.text('管理合同').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('employee-contract-create')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('employee-contract-no')),
      '草稿-123',
    );
    final listCalls = people.listCallCount;
    final contractCalls = contracts.listCallCount;
    final reminderCalls = contracts.remindersCallCount;

    await tester.tap(find.byKey(AdminSessionFooter.brightnessButtonKey));
    await tester.pumpAndSettle();
    expect(brightness.value, VisualBrightness.dark);
    expect(
      tester
          .widget<PaperTextField>(find.byKey(const Key('personnel-search')))
          .controller!
          .text,
      '张三',
    );
    expect(
      tester
          .widget<TextFormField>(
            find.descendant(
              of: find.byKey(const Key('employee-contract-no')),
              matching: find.byType(TextFormField),
            ),
          )
          .controller!
          .text,
      '草稿-123',
    );
    expect(people.listCallCount, listCalls);
    expect(list.controller.paged.items.map((p) => p.id), ['1', '2']);
    expect(contracts.listCallCount, contractCalls);
    expect(contracts.remindersCallCount, reminderCalls);
    expect(session.logoutCalls, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('登出与明暗切换同行常驻', (tester) async {
    tester.view.physicalSize = const Size(720, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final brightness = VisualBrightnessController(VisualBrightness.light);
    addTearDown(brightness.dispose);
    final session = admittedSession();
    await tester.pumpWidget(
      AdminApp(
        session: session,
        bindings: shellTestBindings(),
        preparation: FakeAdminWorkspacePreparation(),
        visualBrightness: brightness,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey<String>('admin-open-navigation')),
    );
    await tester.pumpAndSettle();
    final switcher = find.byKey(AdminSessionFooter.brightnessButtonKey);
    final logout = find.byKey(AdminSessionFooter.logoutButtonKey);
    expect(switcher, findsOneWidget);
    expect(tester.widget<PaperButton>(switcher).label, '夜间');
    expect(tester.widget<PaperButton>(logout).expand, isTrue);
    expect(tester.widget<PaperButton>(switcher).cartoon, isFalse);
    expect(tester.widget<PaperButton>(logout).cartoon, isFalse);
    expect(tester.getSize(find.byType(AdminNavRail)).width, 200);
    for (final button in [logout, switcher]) {
      expect(tester.getSize(button).height, greaterThanOrEqualTo(44));
      final surface = find.descendant(
        of: button,
        matching: find.byType(AnimatedContainer),
      );
      expect(tester.getSize(surface).height, 28);
    }
    expect(
      tester.getRect(logout).center.dy,
      tester.getRect(switcher).center.dy,
    );
    expect(find.byType(Switch), findsNothing);
    expect(find.text('卡通'), findsNothing);
    expect(find.text('办公'), findsNothing);
    expect(find.text('测试页面：目标'), findsOneWidget);
    expect(
      tester.getRect(logout).right,
      lessThanOrEqualTo(tester.getRect(switcher).left),
    );
    await tester.tap(switcher);
    await tester.pumpAndSettle();
    expect(brightness.value, VisualBrightness.dark);
    expect(tester.widget<PaperButton>(switcher).label, '白天');
    expect(
      Theme.of(tester.element(find.text('测试页面：目标'))).brightness,
      Brightness.dark,
    );
    expect(find.text('测试页面：目标'), findsOneWidget);
    expect(session.logoutCalls, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('窄窗口导航选择后关闭抽屉并进入目标', (tester) async {
    String? selected;
    await _pumpShell(
      tester,
      brightness: Brightness.light,
      size: const Size(720, 640),
      textScale: 1,
      onNavigate: (path) => selected = path,
    );
    final navigation = find.byKey(
      const ValueKey<String>('admin-open-navigation'),
    );
    expect(tester.widget<PaperIconButton>(navigation).semanticLabel, '打开导航');
    expect(tester.getSize(navigation).width, greaterThanOrEqualTo(44));
    expect(tester.getSize(navigation).height, greaterThanOrEqualTo(44));
    await tester.tap(
      find.byKey(const ValueKey<String>('admin-open-navigation')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('admin-nav-personnel')));
    await tester.pumpAndSettle();
    expect(selected, AdminRoutes.personnel);
    expect(find.byKey(AdminNavRail.surfaceKey), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('浅色导航与账户区保持参考图取色', (WidgetTester tester) async {
    await _pumpRail(tester, Brightness.light);

    final BuildContext context = tester.element(
      find.byKey(AdminNavRail.surfaceKey),
    );
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final Container surface = tester.widget<Container>(
      find.byKey(AdminNavRail.surfaceKey),
    );
    expect(surface.color, const Color(0xFFF4F4F4));

    final Material selected = _selectedTileMaterial(tester);
    expect(selected.color, const Color(0xFF111111));
    expect(_selectedLabelColor(tester), scheme.onPrimary);
    expect(_selectedMarkerColor(tester), Colors.transparent);

    final Text logoSubtitle = tester.widget<Text>(find.text('ACTIONS / ADMIN'));
    expect(logoSubtitle.style?.color, scheme.onSurfaceVariant);

    final Container account = tester.widget<Container>(
      find.byKey(AdminSessionFooter.accountCardKey),
    );
    final BoxDecoration accountDecoration =
        account.decoration! as BoxDecoration;
    expect(accountDecoration.color, surface.color);
    expect(accountDecoration.border, isNull);
    expect(accountDecoration.borderRadius, BorderRadius.zero);
    final AdminOverflowText accountText = _accountText(tester);
    expect(accountText.style?.color, scheme.onSurfaceVariant);
  });

  testWidgets('深色导航、选中项与账户区使用深色角色且文字对比度达标', (WidgetTester tester) async {
    await _pumpRail(tester, Brightness.dark);

    final BuildContext context = tester.element(
      find.byKey(AdminNavRail.surfaceKey),
    );
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final Color surfaceColor = tester
        .widget<Container>(find.byKey(AdminNavRail.surfaceKey))
        .color!;
    expect(surfaceColor, scheme.surfaceContainerLowest);
    expect(
      surfaceColor,
      isNot(const Color(0xFFF4F4F4)),
      reason: '深色导航不得复用浅色底色',
    );
    expect(surfaceColor.computeLuminance(), lessThan(0.05));

    final Material selected = _selectedTileMaterial(tester);
    final Color selectedBackground = selected.color!;
    expect(selectedBackground, scheme.primaryContainer);
    expect(selected.borderRadius, BorderRadius.zero);
    expect(
      selectedBackground,
      isNot(const Color(0xFF111111)),
      reason: '深色选中项不得复用浅色选中底',
    );
    _expectReadable(
      _selectedLabelColor(tester),
      selectedBackground,
      '深色选中导航文字',
    );
    final Color marker = _selectedMarkerColor(tester);
    expect(marker, scheme.onPrimaryContainer);
    expect(
      _contrastRatio(marker, selectedBackground),
      greaterThanOrEqualTo(3.0),
      reason: '深色选中标记与选中底对比度不足 3:1',
    );

    final Text logoSubtitle = tester.widget<Text>(find.text('ACTIONS / ADMIN'));
    expect(logoSubtitle.style?.color, scheme.onSurfaceVariant);
    _expectReadable(logoSubtitle.style!.color!, surfaceColor, '深色品牌副标题');

    final Text groupLabel = tester.widget<Text>(find.text('概览'));
    expect(groupLabel.style?.color, scheme.onSurfaceVariant);
    _expectReadable(groupLabel.style!.color!, surfaceColor, '深色导航分组');

    final Text unselectedLabel = tester.widget<Text>(
      find.descendant(
        of: find.byKey(const ValueKey<String>('admin-nav-personnel')),
        matching: find.text('人员管理'),
      ),
    );
    expect(unselectedLabel.style?.color, scheme.onSurface);
    _expectReadable(unselectedLabel.style!.color!, surfaceColor, '深色未选中导航');

    final Finder accountFinder = find.byKey(AdminSessionFooter.accountCardKey);
    final Container account = tester.widget<Container>(accountFinder);
    final BoxDecoration accountDecoration =
        account.decoration! as BoxDecoration;
    final Color accountColor = accountDecoration.color!;
    expect(accountColor, scheme.surface);
    expect(accountDecoration.borderRadius, BorderRadius.zero);
    expect(accountColor, isNot(Colors.white), reason: '深色账户区不得使用白底');
    expect(
      (accountDecoration.border! as Border).top.color,
      scheme.outlineVariant,
    );

    final AdminOverflowText accountText = _accountText(tester);
    expect(accountText.style?.color, scheme.onSurfaceVariant);
    _expectReadable(accountText.style!.color!, accountColor, '深色账户区文字');

    final Icon accountIcon = tester.widget<Icon>(
      find.descendant(
        of: accountFinder,
        matching: find.byIcon(Icons.person_outline),
      ),
    );
    expect(accountIcon.color, scheme.onSurfaceVariant);
    _expectReadable(accountIcon.color!, accountColor, '深色账户区图标');
  });

  testWidgets('深色工作区使用可读的中性色背景', (tester) async {
    await _pumpWorkArea(tester, Brightness.dark);
    final color = _workAreaColor(tester);
    expect(color.computeLuminance(), lessThan(0.05));
    _expectReadable(
      AppTheme.dark().colorScheme.onSurfaceVariant,
      color,
      '工作区文字',
    );
  });

  testWidgets('浅色工作区使用平实中性色背景', (tester) async {
    await _pumpWorkArea(tester, Brightness.light);
    expect(_workAreaColor(tester), const Color(0xFFFFFFFF));
  });

  testWidgets('窄屏、常规与宽屏下浅深色均不溢出且账户区可见', (WidgetTester tester) async {
    const List<(Size, double)> windows = <(Size, double)>[
      (Size(720, 640), 1.0),
      (Size(720, 640), 1.3),
      (Size(720, 640), 2.0),
      (Size(800, 600), 1.0),
      (Size(959, 720), 1.0),
      (Size(960, 720), 1.0),
      (Size(1024, 768), 1.0),
      (Size(1366, 900), 1.0),
      (Size(1440, 900), 1.0),
    ];
    for (final Brightness brightness in Brightness.values) {
      for (final (Size size, double textScale) in windows) {
        await _pumpShell(
          tester,
          brightness: brightness,
          size: size,
          textScale: textScale,
        );

        final Rect work = tester.getRect(find.byType(AdminWorkArea));
        expect(work.right, lessThanOrEqualTo(size.width + 0.01));
        expect(work.bottom, lessThanOrEqualTo(size.height + 0.01));
        if (size.width < 760) {
          expect(
            find.byKey(const ValueKey<String>('admin-open-navigation')),
            findsOneWidget,
          );
          await tester.tap(
            find.byKey(const ValueKey<String>('admin-open-navigation')),
          );
          await tester.pumpAndSettle();
          expect(find.byType(AdminNavRail), findsOneWidget);
        } else {
          final Rect rail = tester.getRect(find.byType(AdminNavRail));
          expect(
            rail.width,
            size.width < AdminShell.narrowBreakpoint
                ? AdminNavRail.narrowWidth
                : AdminNavRail.expandedWidth,
          );
          expect(rail.right, lessThanOrEqualTo(work.left + 0.01));
        }
        expect(find.byKey(AdminSessionFooter.accountCardKey), findsOneWidget);
        expect(find.byKey(AdminSessionFooter.logoutButtonKey), findsOneWidget);
        expect(
          tester.takeException(),
          isNull,
          reason: '$brightness $size scale=$textScale 不应有布局异常',
        );
      }
    }
  });

  testWidgets('极小窗口与大字号可通过双向滚动访问外壳', (tester) async {
    await _pumpShell(
      tester,
      brightness: Brightness.dark,
      size: const Size(320, 240),
      textScale: 2,
    );
    expect(
      find.byKey(const ValueKey<String>('admin-shell-vertical-scroll')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('admin-shell-horizontal-scroll')),
      findsOneWidget,
    );
    final vertical = tester.state<ScrollableState>(
      find
          .descendant(
            of: find.byKey(
              const ValueKey<String>('admin-shell-vertical-scroll'),
            ),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    final horizontal = tester.state<ScrollableState>(
      find
          .descendant(
            of: find.byKey(
              const ValueKey<String>('admin-shell-horizontal-scroll'),
            ),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(vertical.position.maxScrollExtent, greaterThan(0));
    expect(horizontal.position.maxScrollExtent, greaterThan(0));
    expect(tester.takeException(), isNull);
  });
}

Material _selectedTileMaterial(WidgetTester tester) {
  return tester.widget<Material>(
    find
        .descendant(
          of: find.byKey(const ValueKey<String>('admin-nav-goals')),
          matching: find.byType(Material),
        )
        .first,
  );
}

Color _selectedLabelColor(WidgetTester tester) {
  return tester
      .widget<Text>(
        find.descendant(
          of: find.byKey(const ValueKey<String>('admin-nav-goals')),
          matching: find.text('目标管理'),
        ),
      )
      .style!
      .color!;
}

Color _selectedMarkerColor(WidgetTester tester) {
  final Container marker = tester.widget<Container>(
    find
        .descendant(
          of: find.byKey(const ValueKey<String>('admin-nav-goals')),
          matching: find.byType(Container),
        )
        .first,
  );
  return (marker.decoration! as BoxDecoration).color!;
}

AdminOverflowText _accountText(WidgetTester tester) {
  return tester.widget<AdminOverflowText>(
    find.descendant(
      of: find.byKey(AdminSessionFooter.accountCardKey),
      matching: find.byType(AdminOverflowText),
    ),
  );
}

Color _workAreaColor(WidgetTester tester) {
  final container = tester.widget<Container>(
    find
        .descendant(
          of: find.byType(AdminWorkArea),
          matching: find.byType(Container),
        )
        .first,
  );
  return container.color!;
}

Future<void> _pumpRail(WidgetTester tester, Brightness brightness) async {
  _setViewport(tester, const Size(800, 800));
  await tester.pumpWidget(
    _ThemeHost(
      brightness: brightness,
      session: _FakeSession(),
      child: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: AdminNavRail.expandedWidth,
            height: 800,
            child: AdminNavRail(location: AdminRoutes.goals, onSelect: (_) {}),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _pumpWorkArea(WidgetTester tester, Brightness brightness) async {
  _setViewport(tester, const Size(800, 800));
  await tester.pumpWidget(
    _ThemeHost(
      brightness: brightness,
      session: _FakeSession(),
      child: Scaffold(
        body: AdminWorkArea(padding: EdgeInsets.zero, child: const Text('工作区')),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _pumpShell(
  WidgetTester tester, {
  required Brightness brightness,
  required Size size,
  required double textScale,
  ValueChanged<String>? onNavigate,
}) async {
  _setViewport(tester, size);
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpWidget(
    _ThemeHost(
      brightness: brightness,
      session: _FakeSession(),
      textScale: textScale,
      child: AdminShell(
        location: AdminRoutes.goals,
        onNavigate: onNavigate ?? (_) {},
        child: const SizedBox.expand(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void _setViewport(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void _expectReadable(Color foreground, Color background, String label) {
  final double ratio = _contrastRatio(foreground, background);
  expect(
    ratio,
    greaterThanOrEqualTo(4.5),
    reason: '$label 对比度 ${ratio.toStringAsFixed(2)}:1 低于 4.5:1',
  );
}

double _contrastRatio(Color foreground, Color background) {
  final double light = math.max(
    foreground.computeLuminance(),
    background.computeLuminance(),
  );
  final double dark = math.min(
    foreground.computeLuminance(),
    background.computeLuminance(),
  );
  return (light + 0.05) / (dark + 0.05);
}

ThemeData _themeFor(Brightness brightness) {
  return brightness == Brightness.light
      ? AppTheme.of(Brightness.light, palette: AppColors.adminLight)
      : AppTheme.dark();
}

class _ThemeHost extends StatefulWidget {
  const _ThemeHost({
    required this.brightness,
    required this.session,
    required this.child,
    this.textScale = 1,
  });

  final Brightness brightness;
  final AdminSessionPort session;
  final Widget child;
  final double textScale;

  @override
  State<_ThemeHost> createState() => _ThemeHostState();
}

class _ThemeHostState extends State<_ThemeHost> {
  late final AdminAccessGuard _guard = AdminAccessGuard(widget.session);

  @override
  void dispose() {
    _guard.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: _themeFor(widget.brightness),
      builder: (BuildContext context, Widget? child) {
        return MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(widget.textScale)),
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: AdminSessionScope(
        session: widget.session,
        guard: _guard,
        child: widget.child,
      ),
    );
  }
}

class _FakeSession implements AdminSessionPort, AdminLogoutPort {
  _FakeSession()
    : _snapshot = ValueNotifier<AdminSessionSnapshot>(
        const AdminSessionSnapshot(
          status: AdminAdmissionStatus.admitted,
          principal: AdminPrincipal(
            userId: 'u-admin-theme',
            displayName: '安管·管理员甲',
            position: AdminPosition.administrator,
          ),
        ),
      );

  final ValueNotifier<AdminSessionSnapshot> _snapshot;

  @override
  ValueListenable<AdminSessionSnapshot> get snapshot => _snapshot;

  @override
  Future<AdminSessionSnapshot> refreshAdmission() async => _snapshot.value;

  @override
  Future<void> reportAdmissionDenied(AdminDenialReason reason) async {
    _snapshot.value = AdminSessionSnapshot.deniedBy(
      reason,
      principal: _snapshot.value.principal,
    );
  }

  @override
  Future<void> clearAdminSession() async {
    _snapshot.value = AdminSessionSnapshot.signedOut;
  }

  @override
  Future<bool> logout() async => true;
}
