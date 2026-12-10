import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/home/admin_home_controller.dart';
import 'package:pandora_actions/admin/features/home/admin_home_models.dart';
import 'package:pandora_actions/admin/features/home/admin_home_repository.dart';
import 'package:pandora_actions/admin/features/home/widgets/journal_wall_card.dart';
import 'package:pandora_actions/admin/features/home/widgets/journal_wall_grid.dart';
import 'package:pandora_actions/admin/features/home/widgets/metric_card.dart';
import 'package:pandora_actions/admin/pages/admin_home_page.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_density.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import 'fake_admin_home_repository.dart';

/// 固定业务日期时钟：2026-09-01 11:00（东八区）。
DateTime _clock() => DateTime.utc(2026, 9, 1, 3);

const List<String> _metricLabels = <String>['在岗人数', '部门数', '团队数', '目标数', '绿墙'];

Widget _page(AdminHomeRepository repository) => MaterialApp(
  theme: AppTheme.light(),
  home: AdminHomePage(repository: repository, clock: _clock),
);

/// 推进若干帧。刻意不用 `pumpAndSettle`：读取中/刷新中带常驻进度动画，
/// 而本页的断言关注的是「此刻呈现了什么」。
Future<void> _pumpFrames(WidgetTester tester, {int frames = 6}) async {
  for (int i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

Finder _cardOf(String label) =>
    find.ancestor(of: find.text(label), matching: find.byType(MetricCard));

/// 取某项指标所在区域：计数卡按名称定位，绿墙定位到绿墙卡。
Finder _regionOf(String label) =>
    label == '绿墙' ? find.byType(JournalWallCard) : _cardOf(label);

/// 状态文字必须按**区域**断言：正文里出现同名词汇（口径说明等）不应影响
/// 「本区域此刻是什么状态」的结论，也不用全文匹配代替局部定位。
void _expectNoStateInAnyRegion(String text) {
  for (final String label in _metricLabels) {
    expect(
      find.descendant(of: _regionOf(label), matching: find.text(text)),
      findsNothing,
      reason: '$label区域不应出现「$text」',
    );
  }
}

/// 五个区域都应出现某条状态文字（同样只在该区域内查找）。
void _expectStateInAllRegions(String text) {
  for (final String label in _metricLabels) {
    expect(
      find.descendant(of: _regionOf(label), matching: find.text(text)),
      findsOneWidget,
      reason: '$label区域应出现「$text」',
    );
  }
}

/// 直接读某个指标区域的异步阶段：比文字匹配更精确地表达「此刻是什么状态」。
AsyncPhase _phaseOfRegion(WidgetTester tester, String label) {
  final Finder region = find.descendant(
    of: _regionOf(label),
    matching: find.byType(AsyncRegion),
  );
  return tester.widget<AsyncRegion>(region).phase;
}

void _expectPhaseInAllRegions(WidgetTester tester, AsyncPhase phase) {
  for (final String label in _metricLabels) {
    expect(_phaseOfRegion(tester, label), phase, reason: '$label 的阶段应为 $phase');
  }
}

void main() {
  testWidgets('首页数值与异步区域保持紧凑并保留真实读数', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final fake = FakeAdminHomeRepository(
      activeHeadcount: 101,
      departmentCount: 12,
      teamCount: 23,
      goalCount: 34,
    );
    await tester.pumpWidget(
      PaperDensityScope(density: const PaperDensity(), child: _page(fake)),
    );
    await _pumpFrames(tester);
    expect(tester.widget<Text>(find.text('首页')).style?.fontSize, 36);
    for (final value in ['101', '12', '23', '34']) {
      expect(tester.widget<Text>(find.text(value)).style?.fontSize, 32);
    }
    for (final label in _metricLabels.take(4)) {
      final region = tester.widget<AsyncRegion>(
        find.descendant(of: _cardOf(label), matching: find.byType(AsyncRegion)),
      );
      expect(region.minHeight, 32);
    }
    final wall = tester.widget<AsyncRegion>(
      find.descendant(
        of: find.byType(JournalWallCard),
        matching: find.byType(AsyncRegion),
      ),
    );
    expect(wall.minHeight, 128);
    final refresh = find.widgetWithText(PaperButton, '重新读取指标');
    final surface = find.descendant(
      of: refresh,
      matching: find.byType(AnimatedContainer),
    );
    expect(tester.getSize(surface).height, 28);
    expect(tester.getSize(refresh).height, greaterThanOrEqualTo(44));
    final widths = tester
        .widgetList<MetricCard>(find.byType(MetricCard))
        .length;
    expect(widths, 4);
    final cards = tester.getSize(find.byType(MetricCard).first);
    for (final card in find.byType(MetricCard).evaluate()) {
      expect(tester.getSize(find.byWidget(card.widget)).width, cards.width);
    }
    expect(find.byType(FittedBox), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('桌面首页自然排列且不放大绿墙', (tester) async {
    tester.view.physicalSize = const Size(1284, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_page(FakeAdminHomeRepository()));
    await _pumpFrames(tester);
    expect(tester.takeException(), isNull);
    expect(find.byType(JournalWallCard), findsOneWidget);
    expect(find.byType(FittedBox), findsNothing);
    expect(
      tester.getBottomLeft(find.byType(JournalWallCard)).dy,
      lessThan(700),
    );
  });

  group('入口构造', () {
    test('主类可 const 构造，repository 可选注入，窗口可配置', () {
      const AdminHomePage page = AdminHomePage();
      expect(page.repository, isNull);
      expect(page.clock, isNull);
      expect(page.greenWallMonths, AdminHomeController.defaultGreenWallMonths);

      const AdminHomePage configured = AdminHomePage(greenWallMonths: 4);
      expect(configured.greenWallMonths, 4);
    });
  });

  group('未连接真实后端（默认端口）', () {
    testWidgets('五项都在，全部如实报暂不可用，不显示 0、不显示任务统计', (WidgetTester tester) async {
      await tester.pumpWidget(const MaterialApp(home: AdminHomePage()));
      await _pumpFrames(tester);

      for (final String label in _metricLabels) {
        expect(find.text(label), findsOneWidget);
      }
      // 未连接真实后端：五个区域各自如实报「暂不可用」（按区域定位）。
      _expectStateInAllRegions('暂不可用');

      // 绝不把「读不到」显示成 0 或占位数据；失败原因用业务语言说明。
      expect(find.text('0'), findsNothing);
      expect(find.textContaining('数据暂不可用'), findsWidgets);
      for (final String jargon in <String>[
        '后端',
        '接口',
        '契约',
        '模拟数据',
        '适配器',
        'OpenAPI',
      ]) {
        expect(
          find.textContaining(jargon),
          findsNothing,
          reason: '产品文案不应出现实现术语「$jargon」',
        );
      }

      // 首页不展示任务统计，也不引入效率或完成率。
      expect(find.textContaining('任务'), findsNothing);
      expect(find.textContaining('效率'), findsNothing);
      expect(find.textContaining('完成率'), findsNothing);
      expect(find.textContaining('进行中'), findsNothing);
      expect(find.textContaining('已关闭'), findsNothing);
    });
  });

  group('注入真实读数（测试替身）', () {
    testWidgets('显示五项真实数值，真实零显示 0', (WidgetTester tester) async {
      final FakeAdminHomeRepository fake = FakeAdminHomeRepository(
        activeHeadcount: 12,
        departmentCount: 0,
        teamCount: 4,
        goalCount: 42,
      );
      await tester.pumpWidget(_page(fake));
      await _pumpFrames(tester);

      expect(find.text('12'), findsOneWidget);
      expect(find.text('0'), findsOneWidget, reason: '部门数真实为零');
      expect(find.text('4'), findsOneWidget);
      expect(find.text('42'), findsOneWidget);
      // 就绪态：五个区域各自的阶段都是 ready（按区域定位，不做全文匹配）。
      _expectPhaseInAllRegions(tester, AsyncPhase.ready);
      _expectNoStateInAnyRegion('暂不可用');
      _expectNoStateInAnyRegion('没有查看权限');
      expect(find.textContaining('任务'), findsNothing);

      // 卡片只保留名称与数值，不常驻口径说明。
      for (final String removed in <String>[
        '离职人员不计',
        '已删除部门不计',
        '按团队个数计',
        '已归档目标仍计入',
        'DISABLED',
        '逻辑删除',
        '聚合',
        '东八区',
        'OpenAPI',
      ]) {
        expect(
          find.textContaining(removed),
          findsNothing,
          reason: '卡面不应出现说明或实现术语「$removed」',
        );
      }
    });

    testWidgets('单项来源失败只影响该项，其余照常显示真实数值', (WidgetTester tester) async {
      final FakeAdminHomeRepository fake = FakeAdminHomeRepository(
        activeHeadcount: 12,
        departmentCount: 0,
        teamCount: 4,
        goalCount: 42,
      );
      fake.errors[HomeMetricId.teamCount] = const BackendUnavailable();

      await tester.pumpWidget(_page(fake));
      await _pumpFrames(tester);

      final Finder teamCard = _cardOf('团队数');
      expect(
        find.descendant(of: teamCard, matching: find.text('暂不可用')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: teamCard, matching: find.text('0')),
        findsNothing,
        reason: '失败不得显示为 0',
      );
      expect(find.text('12'), findsOneWidget);
      expect(find.text('0'), findsOneWidget);
      expect(find.text('42'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(JournalWallCard),
          matching: find.text('暂不可用'),
        ),
        findsNothing,
      );
    });

    testWidgets('绿墙无权限只影响绿墙，其余指标照常', (WidgetTester tester) async {
      final FakeAdminHomeRepository fake = FakeAdminHomeRepository(
        activeHeadcount: 12,
        departmentCount: 1,
        teamCount: 2,
        goalCount: 3,
      );
      fake.errors[HomeMetricId.journalWall] = const MetricDenied();

      await tester.pumpWidget(_page(fake));
      await _pumpFrames(tester);

      expect(
        find.descendant(
          of: find.byType(JournalWallCard),
          matching: find.text('没有查看权限'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(JournalWallCard),
          matching: find.text('暂不可用'),
        ),
        findsNothing,
      );
      expect(find.text('12'), findsOneWidget);
      expect(find.text('3'), findsOneWidget);
    });
  });

  group('绿墙', () {
    for (final scale in [1.0, 2.0]) {
      testWidgets('月初绿墙仅显示真实八个月，字号 $scale 不裁切', (tester) async {
        tester.view.physicalSize = const Size(800, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final fake = FakeAdminHomeRepository();
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light(),
            home: MediaQuery(
              data: MediaQueryData(
                size: const Size(800, 900),
                textScaler: TextScaler.linear(scale),
              ),
              child: AdminHomePage(repository: fake, clock: _clock),
            ),
          ),
        );
        await _pumpFrames(tester);
        expect(fake.lastWallFrom, DateTime.utc(2026, 2, 1));
        expect(fake.lastWallTo, DateTime.utc(2026, 9, 1));
        expect(
          find.byKey(const ValueKey('journal-month-2026-1')),
          findsNothing,
        );
        double? previousRight;
        for (var month = 2; month <= 9; month++) {
          final label = find.byKey(ValueKey('journal-month-2026-$month'));
          expect(label, findsOneWidget);
          final text = tester.widget<Text>(label);
          expect(text.style?.fontSize, 13);
          expect(text.style?.height, 1.0);
          final rect = tester.getRect(label);
          if (previousRight != null) {
            expect(rect.left, greaterThanOrEqualTo(previousRight));
          }
          previousRight = rect.right;
        }
        expect(find.text('统计范围'), findsNothing);
        expect(JournalWallGrid.cellSize, 16);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('按天呈现每天保存的日志数，格提示只有日期与条数', (WidgetTester tester) async {
      final FakeAdminHomeRepository fake = FakeAdminHomeRepository(
        wallBuilder: (DateTime from, DateTime to) => JournalWallRead(
          from: DateTime.utc(2026, 8, 1),
          to: DateTime.utc(2026, 9, 1),
          days: <JournalDayCount>[
            JournalDayCount(businessDate: DateTime.utc(2026, 8, 1), count: 3),
            JournalDayCount(businessDate: DateTime.utc(2026, 9, 1), count: 7),
          ],
        ),
      );
      await tester.pumpWidget(_page(fake));
      await _pumpFrames(tester);

      // 绿墙卡只保留读图必要信息：一格一天与深浅含义。
      for (final String note in <String>['一格一天', '颜色越深']) {
        expect(
          find.descendant(
            of: find.byType(JournalWallCard),
            matching: find.textContaining(note),
          ),
          findsOneWidget,
          reason: '绿墙卡应写明「$note」',
        );
      }

      // 一格一天：统计范围内每天一格。
      final Iterable<JournalWallDayTile> tiles = tester
          .widgetList<JournalWallDayTile>(find.byType(JournalWallDayTile))
          .where((JournalWallDayTile tile) => tile.cell.isData);
      expect(tiles, hasLength(32));

      // 每格只呈现「业务日期 · 条数」，没有作者或原文。
      final RegExp cellPattern = RegExp(
        r'^\d{4}\.\d{2}\.\d{2} 周[一二三四五六日] · \d+ 条$',
      );
      final Iterable<Tooltip> tooltips = tester.widgetList<Tooltip>(
        find.descendant(
          of: find.byType(JournalWallCard),
          matching: find.byType(Tooltip),
        ),
      );
      expect(tooltips, hasLength(32));
      for (final Tooltip tooltip in tooltips) {
        expect(tooltip.message, matches(cellPattern));
      }
      expect(
        find.byTooltip('${AppDate.day(DateTime.utc(2026, 9, 1))} · 7 条'),
        findsOneWidget,
      );
      expect(
        find.byTooltip('${AppDate.day(DateTime.utc(2026, 8, 1))} · 3 条'),
        findsOneWidget,
      );

      // 深浅只由该日真实条数决定：最大值为最深，其次更浅但仍可见。
      final JournalWallDayTile maxTile = tester.widget<JournalWallDayTile>(
        find.byKey(JournalWallDayTile.keyFor(DateTime.utc(2026, 9, 1))),
      );
      final JournalWallDayTile smallerTile = tester.widget<JournalWallDayTile>(
        find.byKey(JournalWallDayTile.keyFor(DateTime.utc(2026, 8, 1))),
      );
      expect(maxTile.shade, 1);
      expect(smallerTile.shade, greaterThan(0));
      expect(smallerTile.shade, lessThan(maxTile.shade));

      // 图例不引入等级名：只有「条数少 / 条数多 / 0 条＝空白格」。
      expect(find.text('条数少'), findsOneWidget);
      expect(find.text('条数多'), findsOneWidget);
      expect(find.text('0 条＝空白格'), findsOneWidget);
    });

    testWidgets('没有任何日志时如实说明全部为零，不伪造记录', (WidgetTester tester) async {
      final FakeAdminHomeRepository fake = FakeAdminHomeRepository();
      await tester.pumpWidget(_page(fake));
      await _pumpFrames(tester);

      expect(
        find.descendant(
          of: find.byType(JournalWallCard),
          matching: find.textContaining('这段时间没有保存日志'),
        ),
        findsOneWidget,
      );

      final Iterable<JournalWallDayTile> tiles = tester
          .widgetList<JournalWallDayTile>(find.byType(JournalWallDayTile))
          .where((JournalWallDayTile tile) => tile.cell.isData);
      expect(tiles, hasLength(213));
      for (final JournalWallDayTile tile in tiles) {
        expect(tile.cell.count, 0);
      }
    });

    testWidgets('服务端覆盖范围更窄时只呈现交集，未覆盖日期不呈现', (WidgetTester tester) async {
      final FakeAdminHomeRepository fake = FakeAdminHomeRepository(
        wallBuilder: (DateTime from, DateTime to) => JournalWallRead(
          from: DateTime.utc(2026, 8, 20),
          to: DateTime.utc(2026, 9, 1),
          days: const <JournalDayCount>[],
        ),
      );
      await tester.pumpWidget(_page(fake));
      await _pumpFrames(tester);

      // 卡面不展示统计范围，数据仍按真实覆盖窗口呈现。
      expect(find.text('统计范围'), findsNothing);

      final Iterable<JournalWallDayTile> tiles = tester
          .widgetList<JournalWallDayTile>(find.byType(JournalWallDayTile))
          .where((JournalWallDayTile tile) => tile.cell.isData);
      expect(tiles, hasLength(13));
      expect(
        find.byKey(JournalWallDayTile.keyFor(DateTime.utc(2026, 8, 19))),
        findsNothing,
        reason: '服务端未覆盖的日期连格都不呈现',
      );
    });

    testWidgets('浅深主题下格的深浅都取自当前主题角色', (WidgetTester tester) async {
      final FakeAdminHomeRepository fake = FakeAdminHomeRepository(
        wallBuilder: (DateTime from, DateTime to) => JournalWallRead(
          from: from,
          to: to,
          days: <JournalDayCount>[
            JournalDayCount(businessDate: DateTime.utc(2026, 9, 1), count: 5),
          ],
        ),
      );

      Future<Color> renderedColor(ThemeData theme) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: AdminHomePage(repository: fake, clock: _clock),
          ),
        );
        await _pumpFrames(tester);
        // `MaterialApp` 用 `AnimatedTheme` 过渡主题（默认 200ms，线性），
        // 期间取到的是两套色板的插值色（实测 96ms 时 t≈0.48）。
        // 必须等主题过渡走完，再断言该主题的真实角色色。
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump();
        final Finder tile = find.byKey(
          JournalWallDayTile.keyFor(DateTime.utc(2026, 9, 1)),
        );
        final Container container = tester.widget<Container>(
          find.descendant(of: tile, matching: find.byType(Container)),
        );
        return (container.decoration! as BoxDecoration).color!;
      }

      // 最深格（该日 5 条 = 窗口最大值）应为该主题的 mint 角色色。
      final Color lightCell = await renderedColor(AppTheme.light());
      expectColorClose(lightCell, AppColors.light.mint);

      final Color darkCell = await renderedColor(AppTheme.dark());
      expectColorClose(darkCell, AppColors.dark.mint);

      // 两套主题取到的是不同角色色：深浅来自主题，不是硬编码色值。
      expect(darkCell.r, isNot(closeTo(lightCell.r, 0.002)));
    });
  });

  group('状态与交互', () {
    testWidgets('读取中如实呈现，不预告数值', (WidgetTester tester) async {
      final FakeAdminHomeRepository fake = FakeAdminHomeRepository(
        activeHeadcount: 12,
      );
      for (final HomeMetricId id in HomeMetricId.values) {
        fake.gates[id] = Completer<void>();
      }

      await tester.pumpWidget(_page(fake));
      await _pumpFrames(tester);

      expect(find.text('正在读取在岗人数'), findsOneWidget);
      expect(find.text('正在读取绿墙'), findsOneWidget);
      expect(find.text('12'), findsNothing);
      // 读取中：五个区域各自的阶段都是 loading，既没有失败文字也没有数值。
      _expectPhaseInAllRegions(tester, AsyncPhase.loading);
      _expectNoStateInAnyRegion('暂不可用');
      _expectNoStateInAnyRegion('没有查看权限');

      // 时钟走到单项读取超时：五个区域各自如实报「暂不可用」，且不预告任何数值。
      await tester.pump(const Duration(seconds: 11));
      _expectPhaseInAllRegions(tester, AsyncPhase.failed);
      _expectStateInAllRegions('暂不可用');
      _expectNoStateInAnyRegion('没有查看权限');
      expect(find.text('0'), findsNothing);
    });

    testWidgets('点击「重新读取指标」重读五项，刷新中保留旧值', (WidgetTester tester) async {
      final FakeAdminHomeRepository fake = FakeAdminHomeRepository(
        activeHeadcount: 1,
        departmentCount: 2,
        teamCount: 3,
        goalCount: 4,
      );
      await tester.pumpWidget(_page(fake));
      await _pumpFrames(tester);
      expect(fake.totalCalls(), 5);
      expect(find.text('3'), findsOneWidget);

      fake.teamCount = 30;
      final Completer<void> gate = Completer<void>();
      fake.gates[HomeMetricId.teamCount] = gate;

      await tester.tap(find.text('重新读取指标'));
      await _pumpFrames(tester);

      expect(fake.callCountOf(HomeMetricId.teamCount), 2);
      expect(find.text('3'), findsOneWidget, reason: '刷新不遮旧值');
      expect(find.text('30'), findsNothing);

      gate.complete();
      await _pumpFrames(tester);
      expect(find.text('30'), findsOneWidget);
      expect(find.text('3'), findsNothing);
    });

    testWidgets('单项失败后的数据区重试入口接到该指标', (WidgetTester tester) async {
      final FakeAdminHomeRepository fake = FakeAdminHomeRepository(
        teamCount: 6,
      );
      fake.errors[HomeMetricId.teamCount] = const BackendUnavailable();

      await tester.pumpWidget(_page(fake));
      await _pumpFrames(tester);

      final Finder teamCard = _cardOf('团队数');
      final AsyncRegion region = tester.widget<AsyncRegion>(
        find.descendant(of: teamCard, matching: find.byType(AsyncRegion)),
      );
      expect(region.phase, AsyncPhase.failed);
      expect(region.onRetry, isNotNull);

      fake.errors.remove(HomeMetricId.teamCount);
      region.onRetry!();
      await _pumpFrames(tester);

      expect(fake.callCountOf(HomeMetricId.teamCount), 2);
      expect(
        find.descendant(of: teamCard, matching: find.text('6')),
        findsOneWidget,
      );
    });
  });

  group('布局与可读性', () {
    testWidgets('宽屏四列、窄屏单列，卡片不重叠', (WidgetTester tester) async {
      final FakeAdminHomeRepository fake = FakeAdminHomeRepository(
        activeHeadcount: 1,
        departmentCount: 2,
        teamCount: 3,
        goalCount: 4,
      );
      tester.view.physicalSize = const Size(1440, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(_page(fake));
      await _pumpFrames(tester);

      final Finder cards = find.byType(MetricCard);
      expect(cards, findsNWidgets(4));
      final double wideRow = tester.getTopLeft(cards.at(0)).dy;
      for (int index = 1; index < 4; index++) {
        expect(tester.getTopLeft(cards.at(index)).dy, wideRow);
      }

      tester.view.physicalSize = const Size(480, 1600);
      await tester.pumpWidget(_page(fake));
      await _pumpFrames(tester);

      final double narrowFirst = tester.getTopLeft(cards.at(0)).dy;
      expect(tester.getTopLeft(cards.at(1)).dy, greaterThan(narrowFirst));
      expect(
        tester.getTopLeft(cards.at(2)).dy,
        greaterThan(tester.getTopLeft(cards.at(1)).dy),
      );
    });

    testWidgets('窄屏放大字号仍可读且不溢出', (WidgetTester tester) async {
      final FakeAdminHomeRepository fake = FakeAdminHomeRepository(
        activeHeadcount: 1234,
        departmentCount: 56,
        teamCount: 7,
        goalCount: 8,
      );
      tester.view.physicalSize = const Size(360, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Builder(
            builder: (BuildContext context) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(2.0)),
              child: AdminHomePage(repository: fake, clock: _clock),
            ),
          ),
        ),
      );
      await _pumpFrames(tester);

      expect(tester.takeException(), isNull);
      for (final String label in _metricLabels) {
        expect(find.text(label), findsOneWidget);
      }
      expect(find.text('1234'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(JournalWallCard),
          matching: find.textContaining('一格一天'),
        ),
        findsOneWidget,
        reason: '放大字号后绿墙口径说明仍可读',
      );
    });
  });
}

void expectColorClose(Color actual, Color expected) {
  expect(actual.r, closeTo(expected.r, 0.002));
  expect(actual.g, closeTo(expected.g, 0.002));
  expect(actual.b, closeTo(expected.b, 0.002));
}
