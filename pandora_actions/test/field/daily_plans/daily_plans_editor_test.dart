import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/daily_plans/daily_plan_models.dart';

import 'page_support.dart';
import 'support.dart';

Future<void> _openAdd(WidgetTester tester) async {
  await tester.tap(find.byKey(DailyPlansKeys.addButton));
  await tester.pumpAndSettle();
  expect(find.byKey(DailyPlansKeys.editor), findsOneWidget);
}

void main() {
  testWidgets('同一事项正在改期时编辑显示冲突提示且不重复提交', (tester) async {
    final plan = testPlan(1, DateTime.utc(2026, 11, 5, 9));
    final repo = FakeDailyPlansRepository(plans: [plan]);
    final controller = await pumpDailySection(tester, repository: repo);
    await tester.tap(find.byKey(DailyPlansKeys.bar(1)));
    await tester.pumpAndSettle();
    final pending = Completer<DailyPlan>();
    repo.onUpdate = (id, content, instant) => pending.future;
    final move = controller.move(plan, DateTime.utc(2026, 11, 6));
    await tester.tap(find.byKey(DailyPlansKeys.editorSave));
    await tester.pump();
    expect(find.text('该事项正在保存，请稍后再试。'), findsOneWidget);
    expect(repo.updates, hasLength(1));
    pending.complete(
      plan.copyWith(startInstant: testInstant(2026, 11, 6, 9, 0)),
    );
    await move;
  });
  testWidgets('超出内容长度时本地提示且不发送请求', (tester) async {
    final repo = FakeDailyPlansRepository();
    await pumpDailySection(tester, repository: repo);
    await _openAdd(tester);
    await tester.enterText(find.byKey(DailyPlansKeys.editorContent), 'a' * 201);
    await tester.tap(find.byKey(DailyPlansKeys.editorSave));
    await tester.pumpAndSettle();
    expect(find.text('事项内容不能超过 200 个字符。'), findsOneWidget);
    expect(repo.creates, isEmpty);
    await tester.enterText(find.byKey(DailyPlansKeys.editorContent), '修正后的内容');
    await tester.pump();
    expect(find.text('事项内容不能超过 200 个字符。'), findsNothing);
  });

  testWidgets('表情按UTF-16长度校验200边界', (tester) async {
    final repo = FakeDailyPlansRepository();
    await pumpDailySection(tester, repository: repo);
    await _openAdd(tester);
    await tester.enterText(
      find.byKey(DailyPlansKeys.editorContent),
      '😀' * 101,
    );
    await tester.tap(find.byKey(DailyPlansKeys.editorSave));
    await tester.pumpAndSettle();
    expect(find.text('事项内容不能超过 200 个字符。'), findsOneWidget);
    expect(repo.creates, isEmpty);
    await tester.enterText(
      find.byKey(DailyPlansKeys.editorContent),
      '😀' * 100,
    );
    await tester.tap(find.byKey(DailyPlansKeys.editorSave));
    await tester.pumpAndSettle();
    expect(repo.creates.single.content.length, 200);
  });
  testWidgets('新建每日事项可选择起始日期并保存', (WidgetTester tester) async {
    final repo = FakeDailyPlansRepository();
    final controller = await pumpDailySection(tester, repository: repo);
    await _openAdd(tester);
    expect(find.text('时间'), findsNothing);
    expect(find.text('时刻'), findsNothing);
    expect(find.text('开始日期与时间'), findsOneWidget);
    expect(find.text('结束日期与时间'), findsOneWidget);
    await tester.enterText(find.byKey(DailyPlansKeys.editorContent), ' 新事项 ');
    await tester.tap(find.byKey(DailyPlansKeys.editorDate));
    await tester.pumpAndSettle();
    final Finder six = find.descendant(
      of: find.byType(Dialog),
      matching: find.text('6'),
    );
    expect(six, findsOneWidget);
    await tester.tap(six);
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(of: find.byType(Dialog), matching: find.text('确定')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(DailyPlansKeys.editorSave));
    await tester.pumpAndSettle();
    expect(repo.creates.single.content, '新事项');
    expect(
      DailyPlanTimes.encodeInstant(
        controller.businessTime,
        repo.creates.single.startInstant,
      ),
      '2026-11-05T16:00:00.000Z',
    );
    expect(find.byKey(DailyPlansKeys.editor), findsNothing);
  });

  testWidgets('表单编辑保留原时分', (WidgetTester tester) async {
    final old = testPlan(
      1,
      DateTime.utc(2026, 11, 5, 14, 30, 45, 123),
      content: '旧内容',
    );
    final repo = FakeDailyPlansRepository(plans: <DailyPlan>[old]);
    final controller = await pumpDailySection(tester, repository: repo);
    await tester.tap(find.byKey(DailyPlansKeys.bar(1)));
    await tester.pumpAndSettle();
    expect(find.byKey(DailyPlansKeys.editor), findsOneWidget);
    await tester.enterText(find.byKey(DailyPlansKeys.editorContent), '新内容');
    await tester.tap(find.byKey(DailyPlansKeys.editorDate));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(of: find.byType(Dialog), matching: find.text('6')),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(of: find.byType(Dialog), matching: find.text('确定')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(DailyPlansKeys.editorSave));
    await tester.pumpAndSettle();
    expect(
      DailyPlanTimes.encodeInstant(
        controller.businessTime,
        repo.updates.single.startInstant!,
      ),
      '2026-11-06T06:30:00.000Z',
    );
    expect(find.byKey(DailyPlansKeys.editor), findsNothing);
  });

  testWidgets('仅改内容保留原时分', (WidgetTester tester) async {
    final old = testPlan(
      1,
      DateTime.utc(2026, 11, 5, 14, 30, 45, 123),
      content: '旧内容',
    );
    final repo = FakeDailyPlansRepository(plans: <DailyPlan>[old]);
    final controller = await pumpDailySection(tester, repository: repo);
    await tester.tap(find.byKey(DailyPlansKeys.bar(1)));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(DailyPlansKeys.editorContent), '只改内容');
    await tester.tap(find.byKey(DailyPlansKeys.editorSave));
    await tester.pumpAndSettle();
    expect(
      DailyPlanTimes.encodeInstant(
        controller.businessTime,
        repo.updates.single.startInstant!,
      ),
      '2026-11-05T06:30:00.000Z',
    );
    expect(find.byKey(DailyPlansKeys.editor), findsNothing);
  });

  testWidgets('空内容不发送请求且显示必填错误', (WidgetTester tester) async {
    final repo = FakeDailyPlansRepository();
    await pumpDailySection(tester, repository: repo);
    await _openAdd(tester);
    await tester.tap(find.byKey(DailyPlansKeys.editorSave));
    await tester.pump();
    expect(find.text('请填写事项内容。'), findsOneWidget);
    expect(repo.creates, isEmpty);
    expect(find.byKey(DailyPlansKeys.editor), findsOneWidget);
  });

  testWidgets('删除成功后移除条目且失败时保留并显示错误', (WidgetTester tester) async {
    final plan = testPlan(1, DateTime.utc(2026, 11, 5, 9), content: '待删除');
    final repo = FakeDailyPlansRepository(plans: <DailyPlan>[plan]);
    await pumpDailySection(tester, repository: repo);
    await tester.tap(find.byKey(DailyPlansKeys.bar(1)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(DailyPlansKeys.editorDelete));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('删除').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    expect(repo.deletes, <int>[1]);
    expect(find.byKey(DailyPlansKeys.bar(1)), findsNothing);
    expect(find.byKey(DailyPlansKeys.editor), findsNothing);
  });

  testWidgets('删除失败保留条目并显示可读错误', (WidgetTester tester) async {
    final plan = testPlan(1, DateTime.utc(2026, 11, 5, 9), content: '待删除');
    final repo = FakeDailyPlansRepository(plans: <DailyPlan>[plan])
      ..onDelete = (_) => Future<void>.error(
        const DailyPlansFailure(
          DailyPlansFailureKind.network,
          '网络不可用，请检查连接后重试。',
        ),
      );
    await pumpDailySection(tester, repository: repo);
    await tester.tap(find.byKey(DailyPlansKeys.bar(1)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(DailyPlansKeys.editorDelete));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('删除').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('网络不可用，请检查连接后重试。'), findsOneWidget);
    expect(find.byKey(DailyPlansKeys.editor), findsOneWidget);
    expect(find.byKey(DailyPlansKeys.bar(1)), findsOneWidget);
  });

  testWidgets('长每日事项内容编辑可读完整原文', (WidgetTester tester) async {
    final String long = '长内容${'很长的计划正文' * 40}';
    final plan = testPlan(1, DateTime.utc(2026, 11, 5, 9), content: long);
    await pumpDailySection(
      tester,
      repository: FakeDailyPlansRepository(plans: <DailyPlan>[plan]),
    );
    await tester.tap(find.byKey(DailyPlansKeys.bar(1)));
    await tester.pumpAndSettle();
    final EditableText field = tester.widget<EditableText>(
      find.descendant(
        of: find.byKey(DailyPlansKeys.editorContent),
        matching: find.byType(EditableText),
      ),
    );
    expect(field.controller.text, long);
    expect(find.byKey(DailyPlansKeys.editor), findsOneWidget);
  });
}
