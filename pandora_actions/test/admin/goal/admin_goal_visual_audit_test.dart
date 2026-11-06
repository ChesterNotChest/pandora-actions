import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/pages/admin_goal_page.dart';
import 'package:pandora_actions/admin/shell/admin_routes.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import '../ui_audit/web_ui_audit_support.dart';
import 'fake_goal_repository.dart';

/// 1493×722 亮/暗主题实际渲染审计。
///
/// 输出到 `.cache/ui-audit/admin-goal-closure/`，同时断言：
/// - 两栏等高且不溢出；
/// - 页内主要动作可命中；
/// - 标题、字段、状态与保存动作在视口内可读。
void main() {
  final Directory output = Directory(
    '${Directory.current.parent.path}'
    '${Platform.pathSeparator}.cache'
    '${Platform.pathSeparator}ui-audit'
    '${Platform.pathSeparator}admin-goal-closure',
  )..createSync(recursive: true);

  for (final (Brightness brightness, String name) in <(Brightness, String)>[
    (Brightness.light, 'light'),
    (Brightness.dark, 'dark'),
  ]) {
    testWidgets('1493x722 $name：目标页可点可读且无布局异常', (WidgetTester tester) async {
      await pumpAuditPage(
        tester,
        viewport: const Size(1493, 722),
        location: AdminRoutes.goals,
        brightness: brightness,
        page: AdminGoalPage(repository: auditGoalRepository()),
      );

      final List<String> layoutErrors = drainLayoutExceptions(tester);
      expect(layoutErrors, isEmpty, reason: '目标页不应有溢出：$layoutErrors');

      final Rect config = tester.getRect(
        find.byKey(const ValueKey<String>('goal-config-column')),
      );
      final Rect pool = tester.getRect(
        find.byKey(const ValueKey<String>('goal-pool-column')),
      );
      auditMeasure('goal.1493x722.$name.config', config);
      auditMeasure('goal.1493x722.$name.pool', pool);
      expect(config.top, moreOrLessEquals(pool.top, epsilon: 0.1));
      expect(config.bottom, moreOrLessEquals(pool.bottom, epsilon: 0.1));
      expect(config.height, moreOrLessEquals(pool.height, epsilon: 0.1));
      expect(config.height, greaterThanOrEqualTo(500));

      for (final Finder action in <Finder>[
        find.widgetWithText(PaperButton, '新建目标'),
        find.widgetWithText(PaperButton, '选择目标…'),
        find.widgetWithText(PaperButton, '查看归档目标'),
      ]) {
        expect(action, findsOneWidget);
        expect(action.hitTestable(), findsOneWidget);
        final Rect rect = tester.getRect(action);
        expect(rect.left, greaterThanOrEqualTo(0));
        expect(rect.top, greaterThanOrEqualTo(0));
        expect(rect.right, lessThanOrEqualTo(1493));
        expect(rect.bottom, lessThanOrEqualTo(722));
      }

      expect(find.text('公司十大目标'), findsOneWidget);
      expect(find.text('目标池'), findsOneWidget);
      expect(find.text('已选 6/10'), findsOneWidget);
      // 列内容宽 542 时目标池使用紧凑行：字段不消失，只是与动作分行。
      if (find.text('目标原文').evaluate().isNotEmpty) {
        expect(find.text('创建者'), findsOneWidget);
        expect(find.text('最近编辑时间'), findsOneWidget);
      } else {
        expect(find.textContaining('创建者：'), findsWidgets);
        expect(find.textContaining('最近编辑：'), findsWidgets);
        expect(find.text('进行中'), findsWidgets);
      }
      expect(find.text('保存配置'), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('goal-config-handle-g-long-1')),
        findsOneWidget,
      );
      expect(
        find
            .byKey(const ValueKey<String>('goal-config-handle-g-long-1'))
            .hitTestable(),
        findsOneWidget,
      );

      final Rect save = tester.getRect(
        find.widgetWithText(PaperButton, '保存配置'),
      );
      auditMeasure('goal.1493x722.$name.save', save);
      expect(save.bottom, lessThanOrEqualTo(722));

      final String file = await captureAuditPng(
        tester,
        'goal-1493x722-$name',
        directory: output,
      );
      expect(File(file).existsSync(), isTrue);
      expect(File(file).lengthSync(), greaterThan(1000));
      auditNote('goal screenshot $name -> $file');
    });
  }

  testWidgets('1600x900 十项配置与底部操作同时可见', (WidgetTester tester) async {
    final List<AdminGoal> ongoing = <AdminGoal>[
      for (int i = 1; i <= 10; i++)
        fakeGoal('g-ten-$i', text: '第 $i 条公司十大目标：把跨境履约时效压缩到 48 小时以内并完成全链路可视化'),
    ];
    final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
      ongoing: ongoing,
      configIds: <String>[for (int i = 1; i <= 10; i++) 'g-ten-$i'],
    );
    await pumpAuditPage(
      tester,
      viewport: const Size(1600, 900),
      location: AdminRoutes.goals,
      page: AdminGoalPage(repository: repository),
    );

    expect(drainLayoutExceptions(tester), isEmpty, reason: '十项目标页不得溢出');
    expect(find.text('已选 10/10'), findsOneWidget);

    final Rect config = tester.getRect(
      find.byKey(const ValueKey<String>('goal-config-column')),
    );
    final Rect save = tester.getRect(find.widgetWithText(PaperButton, '保存配置'));
    final Rect revert = tester.getRect(
      find.widgetWithText(PaperButton, '撤销修改'),
    );
    auditMeasure('goal.ten.1600x900.config', config);
    auditMeasure('goal.ten.1600x900.save', save);
    auditMeasure('goal.ten.1600x900.revert', revert);

    // 十项必须逐项落在配置列内，且第十项与底部动作不重叠。
    for (int i = 1; i <= 10; i++) {
      final Finder row = find.byKey(
        ValueKey<String>('goal-config-row-g-ten-$i'),
      );
      expect(row, findsOneWidget, reason: '第 $i 项应已构建');
      expect(row.hitTestable(), findsOneWidget, reason: '第 $i 项应可命中');
      final Rect rect = tester.getRect(row);
      expect(rect.top, greaterThanOrEqualTo(config.top));
      expect(rect.bottom, lessThanOrEqualTo(config.bottom));
      if (i == 10) {
        auditMeasure('goal.ten.1600x900.row10', rect);
        expect(
          rect.bottom,
          lessThanOrEqualTo(save.top),
          reason: '第十项必须完整位于底部操作上方，不能被页脚遮住',
        );
      }
    }
    expect(
      find.byKey(const ValueKey<String>('goal-config-handle-g-ten-10')),
      findsOneWidget,
    );
    expect(
      find
          .byKey(const ValueKey<String>('goal-config-handle-g-ten-10'))
          .hitTestable(),
      findsOneWidget,
      reason: '第十项拖动把手仍可操作',
    );
    expect(
      find
          .byKey(const ValueKey<String>('goal-config-remove-g-ten-10'))
          .hitTestable(),
      findsOneWidget,
      reason: '第十项移出按钮仍可操作',
    );
    expect(
      find.widgetWithText(PaperButton, '保存配置').hitTestable(),
      findsOneWidget,
      reason: '底部保存动作必须可见可命中',
    );
    expect(save.bottom, lessThanOrEqualTo(900));

    final String file = await captureAuditPng(
      tester,
      'goal-ten-1600x900-light',
      directory: output,
    );
    expect(File(file).existsSync(), isTrue);
    auditNote('goal ten items screenshot -> $file');
  });

  testWidgets('1600x900 目标池十行与第十行归档操作不被底部遮挡', (WidgetTester tester) async {
    final List<AdminGoal> ongoing = <AdminGoal>[
      for (int i = 1; i <= 10; i++)
        fakeGoal('g-pool-$i', text: '第 $i 条进行中的目标：把跨境履约时效压缩到 48 小时以内并完成全链路可视化'),
    ];
    final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
      ongoing: ongoing,
      configIds: <String>[for (int i = 1; i <= 10; i++) 'g-pool-$i'],
    );
    await pumpAuditPage(
      tester,
      viewport: const Size(1600, 900),
      location: AdminRoutes.goals,
      page: AdminGoalPage(repository: repository),
    );

    expect(drainLayoutExceptions(tester), isEmpty, reason: '十行目标池不得溢出');
    expect(find.text('没有更多了'), findsOneWidget);

    final Rect pool = tester.getRect(
      find.byKey(const ValueKey<String>('goal-pool-column')),
    );
    final Rect end = tester.getRect(find.text('没有更多了'));
    auditMeasure('goal.pool.ten.1600x900.pool', pool);
    auditMeasure('goal.pool.ten.1600x900.end', end);

    for (int i = 1; i <= 10; i++) {
      final Finder row = find.byKey(
        ValueKey<String>('goal-pool-row-g-pool-$i'),
      );
      expect(row, findsOneWidget, reason: '目标池第 $i 行应已构建');
      expect(row.hitTestable(), findsOneWidget, reason: '目标池第 $i 行应可命中');
      final Rect rect = tester.getRect(row);
      expect(rect.top, greaterThanOrEqualTo(pool.top));
      expect(rect.bottom, lessThanOrEqualTo(pool.bottom));
      if (i == 10) {
        auditMeasure('goal.pool.ten.1600x900.row10', rect);
        expect(
          rect.bottom,
          lessThanOrEqualTo(end.top),
          reason: '目标池第十行必须完整位于“没有更多了”上方',
        );
      }
    }

    final Finder archive = find.byKey(
      const ValueKey<String>('goal-pool-archive-g-pool-10'),
    );
    expect(archive, findsOneWidget);
    expect(archive.hitTestable(), findsOneWidget, reason: '第十行归档操作可命中');
    final Rect archiveRect = tester.getRect(archive);
    auditMeasure('goal.pool.ten.1600x900.archive10', archiveRect);
    expect(
      archiveRect.bottom,
      lessThanOrEqualTo(end.top),
      reason: '第十行归档按钮不得被底部结束提示遮挡',
    );
    expect(archiveRect.right, lessThanOrEqualTo(pool.right));

    final String file = await captureAuditPng(
      tester,
      'goal-pool-ten-1600x900-light',
      directory: output,
    );
    expect(File(file).existsSync(), isTrue);
    auditNote('goal pool ten rows screenshot -> $file');
  });
}
