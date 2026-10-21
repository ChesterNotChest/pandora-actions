import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/profile/profile_section.dart';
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
            if (example == _HeaderExample.homeAction) {
              final Finder plus = find.byTooltip('新建任务');
              final Rect hit = tester.getRect(plus);
              // 命中区边缘在 24px 可视圆之外，仍必须可触发。
              await tester.tapAt(hit.centerLeft + const Offset(2, 0));
              await tester.pump();
              expect(createTapped, isTrue);
            }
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
  homeAction('首页（无完整页眉 + 新建动作）', 'home-action', isProfile: false),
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

/// 首页明确局部例外：无 PageHeader，顶部安全区 24 + 紧凑操作区 24。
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

  final Finder topAction = find.byKey(FieldHomePage.topActionKey);
  expect(topAction, findsOneWidget);
  final Rect topRect = tester.getRect(topAction);
  expect(topRect.top, closeTo(24, 0.5), reason: 'SafeArea 状态栏 24 必须保留');
  expect(topRect.height, 24, reason: '紧凑顶部操作区为当前 48 的一半');
  expect(
    find.descendant(of: topAction, matching: find.byType(Text)),
    findsNothing,
    reason: '顶部只放圆形动作或留白，不造标题',
  );

  if (example == _HeaderExample.homeAction) {
    final Finder plus = find.byTooltip('新建任务');
    expect(plus, findsOneWidget);
    final Rect visual = tester.getRect(
      find.byKey(FieldHomePage.createTaskVisualKey),
    );
    expect(visual.size, const Size(24, 24), reason: '可视小圆 24，完整落在留白内');
    expect(visual.top, greaterThanOrEqualTo(topRect.top - 0.5));
    expect(visual.bottom, lessThanOrEqualTo(topRect.bottom + 0.5));
    final Rect hit = tester.getRect(plus);
    expect(hit.width, greaterThanOrEqualTo(48), reason: '圆新建命中宽至少 48');
    expect(hit.height, greaterThanOrEqualTo(48), reason: '圆新建命中高至少 48');
    expect(hit.left, greaterThanOrEqualTo(topRect.left));
    expect(hit.right, lessThanOrEqualTo(topRect.right + 0.5));
  } else {
    expect(find.byTooltip('新建任务'), findsNothing);
    expect(find.byKey(FieldHomePage.createTaskVisualKey), findsNothing);
    expect(
      find.descendant(of: topAction, matching: find.byType(PaperIconButton)),
      findsNothing,
    );
    expect(topRect.height, 24, reason: '无动作仍保留同一 24 空白');
  }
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
