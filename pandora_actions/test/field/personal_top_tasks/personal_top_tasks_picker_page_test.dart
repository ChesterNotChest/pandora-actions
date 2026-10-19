import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/personal_top_tasks/personal_top_tasks_models.dart';
import 'package:pandora_actions/field/features/personal_top_tasks/personal_top_tasks_repository.dart';

import 'fake_personal_top_tasks_repository.dart';
import 'page_test_harness.dart';

/// 反复上拉候选列表到底：既触发「按视口可见需求加载下一页」，也把末尾条目滚进视口。
///
/// 起点取列表右侧的**非文本区**：行内单行文本自身注册了纵向识别器
/// （`core/ui/paper_overflow_text.dart`），在文本上起的纵向拖动会被它接管，
/// 父级列表因此不滚动；该公共缺陷已按复现记录报父，本用例用真实手势滚动而不掩盖它。
Future<void> scrollCandidatesToEnd(WidgetTester tester) async {
  final Rect listRect = tester.getRect(
    find.byKey(const Key('personal-top-tasks-candidate-list')),
  );
  final Offset dragStart = Offset(listRect.right - 8, listRect.center.dy);
  for (int i = 0; i < 8; i++) {
    await tester.dragFrom(dragStart, const Offset(0, -400));
    await tester.pump();
    await tester.pump(kAsyncSettle);
  }
}

void main() {
  group('进入与预先勾选', () {
    testWidgets('已入选条目预先勾选、显示已选数量、不被过滤掉', (WidgetTester tester) async {
      final FakePersonalTopTasksRepository repository =
          FakePersonalTopTasksRepository(
            saved: <PersonalTopTaskSummary>[
              ongoingTask('t1'),
              ongoingTask('t3'),
            ],
            candidates: <PersonalTopTaskSummary>[
              ongoingTask('t1'),
              ongoingTask('t2'),
              ongoingTask('t3'),
            ],
          );
      await pumpPersonalTopTasksPage(tester, repository: repository);
      await enterEditMode(tester);
      await openPicker(tester);

      expect(find.text('选择任务'), findsOneWidget);
      expect(find.text('已选 2/10'), findsOneWidget);
      expect(find.textContaining('只显示与本人有效关联'), findsNothing);
      // 已入选条目仍在列（不被过滤），并且预先勾选。
      expect(
        find.byKey(const Key('personal-top-tasks-candidate-t1')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('personal-top-tasks-candidate-t3')),
        findsOneWidget,
      );
      final PaperCheckboxField checked = tester.widget<PaperCheckboxField>(
        find.byKey(const Key('personal-top-tasks-candidate-check-t1')),
      );
      final PaperCheckboxField unchecked = tester.widget<PaperCheckboxField>(
        find.byKey(const Key('personal-top-tasks-candidate-check-t2')),
      );
      expect(checked.value, isTrue);
      expect(unchecked.value, isFalse);
    });

    testWidgets('候选范围不扩大：只呈现本人有效关联且可查看的条目', (WidgetTester tester) async {
      final FakePersonalTopTasksRepository repository =
          FakePersonalTopTasksRepository(
            saved: <PersonalTopTaskSummary>[ongoingTask('t1')],
            candidates: <PersonalTopTaskSummary>[
              ongoingTask('t1'),
              ongoingTask('t2'),
            ],
          );
      await pumpPersonalTopTasksPage(tester, repository: repository);
      await enterEditMode(tester);
      await openPicker(tester);

      expect(
        find.byKey(const Key('personal-top-tasks-candidate-item-t1')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('personal-top-tasks-candidate-item-t2')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('personal-top-tasks-candidate-t3')),
        findsNothing,
      );
      expect(find.textContaining('全公司'), findsNothing);
    });

    testWidgets('候选为空时给出空状态，不伪造条目', (WidgetTester tester) async {
      final FakePersonalTopTasksRepository repository =
          FakePersonalTopTasksRepository(
            saved: <PersonalTopTaskSummary>[ongoingTask('t1')],
          );
      await pumpPersonalTopTasksPage(tester, repository: repository);
      await enterEditMode(tester);
      await openPicker(tester);

      expect(find.text('没有可选择的任务'), findsOneWidget);
      expect(
        find.byKey(const Key('personal-top-tasks-candidate-t1')),
        findsNothing,
      );
    });

    testWidgets('候选首取失败可重试，重试后展示候选', (WidgetTester tester) async {
      final FakePersonalTopTasksRepository repository =
          FakePersonalTopTasksRepository(
            saved: <PersonalTopTaskSummary>[ongoingTask('t1')],
            candidates: <PersonalTopTaskSummary>[
              ongoingTask('t1'),
              ongoingTask('t2'),
            ],
          );
      repository.candidateFailure = const PersonalTopTasksFailure(
        kind: PersonalTopTasksFailureKind.unknown,
        message: '候选读取失败：服务不可达',
      );
      await pumpPersonalTopTasksPage(tester, repository: repository);
      await enterEditMode(tester);
      await openPicker(tester);

      // 标题与说明都会出现，这里断言说明里的唯一片段。
      expect(find.textContaining('服务不可达'), findsOneWidget);

      repository.candidateFailure = null;
      final AsyncRegion region = tester.widget<AsyncRegion>(
        find.byType(AsyncRegion),
      );
      region.onRetry?.call();
      await tester.pump();
      await tester.pump(kAsyncSettle);

      expect(
        find.byKey(const Key('personal-top-tasks-candidate-t2')),
        findsOneWidget,
      );
    });
  });

  group('勾选、跨页保留与确认', () {
    testWidgets('跨分页勾选保留，确认后存续保序、新增按勾选顺序追加', (WidgetTester tester) async {
      final FakePersonalTopTasksRepository repository =
          FakePersonalTopTasksRepository(
            saved: <PersonalTopTaskSummary>[
              ongoingTask('t1'),
              ongoingTask('t2'),
            ],
            candidates: manyTasks(22),
          );
      await pumpPersonalTopTasksPage(tester, repository: repository);
      await enterEditMode(tester);
      await openPicker(tester);

      // 第一页勾一项，移出原有一项。
      await tester.tap(
        find.byKey(const Key('personal-top-tasks-candidate-t5')),
      );
      await tester.pump();
      await tester.tap(
        find.byKey(const Key('personal-top-tasks-candidate-t1')),
      );
      await tester.pump();
      expect(find.text('已选 2/10'), findsOneWidget);

      // 滚到底触发下一页，之前的分页勾选保留。
      await scrollCandidatesToEnd(tester);
      expect(repository.candidateOffsets.length, greaterThanOrEqualTo(2));
      expect(repository.candidateOffsets.first, 0);
      expect(find.text('已选 2/10'), findsOneWidget);

      final Finder lastCandidate = find.byKey(
        const Key('personal-top-tasks-candidate-t22'),
      );
      await tester.ensureVisible(lastCandidate);
      await tester.pump();
      await tester.tap(lastCandidate);
      await tester.pump();
      expect(find.text('已选 3/10'), findsOneWidget);

      await tester.tap(
        find.byKey(const Key('personal-top-tasks-picker-confirm')),
      );
      await tester.pump();
      await tester.pump(kAsyncSettle);

      // 回到编辑页；原存续 t2 保序在前，新增按本次勾选顺序（t5、t22）追加。
      expect(
        find.byKey(const Key('personal-top-tasks-candidate-list')),
        findsNothing,
      );
      expect(visibleOrder(tester, <String>['t2', 't5', 't22']), <String>[
        't2',
        't5',
        't22',
      ]);
      expect(
        find.byKey(const Key('personal-top-tasks-unsaved-hint')),
        findsOneWidget,
      );
      // 确认只改草稿：尚未保存，也没有写入请求。
      expect(repository.saveCalls, isEmpty);
    });

    testWidgets('确认不等于已保存：保存后才写入服务端', (WidgetTester tester) async {
      final FakePersonalTopTasksRepository repository =
          FakePersonalTopTasksRepository(
            saved: <PersonalTopTaskSummary>[ongoingTask('t1')],
            candidates: <PersonalTopTaskSummary>[
              ongoingTask('t1'),
              ongoingTask('t2'),
            ],
          );
      await pumpPersonalTopTasksPage(tester, repository: repository);
      await enterEditMode(tester);
      await openPicker(tester);

      await tester.tap(
        find.byKey(const Key('personal-top-tasks-candidate-t2')),
      );
      await tester.pump();
      await tester.tap(
        find.byKey(const Key('personal-top-tasks-picker-confirm')),
      );
      await tester.pump();
      await tester.pump(kAsyncSettle);
      expect(repository.saveCalls, isEmpty);

      await tester.tap(find.byKey(const Key('personal-top-tasks-save')));
      await tester.pump();
      await tester.pump(kAsyncSettle);

      expect(repository.saveCalls, <List<String>>[
        <String>['t1', 't2'],
      ]);
      expect(
        find.byKey(const Key('personal-top-tasks-unsaved-hint')),
        findsNothing,
      );
    });

    testWidgets('取消返回不改变进入选择前的名单与顺序', (WidgetTester tester) async {
      final FakePersonalTopTasksRepository repository =
          FakePersonalTopTasksRepository(
            saved: <PersonalTopTaskSummary>[
              ongoingTask('t1'),
              ongoingTask('t2'),
            ],
            candidates: manyTasks(3),
          );
      await pumpPersonalTopTasksPage(tester, repository: repository);
      await enterEditMode(tester);
      await openPicker(tester);

      await tester.tap(
        find.byKey(const Key('personal-top-tasks-candidate-t3')),
      );
      await tester.pump();
      await tester.tap(
        find.byKey(const Key('personal-top-tasks-candidate-t1')),
      );
      await tester.pump();
      expect(find.text('已选 2/10'), findsOneWidget);

      await tester.tap(
        find.byKey(const Key('personal-top-tasks-picker-cancel')),
      );
      await tester.pump();
      await tester.pump(kAsyncSettle);

      expect(visibleOrder(tester, <String>['t1', 't2', 't3']), <String>[
        't1',
        't2',
      ]);
      expect(
        find.byKey(const Key('personal-top-tasks-unsaved-hint')),
        findsNothing,
      );
      expect(repository.saveCalls, isEmpty);

      // 选择列表是页内模式：打开时拦截系统返回（等同取消），关闭后恢复。
      await openPicker(tester);
      expect(
        tester.widget<PopScope<Object?>>(find.byType(PopScope<Object?>)).canPop,
        isFalse,
      );
      await tester.tap(
        find.byKey(const Key('personal-top-tasks-picker-cancel')),
      );
      await tester.pump();
      await tester.pump(kAsyncSettle);
      expect(
        tester.widget<PopScope<Object?>>(find.byType(PopScope<Object?>)).canPop,
        isTrue,
      );
    });

    testWidgets('第 11 条勾选被拒绝并给出明确文字，候选列表不受上限影响', (WidgetTester tester) async {
      final FakePersonalTopTasksRepository repository =
          FakePersonalTopTasksRepository(
            saved: manyTasks(10),
            candidates: manyTasks(12),
          );
      await pumpPersonalTopTasksPage(tester, repository: repository);
      await enterEditMode(tester);
      await openPicker(tester);

      expect(find.text('已选 10/10'), findsOneWidget);

      await scrollCandidatesToEnd(tester);
      final Finder eleventh = find.byKey(
        const Key('personal-top-tasks-candidate-t11'),
      );
      await tester.ensureVisible(eleventh);
      await tester.pump();
      await tester.tap(eleventh);
      await tester.pump();

      expect(find.text('已选 10/10'), findsOneWidget);
      expect(find.textContaining('最多 10 项'), findsOneWidget);
      // 列表仍可达全部候选（上限不截断读取）。
      final Finder twelfth = find.byKey(
        const Key('personal-top-tasks-candidate-t12'),
      );
      await tester.ensureVisible(twelfth);
      await tester.pump();
      expect(twelfth, findsOneWidget);
    });
  });
}
