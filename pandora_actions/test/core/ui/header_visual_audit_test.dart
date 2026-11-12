import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/profile/profile_section.dart';
import 'package:pandora_actions/field/features/notifications/notification_bell.dart';
import 'package:pandora_actions/field/features/home/home_greeting_header.dart';
import 'package:pandora_actions/field/features/home/home_grid.dart';
import 'package:pandora_actions/field/navigation/field_page_actions.dart';
import 'package:pandora_actions/field/navigation/field_tabs.dart';
import 'package:pandora_actions/field/pages/field_home_page.dart';
import 'package:pandora_actions/field/pages/field_profile_page.dart';

import '../../field/home/home_audit_support.dart';
import '../../field/profile/profile_test_doubles.dart';

/// 页眉实际生产 Widget 的窄屏/大字渲染证据。
///
/// - 真实页面：首页（无完整页眉 + 圆形新建 / 无动作留白）、「我的」概览
///   （24px 紧凑留白、无完整空页眉）、编辑子页（标准页眉 + 返回 + 本人姓名上下文）；
/// - 360×800 / 390×844，1.3 字号，浅/深色；
/// - 加载内嵌 NotoSansSC 与 MaterialIcons；
/// - 首页断言状态栏安全区 + 24px 紧凑顶部、24/48 圆形新建可达；其他页
///   继续断言页眉标准高度、安全区、内容约束与必要动作。
void main() {
  const Size phoneSmall = Size(360, 800);
  const Size phoneLarge = Size(390, 844);
  const List<Brightness> brightnesses = <Brightness>[
    Brightness.light,
    Brightness.dark,
  ];

  for (final Size viewport in <Size>[phoneSmall, phoneLarge]) {
    for (final Brightness brightness in brightnesses) {
      for (final _HeaderExample example in _HeaderExample.values) {
        final String token =
            '${viewport.width.toInt()}x${viewport.height.toInt()}'
            '-scale-1.3-${brightness == Brightness.dark ? 'dark' : 'light'}'
            '-${example.token}';
        testWidgets('${viewport.width.toInt()}x${viewport.height.toInt()} / '
            '1.3 / ${brightness == Brightness.dark ? 'dark' : 'light'} / '
            '${example.label}', (WidgetTester tester) async {
          bool createTapped = false;
          await _pumpHeaderPage(
            tester,
            viewport: viewport,
            brightness: brightness,
            page: _pageFor(example, onCreate: () => createTapped = true),
            selectedIndex: example.isProfile ? 4 : 0,
            settle: example.isProfile,
          );

          expect(tester.takeException(), isNull);

          if (example.isHome) {
            _expectHomeCompactTop(tester, example);
            // 首页不再渲染新建入口，传入回调也不应被触发。
            expect(createTapped, isFalse);
          } else if (example == _HeaderExample.profileEmpty) {
            _expectProfileCompactTop(tester);
          } else {
            final Finder header = find.byType(PageHeader);
            expect(header, findsOneWidget, reason: '${example.label} 必须保留页眉');
            expect(
              tester.getSize(header).height,
              PageHeader.standardHeight + 24,
              reason: '标准页眉高度 + 状态栏安全区，不能被压缩',
            );

            final Material material = tester.widget<Material>(
              find
                  .descendant(of: header, matching: find.byType(Material))
                  .first,
            );
            expect(material.color, AppColors.of(brightness).paper);
            expect(material.elevation, 0);
            expect(
              find.descendant(of: header, matching: find.byType(Divider)),
              findsNothing,
            );
            // 页眉内不得出现栏目名或页面类型标题。
            for (final String forbidden in <String>[
              '主页',
              '视图',
              '日志',
              'AI 分析',
              '我的',
              '任务详情',
              '刷新',
              '更多',
            ]) {
              expect(
                find.descendant(of: header, matching: find.text(forbidden)),
                findsNothing,
                reason: '${example.label} 页眉出现了「$forbidden」',
              );
            }

            final Finder headerIcons = find.descendant(
              of: header,
              matching: find.byType(PaperIconButton),
            );
            switch (example) {
              case _HeaderExample.profileEditBack:
                final Finder back = find.descendant(
                  of: header,
                  matching: find.byTooltip('返回上一页'),
                );
                expect(back, findsOneWidget);
                expect(headerIcons, findsOneWidget);
                expect(
                  tester.getSize(headerIcons).height,
                  greaterThanOrEqualTo(AppIconSize.headerHit),
                );
                expect(
                  find.descendant(of: header, matching: find.text('张三')),
                  findsOneWidget,
                  reason: '子页页眉保留真实上下文（本人姓名），不显示页面类型标题',
                );
              case _HeaderExample.profileEmpty:
              case _HeaderExample.homeAction:
              case _HeaderExample.homeEmpty:
                fail('${example.label} 应走紧凑顶部断言，不应进入标准页眉分支');
            }
          }

          final String path = await _captureHeaderPng(tester, token);
          debugPrint('HEADER_AUDIT $path');
        });
      }
    }
  }
}

enum _HeaderExample {
  homeAction('首页（无完整页眉，外壳带新建回调也不出加号）', 'home-action', isProfile: false),
  homeEmpty('首页（无完整页眉 + 空动作留白）', 'home-empty', isProfile: false),
  profileEmpty('我的概览（24px 紧凑留白）', 'profile-empty', isProfile: true),
  profileEditBack('编辑子页（返回 + 姓名）', 'profile-edit-back', isProfile: true);

  const _HeaderExample(this.label, this.token, {required this.isProfile});

  final String label;
  final String token;
  final bool isProfile;

  bool get isHome => !isProfile;
}

Widget _pageFor(_HeaderExample example, {VoidCallback? onCreate}) {
  switch (example) {
    case _HeaderExample.homeAction:
      return FieldPageActionsScope(
        actions: _homeActions(withCreate: true, onCreate: onCreate),
        child: FieldHomePage(
          repository: readyHomeRepository(),
          clock: TestHomeClock(DateTime(2026, 9, 20)),
        ),
      );
    case _HeaderExample.homeEmpty:
      return FieldPageActionsScope(
        actions: _homeActions(withCreate: false),
        child: FieldHomePage(
          repository: HomeTestRepository(),
          clock: TestHomeClock(DateTime(2026, 9, 20)),
        ),
      );
    case _HeaderExample.profileEmpty:
      return FieldProfilePage(
        repository: FakeProfileRepository(),
        clock: fixedClock(),
      );
    case _HeaderExample.profileEditBack:
      return FieldProfilePage(
        repository: FakeProfileRepository(),
        clock: fixedClock(),
        section: ProfileSection.edit,
      );
  }
}

FieldPageActions _homeActions({
  required bool withCreate,
  VoidCallback? onCreate,
}) => FieldPageActions(
  openTaskDetail: (_) {},
  openJournalDetail: (_) {},
  setJournalFace: (_) {},
  goToBranch: (_) {},
  openTaskCreate: withCreate ? (onCreate ?? () {}) : null,
);

/// 「我的」概览明确局部例外：无完整 PageHeader，SafeArea 下 24px 紧凑留白。
void _expectProfileCompactTop(WidgetTester tester) {
  expect(find.byType(PageHeader), findsNothing, reason: '概览不应保留完整空页眉');
  final Finder page = find.byType(FieldProfilePage);
  expect(page, findsOneWidget);
  final Finder scaffoldFinder = find.descendant(
    of: page,
    matching: find.byType(Scaffold),
  );
  expect(scaffoldFinder, findsOneWidget);
  expect(tester.widget<Scaffold>(scaffoldFinder).appBar, isNull);

  final Finder topWhitespace = find.byKey(FieldProfilePage.topWhitespaceKey);
  expect(topWhitespace, findsOneWidget);
  final Rect topRect = tester.getRect(topWhitespace);
  expect(topRect.top, closeTo(24, 0.5), reason: 'SafeArea 状态栏 24 必须保留');
  expect(topRect.height, 24, reason: '概览顶部留白与首页一致');
  expect(
    find.descendant(of: topWhitespace, matching: find.byType(Text)),
    findsNothing,
    reason: '紧凑留白不放栏目名或占位标题',
  );
  expect(find.byType(PullToRefresh), findsOneWidget);
}

/// 首页无 PageHeader，安全区下直接展示公司摘要；通知铃铛位于问候页眉右侧。
void _expectHomeCompactTop(WidgetTester tester, _HeaderExample example) {
  expect(find.byType(PageHeader), findsNothing, reason: '首页不应有完整页眉');

  final Finder page = find.byType(FieldHomePage);
  expect(page, findsOneWidget);
  final Finder scaffoldFinder = find.descendant(
    of: page,
    matching: find.byType(Scaffold),
  );
  expect(scaffoldFinder, findsOneWidget);
  expect(tester.widget<Scaffold>(scaffoldFinder).appBar, isNull);

  final Finder greeting = find.byType(HomeGreetingHeader);
  expect(greeting, findsOneWidget);
  final Rect greetingRect = tester.getRect(greeting);
  expect(greetingRect.top, closeTo(24, 0.5), reason: 'SafeArea 状态栏 24 必须保留');
  expect(greetingRect.height, closeTo(84 * 1.3, 0.5));

  final Finder summary = find.byType(HomeSummaryStrip);
  expect(summary, findsOneWidget);
  final Rect topRect = tester.getRect(summary);
  expect(topRect.top, closeTo(greetingRect.bottom, 0.5));
  expect(topRect.height, greaterThanOrEqualTo(48));
  // 栏目标题按 244bffd9「更新首页与公司导航名称」后的正式文案断言。
  expect(
    find.descendant(of: summary, matching: find.text('事件纪')),
    findsOneWidget,
  );
  expect(
    find.descendant(of: summary, matching: find.text('任务看板')),
    findsOneWidget,
  );

  // 首页不再提供新建入口：即便外壳动作里带了新建回调，也不应出现加号。
  expect(find.byTooltip('新建任务'), findsNothing);
  final bell = find.byType(NotificationBell);
  expect(bell, findsOneWidget);
  final bellRect = tester.getRect(bell);
  expect(bellRect.width, greaterThanOrEqualTo(48));
  expect(bellRect.height, greaterThanOrEqualTo(48));
  // 铃铛已从摘要卡右列移入问候页眉：断言新位置、完整包含与不压摘要卡。
  expect(
    greetingRect.contains(bellRect.center),
    isTrue,
    reason: '通知铃铛应位于问候页眉内',
  );
  expect(
    bellRect.center.dx,
    greaterThan(greetingRect.center.dx),
    reason: '通知铃铛应位于问候页眉右半区',
  );
  expect(bellRect.left, greaterThanOrEqualTo(greetingRect.left));
  expect(bellRect.right, lessThanOrEqualTo(greetingRect.right));
  expect(bellRect.top, greaterThanOrEqualTo(greetingRect.top));
  expect(bellRect.bottom, lessThanOrEqualTo(greetingRect.bottom));
  expect(
    bellRect.bottom,
    lessThanOrEqualTo(topRect.top),
    reason: '通知铃铛不应压住公司摘要卡',
  );
}

const Key _boundaryKey = Key('header-audit-boundary');

Future<void> _pumpHeaderPage(
  WidgetTester tester, {
  required Size viewport,
  required Brightness brightness,
  required Widget page,
  required int selectedIndex,
  required bool settle,
}) async {
  await loadEmbeddedHomeFont();
  tester.view.physicalSize = viewport;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: brightness == Brightness.dark
          ? ThemeMode.dark
          : ThemeMode.light,
      builder: (BuildContext context, Widget? child) {
        final MediaQueryData media = MediaQuery.of(context);
        return MediaQuery(
          data: media.copyWith(
            textScaler: const TextScaler.linear(1.3),
            padding: const EdgeInsets.only(top: 24),
            viewPadding: const EdgeInsets.only(top: 24),
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: RepaintBoundary(
        key: _boundaryKey,
        child: Scaffold(
          body: Column(
            children: <Widget>[
              Expanded(child: page),
              NavigationBar(
                height: 64,
                selectedIndex: selectedIndex,
                onDestinationSelected: (_) {},
                destinations: <Widget>[
                  for (final descriptor in FieldTabRegistry.descriptors)
                    NavigationDestination(
                      icon: PaperIcon(
                        descriptor.glyph,
                        size: descriptor.iconSize,
                      ),
                      selectedIcon: PaperIcon(
                        descriptor.glyph,
                        size: descriptor.iconSize,
                      ),
                      label: descriptor.label,
                      tooltip: descriptor.tooltip,
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 48));
  await tester.pump(const Duration(milliseconds: 48));
  if (settle) {
    // 资料页读取完成后页眉上下文才从「本人」变为真实姓名；首页有自动滚动
    // 计时器，不能 pumpAndSettle。
    await tester.pumpAndSettle(const Duration(milliseconds: 48));
  }
}

Future<String> _captureHeaderPng(WidgetTester tester, String name) async {
  final RenderRepaintBoundary boundary = tester
      .renderObject<RenderRepaintBoundary>(find.byKey(_boundaryKey));
  final String? path = await tester.runAsync<String>(() async {
    final Directory output = _outputDirectory();
    final ui.Image image = await boundary.toImage(pixelRatio: 3);
    final ByteData? data = await image.toByteData(
      format: ui.ImageByteFormat.png,
    );
    image.dispose();
    if (data == null) {
      throw StateError('无法编码页眉审计截图：$name');
    }
    final File file = File('${output.path}${Platform.pathSeparator}$name.png');
    await file.writeAsBytes(data.buffer.asUint8List(), flush: true);
    return file.path;
  });
  if (path == null) {
    throw StateError('页眉截图未能在真实异步中完成：$name');
  }
  return path;
}

Directory _outputDirectory() {
  final Directory packageRoot = Directory.current;
  final Directory repoRoot = packageRoot.parent.path.endsWith('pandora-actions')
      ? packageRoot.parent
      : packageRoot;
  final Directory output = Directory(
    '${repoRoot.path}${Platform.pathSeparator}.cache'
    '${Platform.pathSeparator}ui-audit'
    '${Platform.pathSeparator}field-header-followup-v2'
    '${Platform.pathSeparator}header-audit',
  );
  output.createSync(recursive: true);
  return output;
}
