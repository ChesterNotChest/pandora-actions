import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/theme/cheerful_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/annotations/annotation_repository.dart';
import 'package:pandora_actions/field/features/task_overview/task_overview_page.dart';
import 'package:pandora_actions/field/style/field_visual_style.dart';

import '../task_detail/fakes.dart' as detail;
import 'style_app_support.dart';
import 'style_preview_support.dart';

void main() {
  testWidgets('任务图案归页眉且搜索保留原宽度', (tester) async {
    addTearDown(() => resetPreviewView(tester));
    double? cheerfulWidth;
    for (final style in [FieldVisualStyle.cheerful, FieldVisualStyle.classic]) {
      final f = PreviewFixture();
      await pumpActualApp(tester, f, '/calendar/tasks', style: style);
      final page = find.byType(TaskOverviewPage);
      final search = find.descendant(
        of: page,
        matching: find.byType(TextField),
      );
      final width = tester.getSize(search).width;
      if (style == FieldVisualStyle.cheerful) {
        cheerfulWidth = width;
        final art = find.byKey(const ValueKey('cheerful-header-art'));
        final back = find.bySemanticsLabel('返回');
        expect(art, findsOneWidget);
        expect(
          tester.getCenter(art).dy,
          closeTo(tester.getCenter(back).dy, .1),
        );
        expect(
          tester.getCenter(art).dx,
          greaterThan(tester.getCenter(back).dx),
        );
        expect(
          find.descendant(
            of: page,
            matching: find.byKey(const ValueKey('cheerful-content-art')),
          ),
          findsNothing,
        );
        expect(find.byType(CheerfulDoodleDivider), findsOneWidget);
      } else {
        expect(width, closeTo(cheerfulWidth!, .1));
        expect(find.byKey(const ValueKey('cheerful-header-art')), findsNothing);
      }
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      f.dispose();
    }
  });
  testWidgets('小装饰无命中且旧版和窄屏隔离', (tester) async {
    addTearDown(tester.view.reset);
    var taps = 0;
    Future<void> mount({
      double width = 390,
      double scale = 1,
      bool classic = false,
    }) async {
      tester.view.physicalSize = Size(width, 844);
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(
        MaterialApp(
          theme: classic
              ? AppTheme.fieldLight()
              : CheerfulTheme.of(Brightness.light),
          home: MediaQuery(
            data: MediaQueryData(
              size: Size(width, 844),
              textScaler: TextScaler.linear(scale),
            ),
            child: Scaffold(
              body: Column(
                children: [
                  const PaperCard(child: Text('真实正文')),
                  const CheerfulDoodleDivider(),
                  TextButton(
                    onPressed: () => taps++,
                    child: const Text('业务操作'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    await mount();
    final d = find.byType(CheerfulDoodleDivider);
    expect(tester.getSize(d).height, 12);
    expect(
      find.descendant(of: d, matching: find.byType(IgnorePointer)),
      findsOneWidget,
    );
    expect(
      find.descendant(of: d, matching: find.byType(ExcludeSemantics)),
      findsOneWidget,
    );
    final text = tester.getTopLeft(find.text('真实正文'));
    final card = tester.getTopLeft(find.byType(PaperCard));
    expect(text.dx - card.dx, greaterThanOrEqualTo(16));
    expect(text.dy - card.dy, greaterThanOrEqualTo(16));
    await tester.tap(find.text('业务操作'));
    expect(taps, 1);
    await mount(width: 320);
    expect(tester.getSize(d).height, 0);
    await mount(scale: 1.5);
    expect(tester.getSize(d).height, 0);
    await mount(classic: true);
    expect(tester.getSize(d).height, 0);
    final trimPaint = tester.widget<CustomPaint>(
      find.byKey(const ValueKey('cheerful-card-trim')),
    );
    expect(trimPaint.painter, isNull);
    expect(tester.takeException(), isNull);
  });
  testWidgets('总图册浅色主次页面与正常人员样例', (tester) async {
    await tester.runAsync(() async {
      await (FontLoader(
        AppTheme.fontFamily,
      )..addFont(rootBundle.load('assets/fonts/NotoSansSC-VF.ttf'))).load();
      await (FontLoader(
        'MaterialIcons',
      )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
    });
    addTearDown(() => resetPreviewView(tester));
    final entries = <Map<String, String>>[];
    final gaps = <Map<String, String>>[];
    Future<void> capture(String id, String title, String section) async {
      expect(tester.takeException(), isNull, reason: id);
      await savePreview(tester, id, folder: 'light-gallery');
      entries.add({
        'id': id,
        'title': title,
        'section': section,
        'variant': 'light',
        'path': 'outputs/style-review/light-gallery/$id.png',
      });
    }

    Future<void> settle() async {
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    Future<bool> bottom() async {
      final states = tester
          .stateList<ScrollableState>(find.byType(Scrollable))
          .where(
            (s) =>
                s.position.axis == Axis.vertical &&
                s.position.hasContentDimensions &&
                s.position.maxScrollExtent > 40,
          )
          .toList();
      if (states.isEmpty) return false;
      states.sort(
        (a, b) => b.position.viewportDimension.compareTo(
          a.position.viewportDimension,
        ),
      );
      final target = states.first.position;
      for (var pass = 0; pass < 3; pass++) {
        target.jumpTo(target.maxScrollExtent);
        await settle();
      }
      return true;
    }

    const titles = {
      'login': '登录',
      'home': '首页',
      'calendar': '公司日历（月）',
      'journal': '日志月历',
      'ai': 'AI分析',
      'profile': '我的与主题切换',
      'notifications': '通知列表',
      'notificationDetail': '通知详情',
      'taskOverview': '任务列表',
      'taskCreate': '新建任务',
      'taskDetail': '任务详情',
      'journalHistory': '历史日志',
      'journalSubordinates': '下属日志',
      'journalHistoryDetail': '历史日志阅读',
      'profileEdit': '个人信息编辑',
      'profilePassword': '修改密码',
      'calendarPersonalTopTasks': '个人十大任务',
      'legacyJournalPersonalTopTasks': '日志个人十大入口',
      'personCalendar': '员工视图（月）',
      'taskOverviewPendingReview': '待审核任务筛选',
      'customers': '客户列表',
      'customerDetail': '客户详情',
    };
    for (final entry in routeCases.entries) {
      final f = PreviewFixture(completePersonPreview: true);
      String route = entry.value;
      if (entry.key == 'personCalendar') route = '/people/77/calendar';
      if (entry.key == 'taskDetail') {
        route = '/task/1';
        f.detailRepo.view = detail.buildView(id: '1');
        f.annotationRepo.rows = [
          TargetComment(
            id: 1,
            body: '验收标准已补充，请查看。',
            author: '小李',
            createdAt: previewNow,
          ),
        ];
        f.annotationRepo.chosen = const [
          TagLabel(1, '产品', '#C8E9BC'),
          TagLabel(2, '协作', '#DAEDF8'),
        ];
      }
      await pumpActualApp(tester, f, route);
      if (entry.key == 'personCalendar') {
        expect(find.text('员工视图读取失败'), findsNothing);
        expect(f.personJournals.calls, isNotEmpty);
        expect(f.personOverview.calls, isNotEmpty);
      }
      await capture('route_${entry.key}', titles[entry.key]!, '主页面');
      if (['ai', 'profile', 'taskDetail', 'taskCreate'].contains(entry.key)) {
        if (await bottom()) {
          await capture(
            'route_${entry.key}_bottom',
            '${titles[entry.key]}（下半页）',
            '长页补充',
          );
        } else {
          gaps.add({'id': '${entry.key}_bottom', 'reason': '当前示例不需要或不支持纵向滚动'});
        }
      }
      if (entry.key == 'notifications') {
        final row = find.byKey(const ValueKey('notification-actions-1'));
        if (row.evaluate().isNotEmpty) {
          await tester.drag(row, const Offset(-240, 0));
          await settle();
          await capture('notifications_swipe', '通知左滑：设为未读与删除', '交互补充');
        } else {
          gaps.add({'id': 'notifications_swipe', 'reason': '示例通知行未出现'});
        }
      }
      if (entry.key == 'calendar' || entry.key == 'personCalendar') {
        for (final mode in ['week', 'day']) {
          final key = entry.key == 'calendar'
              ? 'calendar-mode-$mode'
              : 'person-calendar-mode-$mode';
          final control = find.byKey(ValueKey(key));
          if (control.evaluate().isEmpty) {
            gaps.add({'id': '${entry.key}_$mode', 'reason': '模式入口未出现'});
            continue;
          }
          await tester.ensureVisible(control);
          await tester.tap(control);
          await settle();
          await capture(
            '${entry.key}_$mode',
            '${entry.key == 'calendar' ? '公司日历' : '员工视图'}（${mode == 'week' ? '周' : '日'}）',
            '交互补充',
          );
        }
      }
      await tester.pumpWidget(const SizedBox.shrink());
      f.dispose();
    }
    const secondary = {
      'journal-editor': '日志编辑',
      'journal-read': '日志阅读（次级入口）',
      'journal-picker': '日志关联任务选择',
      'home-goals': '首页事件纪展开',
      'home-tasks': '首页任务看板展开',
      'tags': '标签管理',
      'task-create': '任务创建（次级入口）',
      'people': '人员选择器',
    };
    for (final entry in secondary.entries) {
      final f = PreviewFixture();
      await pumpPreview(
        tester,
        f,
        entry.key,
        theme: CheerfulTheme.of(Brightness.light),
      );
      await capture('secondary_${entry.key}', entry.value, '次级页面');
      if (entry.key == 'journal-editor' && await bottom()) {
        await capture('journal_editor_bottom', '日志编辑（下半页）', '长页补充');
      }
      await tester.pumpWidget(const SizedBox.shrink());
      f.dispose();
    }
    expect(entries.length, greaterThanOrEqualTo(28));
    await tester.runAsync(() async {
      final file = File('../outputs/style-review/light-gallery-manifest.json');
      file.writeAsStringSync(
        const JsonEncoder.withIndent('  ').convert({
          'version': '2026-11-13-light',
          'viewport': [390, 844],
          'pixelRatio': 2,
          'entries': entries,
          'gaps': gaps,
        }),
      );
    });
  });
}
