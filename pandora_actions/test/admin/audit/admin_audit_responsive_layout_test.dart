import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/audit/audit_models.dart';
import 'package:pandora_actions/admin/features/audit/audit_texts.dart';
import 'package:pandora_actions/admin/features/audit/widgets/audit_filter_bar.dart';
import 'package:pandora_actions/admin/pages/admin_audit_page.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';

import 'audit_test_support.dart';

/// 1600×900、100% 浏览器缩放时，管理端外壳扣除导航与工作区边距后的页面宽度。
/// 直接以该页面宽度渲染，可在不依赖外壳实现的前提下锁定参考布局。
const double auditReferencePageWidth = 1284;

void main() {
  setUpAll(() async {
    await loadAuditNotoFont();
  });

  /// 设置文字缩放并在测试结束后恢复；页面直接渲染，便于独立于外壳验证。
  Future<void> pumpWithTextScale(
    WidgetTester tester, {
    required double width,
    required double textScale,
    required FakeAdminAuditRepository repository,
    double height = 900,
  }) async {
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    tester.view.physicalSize = Size(width, height);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        // 生产管理端使用 adminLight 纸面主题；边框与内边距会影响参考宽度下的列数。
        theme: AppTheme.of(Brightness.light, palette: AppColors.adminLight),
        home: AdminAuditPage(
          repository: repository,
          clock: auditClock,
          businessTime: auditBusinessTime,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  FakeAdminAuditRepository repositoryWithEntries({
    int total = 6,
    bool last = true,
  }) {
    return FakeAdminAuditRepository(
      handler: (AuditQuery query) => Future<AuditPage>.value(
        auditPageOf(
          <AuditEntry>[
            taskUpdateEntry(),
            passwordResetEntry(),
            membershipEntry(),
            tagRelationEntry(),
            commentEntry(),
            failedCreateEntry(),
          ],
          page: query.page,
          total: total,
          last: last,
        ),
      ),
    );
  }

  void expectNoLayoutException(WidgetTester tester, String reason) {
    expect(tester.takeException(), isNull, reason: reason);
  }

  void expectDateTextFullyVisible(WidgetTester tester) {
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
        textScaler: MediaQuery.textScalerOf(tester.element(input)),
      )..layout();
      expect(
        tester.getSize(input).width,
        greaterThanOrEqualTo(painter.width),
        reason: '${key.toString()} 的完整日期必须位于输入区内',
      );
      painter.dispose();
    }
  }

  Future<void> scrollListTo(WidgetTester tester, Finder target) async {
    await tester.scrollUntilVisible(
      target,
      300,
      scrollable: find
          .descendant(
            of: find.byKey(AdminAuditPage.listKey),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
  }

  testWidgets('桌面日志滚动时筛选区和外框保持位置', (tester) async {
    await pumpWithTextScale(
      tester,
      width: auditReferencePageWidth,
      height: 500,
      textScale: 1,
      repository: repositoryWithEntries(),
    );
    final filter = find.byType(AuditFilterBar);
    final before = tester.getTopLeft(filter);
    final list = find.byKey(AdminAuditPage.listKey);
    final listBefore = tester.getTopLeft(list);
    final scrollable = find
        .descendant(of: list, matching: find.byType(Scrollable))
        .first;
    final oldOffset = tester.state<ScrollableState>(scrollable).position.pixels;
    await tester.drag(list, const Offset(0, -250));
    await tester.pumpAndSettle();
    expect(
      tester.state<ScrollableState>(scrollable).position.pixels,
      greaterThan(oldOffset),
    );
    expect(tester.getTopLeft(filter), before);
    expect(tester.getTopLeft(list), listBefore);
    expectNoLayoutException(tester, '日志卡片内部滚动不应溢出');
  });

  testWidgets('referencePageWidthKeepsSevenFiltersOnOneRow', (
    WidgetTester tester,
  ) async {
    await pumpWithTextScale(
      tester,
      width: auditReferencePageWidth,
      textScale: 1.0,
      repository: repositoryWithEntries(),
    );

    expectNoLayoutException(tester, '1600×900 参考布局不应有溢出');
    for (final String header in <String>[
      AuditTexts.timeColumn,
      AuditTexts.actorColumn,
      AuditTexts.actionColumn,
      AuditTexts.resultColumn,
      AuditTexts.targetColumn,
    ]) {
      expect(find.text(header), findsWidgets, reason: '宽表应显示“$header”列');
    }

    const List<Key> fields = <Key>[
      AuditFilterBar.startDateKey,
      AuditFilterBar.endDateKey,
      AuditFilterBar.keywordKey,
      AuditFilterBar.actionKey,
      AuditFilterBar.targetTypeKey,
      AuditFilterBar.resultKey,
      AuditFilterBar.pageSizeKey,
    ];
    for (final Key key in fields) {
      expect(find.byKey(key), findsOneWidget);
    }
    expectDateTextFullyVisible(tester);

    // 参考图的关键结构：七个筛选字段同在一条水平线上。
    final double rowTop = tester.getTopLeft(find.byKey(fields.first)).dy;
    for (final Key key in fields) {
      expect(
        tester.getTopLeft(find.byKey(key)).dy,
        closeTo(rowTop, 0.5),
        reason: '${key.toString()} 应与所有筛选字段同处一行',
      );
    }

    // 宽度按最小宽度加权重分配：姓名最宽；日期相等且比动作宽；
    // 动作 > 目标 > 结果 > 条数。
    final double startWidth = tester.getSize(find.byKey(fields[0])).width;
    final double endWidth = tester.getSize(find.byKey(fields[1])).width;
    final double keywordWidth = tester.getSize(find.byKey(fields[2])).width;
    final double actionWidth = tester.getSize(find.byKey(fields[3])).width;
    final double targetWidth = tester.getSize(find.byKey(fields[4])).width;
    final double resultWidth = tester.getSize(find.byKey(fields[5])).width;
    final double pageSizeWidth = tester.getSize(find.byKey(fields[6])).width;
    expect(startWidth, closeTo(endWidth, 0.5));
    expect(keywordWidth, greaterThan(startWidth));
    expect(startWidth, greaterThan(actionWidth));
    expect(actionWidth, greaterThan(targetWidth));
    expect(targetWidth, greaterThan(resultWidth));
    expect(resultWidth, greaterThan(pageSizeWidth));

    // 字段间距约 16，且整行不越出筛选卡片。
    final Rect first = tester.getRect(find.byKey(fields[0]));
    final Rect second = tester.getRect(find.byKey(fields[1]));
    final Rect third = tester.getRect(find.byKey(fields[2]));
    expect(second.left - first.right, closeTo(AppSpace.md, 0.5));
    expect(third.left - second.right, closeTo(AppSpace.md, 0.5));
    final Rect bar = tester.getRect(find.byType(AuditFilterBar));
    for (final Key key in fields) {
      final Rect rect = tester.getRect(find.byKey(key));
      expect(rect.left, greaterThanOrEqualTo(bar.left));
      expect(rect.right, lessThanOrEqualTo(bar.right + 0.5));
    }

    // 日期文字与清除/日历两个控件都完整落在日期字段内。
    for (final (Key field, Key clear, Key calendar) in <(Key, Key, Key)>[
      (
        AuditFilterBar.startDateKey,
        AuditFilterBar.startDateClearKey,
        AuditFilterBar.startDateCalendarKey,
      ),
      (
        AuditFilterBar.endDateKey,
        AuditFilterBar.endDateClearKey,
        AuditFilterBar.endDateCalendarKey,
      ),
    ]) {
      final Rect fieldRect = tester.getRect(find.byKey(field));
      final Rect clearRect = tester.getRect(find.byKey(clear));
      final Rect calendarRect = tester.getRect(find.byKey(calendar));
      expect(fieldRect.contains(clearRect.center), isTrue);
      expect(fieldRect.contains(calendarRect.center), isTrue);
      final Finder input = find.descendant(
        of: find.byKey(field),
        matching: find.byType(EditableText),
      );
      expect(tester.getRect(input).right, lessThanOrEqualTo(clearRect.left));
    }

    expect(find.text(AuditTexts.countSummary(total: 6)), findsOneWidget);
    expect(find.text(AuditTexts.lastPageLabel), findsOneWidget);
  });

  testWidgets('1366ReferenceWidthKeepsPageSizeLabelReadable', (
    WidgetTester tester,
  ) async {
    // 1600 视口扣掉导航与工作区边距为 1284；1366 视口对应 1050。
    const double pageWidth = 1050;
    await pumpWithTextScale(
      tester,
      width: pageWidth,
      textScale: 1,
      repository: repositoryWithEntries(),
    );

    expectNoLayoutException(tester, '1366×768 参考布局不应有溢出');
    final Finder pageSize = find.byKey(AuditFilterBar.pageSizeKey);
    expect(pageSize, findsOneWidget);
    expect(
      tester.getSize(pageSize).width,
      greaterThanOrEqualTo(90),
      reason: '“每页条数”标签与下拉箭头不得在 1366 宽被截断',
    );
    final Finder label = find.descendant(
      of: pageSize,
      matching: find.text(AuditTexts.pageSizeLabel),
    );
    expect(label, findsOneWidget);
  });

  testWidgets('compactDateClearAndCalendarActionsStayOperable', (
    WidgetTester tester,
  ) async {
    await pumpWithTextScale(
      tester,
      width: auditReferencePageWidth,
      textScale: 1.0,
      repository: repositoryWithEntries(),
    );

    final Finder startInput = find.descendant(
      of: find.byKey(AuditFilterBar.startDateKey),
      matching: find.byType(EditableText),
    );
    expect(tester.widget<EditableText>(startInput).controller.text, isNotEmpty);

    await tester.tap(find.byKey(AuditFilterBar.startDateClearKey));
    await tester.pumpAndSettle();
    expect(tester.widget<EditableText>(startInput).controller.text, isEmpty);
    expectNoLayoutException(tester, '清除日期后字段不应溢出');

    await tester.tap(find.byKey(AuditFilterBar.endDateCalendarKey));
    await tester.pumpAndSettle();
    expect(find.byType(DatePickerDialog), findsOneWidget);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(find.byType(DatePickerDialog), findsNothing);
    expectNoLayoutException(tester, '日期选择器关闭后页面不应溢出');
  });

  testWidgets('referenceWidthWideTableSurvivesLargeTextWithoutClipping', (
    WidgetTester tester,
  ) async {
    await pumpWithTextScale(
      tester,
      width: auditReferencePageWidth,
      textScale: 1.3,
      repository: repositoryWithEntries(),
    );

    expectNoLayoutException(tester, '1600×900、1.3 字号下不应有溢出');
    // 固定列随字号放大，但仍保留宽表；结果标签文字与图标保持完整。
    expect(find.text(AuditTexts.timeColumn), findsOneWidget);
    expect(find.text(AuditTexts.successLabel), findsWidgets);
    expect(find.text(AuditTexts.failureLabel), findsOneWidget);
    expect(find.text('重置人员密码'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle_outline), findsWidgets);
    expect(find.byIcon(Icons.error_outline), findsOneWidget);
    expectDateTextFullyVisible(tester);
  });

  testWidgets('wideTableFallsBackToStackedCardsAtLargeText', (
    WidgetTester tester,
  ) async {
    await pumpWithTextScale(
      tester,
      width: auditReferencePageWidth,
      textScale: 1.6,
      repository: repositoryWithEntries(),
    );

    expectNoLayoutException(tester, '倍率较大时应改用堆叠卡片而不是压缩宽表');
    expect(find.text(AuditTexts.timeColumn), findsNothing);
    // 堆叠卡片不隐藏操作者、动作、目标与结果文字。
    expect(find.text('管理员甲'), findsWidgets);
    expect(find.text('重置人员密码'), findsWidgets);
    expect(find.text('目标：人员 #42'), findsWidgets);
    expect(find.text(AuditTexts.successLabel), findsWidgets);
    expect(find.text(AuditTexts.failureLabel), findsWidgets);
  });

  testWidgets('narrowLargeTextFilterWrapsThenScrollsOnlyWhenNeeded', (
    WidgetTester tester,
  ) async {
    for (final (double width, double textScale, bool expectsScroll)
        in <(double, double, bool)>[
          (320, 1.3, false),
          (320, 2.0, true),
          (240, 2.0, true),
        ]) {
      await pumpWithTextScale(
        tester,
        width: width,
        textScale: textScale,
        repository: repositoryWithEntries(),
      );

      expectNoLayoutException(tester, '$width@$textScale 筛选区不应溢出');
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
      expectDateTextFullyVisible(tester);

      final Finder fieldsScroll = find.descendant(
        of: find.byType(AuditFilterBar),
        matching: find.byWidgetPredicate(
          (Widget widget) =>
              widget is SingleChildScrollView &&
              widget.scrollDirection == Axis.horizontal,
        ),
      );
      if (expectsScroll) {
        expect(fieldsScroll, findsOneWidget, reason: '极窄页面应可横向滚动查看字段');
        final Scrollbar scrollbar = tester.widget<Scrollbar>(
          find.descendant(
            of: find.byType(AuditFilterBar),
            matching: find.byType(Scrollbar),
          ),
        );
        expect(scrollbar.thumbVisibility, isTrue);
        expect(scrollbar.thickness, 4, reason: '主题默认 0 厚度，这里必须给出可见提示');
        expect(
          tester.getSize(find.byKey(AuditFilterBar.startDateKey)).width,
          greaterThan(tester.getSize(fieldsScroll).width),
          reason: '字段本身应保留完整日期所需宽度，由筛选区提供横向滚动',
        );
      } else {
        expect(fieldsScroll, findsNothing, reason: '仍能单列放下时不应出现横向滚动');
      }

      await scrollListTo(tester, find.byKey(AdminAuditPage.nextPageKey));
      expectNoLayoutException(tester, '$width@$textScale 翻页区不应溢出');
      expect(find.byKey(AdminAuditPage.previousPageKey), findsOneWidget);
      expect(find.byKey(AdminAuditPage.nextPageKey), findsOneWidget);
    }
  });

  testWidgets('pagerStaysReachableAndOperableAtNarrowLargeText', (
    WidgetTester tester,
  ) async {
    final FakeAdminAuditRepository repository = repositoryWithEntries(
      total: 40,
      last: false,
    );
    await pumpWithTextScale(
      tester,
      width: 320,
      textScale: 2.0,
      repository: repository,
    );

    expect(find.text(AuditTexts.countSummary(total: 40)), findsOneWidget);
    await scrollListTo(tester, find.byKey(AdminAuditPage.nextPageKey));
    expectNoLayoutException(tester, '窄屏翻页区不应溢出');
    expect(
      tester.getBottomLeft(find.byKey(AdminAuditPage.nextPageKey)).dy,
      lessThanOrEqualTo(900),
    );

    await tester.tap(find.byKey(AdminAuditPage.nextPageKey));
    await tester.pumpAndSettle();
    expect(repository.lastQuery.page, 1);
    expect(find.text(AuditTexts.pageLabel(1)), findsOneWidget);
  });

  testWidgets('detailStaysReadableAtNarrowLargeTextWithLongJsonKeys', (
    WidgetTester tester,
  ) async {
    const String longKey =
        'extremelyLongFieldNameForResponsiveLayoutVerification';
    final AuditEntry longEntry = AuditEntry(
      id: '8',
      occurredAt: DateTime.utc(2026, 10, 25, 3),
      actorUserId: '7',
      actorName: '管理员甲',
      actorPosition: '管理员',
      actionCode: AuditAction.taskUpdate.code,
      targetTypeCode: AuditTargetType.task.code,
      targetId: '9',
      beforeJson: <String, dynamic>{
        longKey: 'a long value that must wrap inside the audit snapshot',
      },
      afterJson: <String, dynamic>{'status': 'DONE'},
    );
    final FakeAdminAuditRepository repository = FakeAdminAuditRepository(
      handler: (AuditQuery query) =>
          Future<AuditPage>.value(auditPageOf(<AuditEntry>[longEntry])),
    );
    await pumpWithTextScale(
      tester,
      width: 360,
      textScale: 2.0,
      repository: repository,
    );

    final Finder toggle = find.byKey(
      const ValueKey<String>('audit-detail-toggle-8'),
    );
    await scrollListTo(tester, toggle);
    await tester.tap(toggle);
    await tester.pumpAndSettle();

    expectNoLayoutException(tester, '窄屏大字号详情不应溢出');
    expect(find.text(AuditTexts.detailTitle), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('audit-json-tree-before')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('audit-json-tree-after')),
      findsOneWidget,
    );
    expect(find.text('$longKey: '), findsOneWidget);
    expect(
      find.text('"a long value that must wrap inside the audit snapshot"'),
      findsOneWidget,
    );

    final Finder copy = find.byKey(const ValueKey<String>('audit-copy-8'));
    await tester.ensureVisible(copy);
    await tester.pumpAndSettle();
    expectNoLayoutException(tester, '详情底部复制入口应可滚动到达');
  });

  testWidgets('detailUsesThreeColumnsAtReferenceAndStacksAtLargeText', (
    WidgetTester tester,
  ) async {
    Future<void> openDetail(WidgetTester tester) async {
      final Finder toggle = find.byKey(
        const ValueKey<String>('audit-detail-toggle-6'),
      );
      await scrollListTo(tester, toggle);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expectNoLayoutException(tester, '展开详情不应溢出');
    }

    await pumpWithTextScale(
      tester,
      width: auditReferencePageWidth,
      textScale: 1.0,
      repository: repositoryWithEntries(),
    );
    await openDetail(tester);
    final Finder before = find.byKey(const ValueKey<String>('audit-before-6'));
    final Finder after = find.byKey(const ValueKey<String>('audit-after-6'));
    expect(
      tester.getTopLeft(before).dy,
      closeTo(tester.getTopLeft(after).dy, 0.5),
      reason: '参考宽度下 before/after 快照并排',
    );
    expect(tester.getTopLeft(before).dx, lessThan(tester.getTopLeft(after).dx));

    await pumpWithTextScale(
      tester,
      width: 1024,
      textScale: 1.3,
      repository: repositoryWithEntries(),
    );
    await openDetail(tester);
    expect(
      tester.getTopLeft(after).dy,
      greaterThan(tester.getTopLeft(before).dy),
      reason: '放大字号后快照改为纵向堆叠',
    );
    expect(
      tester.getTopLeft(after).dx,
      closeTo(tester.getTopLeft(before).dx, 0.5),
    );
  });

  testWidgets('emptyStateGrowsInsteadOfClippingAtNarrowLargeText', (
    WidgetTester tester,
  ) async {
    await pumpWithTextScale(
      tester,
      width: 320,
      textScale: 2.0,
      repository: FakeAdminAuditRepository(),
    );

    expectNoLayoutException(tester, '窄屏大字号空态不应被固定高度裁切');
    expect(find.text(AuditTexts.emptyTitle), findsOneWidget);
    expect(find.text(AuditTexts.emptyMessage), findsOneWidget);
    expect(find.byKey(AuditFilterBar.applyKey), findsOneWidget);
  });
}
