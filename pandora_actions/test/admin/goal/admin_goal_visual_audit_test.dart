import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/pages/admin_goal_page.dart';
import 'package:pandora_actions/admin/shell/admin_routes.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import '../ui_audit/web_ui_audit_support.dart';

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
}
