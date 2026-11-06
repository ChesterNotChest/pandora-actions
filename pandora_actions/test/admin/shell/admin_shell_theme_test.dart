import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/shell/admin_long_text.dart';
import 'package:pandora_actions/admin/shell/admin_nav_rail.dart';
import 'package:pandora_actions/admin/shell/admin_routes.dart';
import 'package:pandora_actions/admin/shell/admin_session.dart';
import 'package:pandora_actions/admin/shell/admin_shell.dart';
import 'package:pandora_actions/admin/shell/admin_work_area.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';

/// 管理端外壳的浅深色回归：
/// - 浅色保持参考图取色；
/// - 深色导航、选中项、账户区与工作区不再串入浅色硬编码；
/// - 不同窗口宽度下仍保留左导航、工作区和账户区。
void main() {
  testWidgets('浅色导航与账户区保持参考图取色', (WidgetTester tester) async {
    await _pumpRail(tester, Brightness.light);

    final BuildContext context = tester.element(
      find.byKey(AdminNavRail.surfaceKey),
    );
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final Container surface = tester.widget<Container>(
      find.byKey(AdminNavRail.surfaceKey),
    );
    expect(surface.color, AdminNavRail.lightSurface);

    final Material selected = _selectedTileMaterial(tester);
    expect(selected.color, AdminNavRail.lightSelectedSurface);
    expect(_selectedLabelColor(tester), scheme.onPrimaryContainer);
    expect(_selectedMarkerColor(tester), AdminNavRail.lightSelectedMarker);

    final Text logoSubtitle = tester.widget<Text>(find.text('ACTIONS / ADMIN'));
    expect(logoSubtitle.style?.color, AdminNavRail.lightLogoMuted);

    final Container account = tester.widget<Container>(
      find.byKey(AdminSessionFooter.accountCardKey),
    );
    final BoxDecoration accountDecoration =
        account.decoration! as BoxDecoration;
    expect(accountDecoration.color, Colors.white);
    expect(
      (accountDecoration.border! as Border).top.color,
      const Color(0xFFE5EDF6),
    );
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
      isNot(AdminNavRail.lightSurface),
      reason: '深色导航不得复用浅色底色',
    );
    expect(surfaceColor.computeLuminance(), lessThan(0.05));

    final Material selected = _selectedTileMaterial(tester);
    final Color selectedBackground = selected.color!;
    expect(selectedBackground, scheme.primaryContainer);
    expect(
      selectedBackground,
      isNot(AdminNavRail.lightSelectedSurface),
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

  testWidgets('深色工作区渐变使用深色层级且固定外壳文字可读', (WidgetTester tester) async {
    await _pumpWorkArea(tester, Brightness.dark);

    final LinearGradient gradient = _workAreaGradient(tester);
    expect(gradient.colors, hasLength(3));
    expect(
      gradient.colors,
      isNot(<Color>[
        const Color(0xFFDCEFFA),
        const Color(0xFFEFF5F8),
        const Color(0xFFFFF7E8),
      ]),
      reason: '深色工作区不得沿用浅色参考图渐变',
    );
    for (final Color color in gradient.colors) {
      expect(
        color.computeLuminance(),
        lessThan(0.05),
        reason: '深色工作区渐变不得出现浅色段落',
      );
    }
    // 面包屑与页脚使用同一主题角色，检查工作区两端的对比度。
    final Color muted = AppTheme.dark().colorScheme.onSurfaceVariant;
    _expectReadable(muted, gradient.colors.first, '工作区左上面包屑');
    _expectReadable(muted, gradient.colors.last, '工作区右下页脚');
  });

  testWidgets('浅色工作区保持参考图渐变', (WidgetTester tester) async {
    await _pumpWorkArea(tester, Brightness.light);

    final LinearGradient gradient = _workAreaGradient(tester);
    expect(gradient.colors, <Color>[
      const Color(0xFFDCEFFA),
      const Color(0xFFEFF5F8),
      const Color(0xFFFFF7E8),
    ]);
  });

  testWidgets('窄屏、常规与宽屏下浅深色均不溢出且账户区可见', (WidgetTester tester) async {
    const List<(Size, double)> windows = <(Size, double)>[
      (Size(720, 640), 1.0),
      (Size(720, 640), 1.3),
      (Size(959, 720), 1.0),
      (Size(960, 720), 1.0),
      (Size(1024, 768), 1.0),
      (Size(1366, 900), 1.0),
    ];
    for (final Brightness brightness in Brightness.values) {
      for (final (Size size, double textScale) in windows) {
        await _pumpShell(
          tester,
          brightness: brightness,
          size: size,
          textScale: textScale,
        );

        final Rect rail = tester.getRect(find.byType(AdminNavRail));
        final Rect work = tester.getRect(find.byType(AdminWorkArea));
        expect(
          rail.width,
          size.width < AdminShell.narrowBreakpoint
              ? AdminNavRail.narrowWidth
              : AdminNavRail.expandedWidth,
          reason: '$brightness $size 导航宽度不符合窗口档位',
        );
        expect(rail.left, 0);
        expect(rail.right, lessThanOrEqualTo(work.left + 0.01));
        expect(work.right, lessThanOrEqualTo(size.width + 0.01));
        expect(work.bottom, lessThanOrEqualTo(size.height + 0.01));
        expect(
          find.byKey(AdminSessionFooter.accountCardKey),
          findsOneWidget,
          reason: '$brightness $size 缺少账户区',
        );
        expect(
          find.byKey(AdminSessionFooter.logoutButtonKey),
          findsOneWidget,
          reason: '$brightness $size 缺少登出入口',
        );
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
          of: find.byKey(const ValueKey<String>('admin-nav-home')),
          matching: find.byType(Material),
        )
        .first,
  );
}

Color _selectedLabelColor(WidgetTester tester) {
  return tester
      .widget<Text>(
        find.descendant(
          of: find.byKey(const ValueKey<String>('admin-nav-home')),
          matching: find.text('首页'),
        ),
      )
      .style!
      .color!;
}

Color _selectedMarkerColor(WidgetTester tester) {
  final Container marker = tester.widget<Container>(
    find
        .descendant(
          of: find.byKey(const ValueKey<String>('admin-nav-home')),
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

LinearGradient _workAreaGradient(WidgetTester tester) {
  final Finder containerFinder = find
      .descendant(
        of: find.byType(AdminWorkArea),
        matching: find.byType(Container),
      )
      .first;
  final Container container = tester.widget<Container>(containerFinder);
  final BoxDecoration decoration = container.decoration! as BoxDecoration;
  return decoration.gradient! as LinearGradient;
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
            child: AdminNavRail(location: AdminRoutes.home, onSelect: (_) {}),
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
}) async {
  _setViewport(tester, size);
  await tester.pumpWidget(
    _ThemeHost(
      brightness: brightness,
      session: _FakeSession(),
      textScale: textScale,
      child: AdminShell(
        location: AdminRoutes.home,
        onNavigate: (_) {},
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
