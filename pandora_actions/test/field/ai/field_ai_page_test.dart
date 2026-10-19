import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/ai/ai_analysis_models.dart';
import 'package:pandora_actions/field/features/ai/ai_analysis_repository.dart';
import 'package:pandora_actions/field/features/ai/ai_copy.dart';
import 'package:pandora_actions/field/features/ai/ai_keys.dart';
import 'package:pandora_actions/field/features/ai/ai_month.dart';
import 'package:pandora_actions/field/features/ai/ai_report_text.dart';
import 'package:pandora_actions/field/features/ai/ai_text_region.dart';
import 'package:pandora_actions/field/pages/field_ai_page.dart';

import 'ai_test_support.dart';

/// 宽版面：让单行文本不溢出，避免公共滚动组件的动画影响测试时序，
/// 同时保证整页内容一屏内全部构建（便于断言每个板块的实际呈现）。
const Size _surface = Size(1600, 3600);

Future<void> _pumpFrames(WidgetTester tester, [int frames = 5]) async {
  for (int i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

Future<void> _pumpPage(
  WidgetTester tester, {
  required AiAnalysisRepository repository,
  DateTime? now,
}) async {
  await tester.binding.setSurfaceSize(_surface);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(
        body: FieldAiPage(repository: repository, clock: () => now ?? kNow),
      ),
    ),
  );
  await _pumpFrames(tester);
}

String _textAt(WidgetTester tester, Key key) =>
    tester.widget<Text>(find.byKey(key)).data ?? '';

String _summaryText(WidgetTester tester, AiSection section) => tester
    .widget<AiTextRegion>(find.byKey(AiKeys.sectionSummary(section)))
    .text;

AiReportBlocks _fullBody(WidgetTester tester, AiSection section) =>
    tester.widget<AiReportBody>(find.byKey(AiKeys.sectionFull(section))).blocks;

Future<void> _toggle(WidgetTester tester, AiSection section) async {
  await tester.tap(find.byKey(AiKeys.sectionToggle(section)));
  await _pumpFrames(tester);
}

/// 覆盖「正常 / 空 / 失败 / 权限 / 提交中(加载) / 长文本」的页面级交互测试。
void main() {
  group('客观数据', () {
    testWidgets('呈现任务的时间与状态、以及日志的记录情况', (WidgetTester tester) async {
      await _pumpPage(
        tester,
        repository: StubAiAnalysisRepository.returning(
          snapshotWith(
            tasks: <AiTaskRecord>[
              taskRecord(
                id: '1',
                status: TaskStatus.closed,
                dueAt: instantOn(const AiDay(2026, 9, 3)),
              ),
              taskRecord(
                id: '2',
                status: TaskStatus.ongoing,
                dueAt: instantOn(const AiDay(2026, 9, 20)),
              ),
              taskRecord(
                id: '3',
                status: TaskStatus.pendingReview,
                dueAt: instantOn(const AiDay(2026, 9, 21)),
              ),
            ],
            journals: <AiJournalRecord>[
              journalRecord('j1', const AiDay(2026, 9, 2)),
              journalRecord('j2', const AiDay(2026, 9, 9)),
            ],
          ),
        ),
      );

      expect(find.byKey(AiKeys.objectiveTaskCard), findsOneWidget);
      expect(find.byKey(AiKeys.objectiveJournalCard), findsOneWidget);
      // 1 已关闭 / (1 进行中 + 1 已关闭) = 50%
      expect(_textAt(tester, AiKeys.completionRateValue), '50%');
      expect(_textAt(tester, AiKeys.statusCount(TaskStatus.closed)), '1');
      expect(_textAt(tester, AiKeys.statusCount(TaskStatus.ongoing)), '1');
      expect(
        _textAt(tester, AiKeys.statusCount(TaskStatus.pendingReview)),
        '1',
      );
      expect(_textAt(tester, AiKeys.statusCount(TaskStatus.rejected)), '0');
      // 任务的时间：进行中任务最近的截止时间（东八区自然日 + 真实星期）
      expect(find.text('2026.09.20 周日'), findsOneWidget);
      // 日志的记录情况
      expect(find.text('2 天'), findsOneWidget);
      expect(find.text('2026.09.09 周三'), findsOneWidget);
      expect(find.text(AiCopy.journalTodayMissing), findsOneWidget);
      // 常驻口径教程段已从 UI 删除；完成率数值与状态图例仍保留。
      expect(find.textContaining('东八区'), findsNothing);
      expect(find.textContaining('分子为已关闭'), findsNothing);
      expect(find.textContaining('无需另行录入'), findsNothing);
    });

    testWidgets('分母为零显示「暂无可统计任务」，不显示 0%', (WidgetTester tester) async {
      await _pumpPage(
        tester,
        repository: StubAiAnalysisRepository.returning(
          snapshotWith(
            tasks: <AiTaskRecord>[
              taskRecord(
                id: '1',
                status: TaskStatus.pendingReview,
                dueAt: instantOn(const AiDay(2026, 9, 3)),
              ),
              taskRecord(
                id: '2',
                status: TaskStatus.rejected,
                dueAt: instantOn(const AiDay(2026, 9, 4)),
              ),
            ],
          ),
        ),
      );

      expect(
        _textAt(tester, AiKeys.completionRateValue),
        AiCopy.noStatableTasks,
      );
      expect(find.text('0%'), findsNothing);
    });

    testWidgets('加载中不呈现任何客观数据，也不把空结果当成功', (WidgetTester tester) async {
      final ScriptedAiAnalysisRepository repository =
          ScriptedAiAnalysisRepository();
      await _pumpPage(tester, repository: repository);

      expect(find.byKey(AiKeys.objectiveTaskCard), findsNothing);
      expect(find.byKey(AiKeys.objectiveJournalCard), findsNothing);
      expect(find.text(AiCopy.loadFailedTitle), findsNothing);

      // 让在途超时结束，避免测试结束时留下未完成的读取。
      await tester.pump(const Duration(seconds: 11));
      expect(find.byKey(AiKeys.objectiveTaskCard), findsNothing);
    });
  });

  group('三个板块与摘要', () {
    testWidgets('三个板块各有标题，内容分别来自三个固定字段', (WidgetTester tester) async {
      await _pumpPage(
        tester,
        repository: StubAiAnalysisRepository.returning(
          snapshotWith(report: reportWith()),
        ),
      );

      expect(find.text(AiSection.portrait.label), findsOneWidget);
      expect(find.text(AiSection.recentAdvice.label), findsOneWidget);
      expect(find.text(AiSection.careerAdvice.label), findsOneWidget);
      // 三个板块分别对应 backend--ai-report 固定的三个字段（不合并、不拆分、不另立）。
      expect(
        AiSection.values.map((AiSection section) => section.fieldName).toList(),
        <String>['portrait', 'recentAdvice', 'careerAdvice'],
      );

      expect(_summaryText(tester, AiSection.portrait), '画像要点一');
      expect(_summaryText(tester, AiSection.recentAdvice), '近期建议要点一');
      expect(_summaryText(tester, AiSection.careerAdvice), '职业规划要点一');
    });

    testWidgets('初始为摘要：只读到首个要点，其余要点尚未展开', (WidgetTester tester) async {
      await _pumpPage(
        tester,
        repository: StubAiAnalysisRepository.returning(
          snapshotWith(report: reportWith()),
        ),
      );

      expect(
        find.byKey(AiKeys.sectionSummary(AiSection.portrait)),
        findsOneWidget,
      );
      expect(find.byKey(AiKeys.sectionFull(AiSection.portrait)), findsNothing);
      expect(_summaryText(tester, AiSection.portrait), '画像要点一');
      expect(find.text(AiSection.portrait.label), findsOneWidget);
      // 摘要里不出现其余要点，说明确实处于摘要状态
      expect(find.text('画像要点二'), findsNothing);
    });

    testWidgets('展开全文按原文顺序呈现全部条目，摘要替换为全文', (WidgetTester tester) async {
      const String portrait = '- 画像要点一\n- 画像要点二\n- 画像要点三';
      await _pumpPage(
        tester,
        repository: StubAiAnalysisRepository.returning(
          snapshotWith(report: reportWith(portrait: portrait)),
        ),
      );

      await _toggle(tester, AiSection.portrait);

      final AiReportBlocks body = _fullBody(tester, AiSection.portrait);
      expect(body.raw, portrait);
      expect(
        body.items.map((AiBulletItem item) => item.text).toList(),
        <String>['画像要点一', '画像要点二', '画像要点三'],
      );
      expect(
        body.items.map((AiBulletItem item) => item.ordinal).toList(),
        <int>[1, 2, 3],
      );
      expect(
        find.byKey(AiKeys.sectionSummary(AiSection.portrait)),
        findsNothing,
      );
      expect(find.text('画像要点二'), findsOneWidget);
    });

    testWidgets('两个板块可同时展开，职业规划建议不被自动改变', (WidgetTester tester) async {
      await _pumpPage(
        tester,
        repository: StubAiAnalysisRepository.returning(
          snapshotWith(report: reportWith()),
        ),
      );

      await _toggle(tester, AiSection.portrait);
      await _toggle(tester, AiSection.recentAdvice);

      expect(
        find.byKey(AiKeys.sectionFull(AiSection.portrait)),
        findsOneWidget,
      );
      expect(
        find.byKey(AiKeys.sectionFull(AiSection.recentAdvice)),
        findsOneWidget,
      );
      expect(
        find.byKey(AiKeys.sectionSummary(AiSection.careerAdvice)),
        findsOneWidget,
      );
      expect(
        find.byKey(AiKeys.sectionFull(AiSection.careerAdvice)),
        findsNothing,
      );
    });

    testWidgets('收起其中一个板块：仅该板块回到摘要，其他板块保持展开', (WidgetTester tester) async {
      await _pumpPage(
        tester,
        repository: StubAiAnalysisRepository.returning(
          snapshotWith(report: reportWith()),
        ),
      );

      await _toggle(tester, AiSection.portrait);
      await _toggle(tester, AiSection.recentAdvice);
      await _toggle(tester, AiSection.portrait);

      expect(
        find.byKey(AiKeys.sectionSummary(AiSection.portrait)),
        findsOneWidget,
      );
      expect(find.byKey(AiKeys.sectionFull(AiSection.portrait)), findsNothing);
      expect(
        find.byKey(AiKeys.sectionFull(AiSection.recentAdvice)),
        findsOneWidget,
      );
    });

    testWidgets('摘要取完整首个要点：80 字要点不被截断、不加省略号', (WidgetTester tester) async {
      final String longItem = '甲' * 80;
      await _pumpPage(
        tester,
        repository: StubAiAnalysisRepository.returning(
          snapshotWith(report: reportWith(portrait: '- $longItem\n- 第二条')),
        ),
      );

      final String summary = _summaryText(tester, AiSection.portrait);
      expect(summary, longItem);
      expect(summary.length, 80);
      expect(summary, isNot(contains('…')));

      await _toggle(tester, AiSection.portrait);
      expect(_fullBody(tester, AiSection.portrait).raw, '- $longItem\n- 第二条');
    });

    testWidgets('单行内容走单行自动滚动区，多行段落走独立纵向滚动区', (WidgetTester tester) async {
      await _pumpPage(
        tester,
        repository: StubAiAnalysisRepository.returning(
          snapshotWith(
            report: reportWith(
              portrait: '- 单行要点',
              recentAdvice: '第一段\n第二段\n第三段',
            ),
          ),
        ),
      );

      expect(
        find.descendant(
          of: find.byKey(AiKeys.sectionSummary(AiSection.portrait)),
          matching: find.byType(OverflowText),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(AiKeys.sectionSummary(AiSection.recentAdvice)),
          matching: find.byType(ReadOnlyText),
        ),
        findsOneWidget,
      );
    });

    testWidgets('纯段落字段展开后保留原文段落，不伪造条目小节', (WidgetTester tester) async {
      const String paragraphs = '第一段内容\n第二行\n\n第二段内容';
      await _pumpPage(
        tester,
        repository: StubAiAnalysisRepository.returning(
          snapshotWith(report: reportWith(careerAdvice: paragraphs)),
        ),
      );

      await _toggle(tester, AiSection.careerAdvice);

      final AiReportBlocks body = _fullBody(tester, AiSection.careerAdvice);
      expect(body.hasItems, isFalse);
      expect(body.raw, paragraphs);
      expect(body.blocks, <AiTextBlock>[
        const AiParagraph('第一段内容\n第二行'),
        const AiParagraph('第二段内容'),
      ]);
    });
  });

  group('报告日期与生成失败', () {
    testWidgets('报告日期按 YYYY.MM.DD 周X 呈现且星期真实', (WidgetTester tester) async {
      await _pumpPage(
        tester,
        repository: StubAiAnalysisRepository.returning(
          snapshotWith(report: reportWith(reportDate: kReportDay)),
        ),
      );

      // 2026-09-01 是周二（真实日历）
      expect(_textAt(tester, AiKeys.reportDateLine), '报告日期 2026.09.01 周二');
    });

    testWidgets('生成失败如实呈现：旧报告按自身日期可读，且没有重生入口', (WidgetTester tester) async {
      await _pumpPage(
        tester,
        repository: StubAiAnalysisRepository.returning(
          snapshotWith(
            report: reportWith(reportDate: kPreviousReportDay),
            generationFailure: const AiGenerationFailure(
              message: '服务暂时不可用，本次报告未能生成。',
              code: 'AI_UPSTREAM_FAILED',
            ),
          ),
        ),
      );

      expect(find.byKey(AiKeys.generationFailureBanner), findsOneWidget);
      expect(find.text(AiCopy.generationFailedTitle), findsOneWidget);
      expect(find.textContaining('本次报告未能生成'), findsOneWidget);
      // 旧报告仍按其自身报告日期可读，不被标为本次结果
      expect(_textAt(tester, AiKeys.reportDateLine), '报告日期 2026.08.31 周一');
      expect(_summaryText(tester, AiSection.portrait), '画像要点一');
      // 生成失败不提供任何重试 / 重新生成动作（Q-95 暂缓）
      expect(
        find.descendant(
          of: find.byKey(AiKeys.generationFailureBanner),
          matching: find.byType(PaperButton),
        ),
        findsNothing,
      );
      expect(find.textContaining('重新生成'), findsNothing);
      expect(find.textContaining('手动生成'), findsNothing);
    });

    testWidgets('当天没有报告：三个板块如实显示「没有报告」', (WidgetTester tester) async {
      await _pumpPage(
        tester,
        repository: StubAiAnalysisRepository.returning(snapshotWith()),
      );

      for (final AiSection section in AiSection.values) {
        expect(
          find.byKey(AiKeys.sectionAbsent(section)),
          findsOneWidget,
          reason: section.label,
        );
        expect(
          find.byKey(AiKeys.sectionToggle(section)),
          findsNothing,
          reason: section.label,
        );
      }
      expect(
        find.text(AiCopy.noReport),
        findsNWidgets(AiSection.values.length),
      );
      // 没有报告不等于编造默认画像 / 建议
      expect(find.textContaining('画像要点'), findsNothing);
      expect(find.byKey(AiKeys.reportDateLine), findsNothing);
    });

    testWidgets('字段缺失不补内容：缺失板块说明缺失，其他板块照常呈现', (WidgetTester tester) async {
      await _pumpPage(
        tester,
        repository: StubAiAnalysisRepository.returning(
          snapshotWith(
            report: reportWith(
              portrait: '- 只有画像',
              recentAdvice: null,
              careerAdvice: '   ',
            ),
          ),
        ),
      );

      expect(_summaryText(tester, AiSection.portrait), '只有画像');
      expect(
        _textAt(tester, AiKeys.sectionMissing(AiSection.recentAdvice)),
        AiCopy.sectionMissingMessage,
      );
      expect(
        _textAt(tester, AiKeys.sectionMissing(AiSection.careerAdvice)),
        AiCopy.sectionMissingMessage,
      );
      expect(
        find.byKey(AiKeys.sectionToggle(AiSection.recentAdvice)),
        findsNothing,
      );
      expect(
        find.byKey(AiKeys.sectionMissing(AiSection.portrait)),
        findsNothing,
      );
      // 缺失说明不暴露后端字段名一类的契约细节。
      expect(find.textContaining('recentAdvice'), findsNothing);
      expect(find.textContaining('careerAdvice'), findsNothing);
      expect(find.textContaining('portrait'), findsNothing);
    });
  });

  group('读取权限与失败', () {
    testWidgets('权限被拦截：显示没有访问权限，且不显示任何报告内容', (WidgetTester tester) async {
      await _pumpPage(
        tester,
        repository: StubAiAnalysisRepository.failing(
          const AppFailure(
            FailureKind.forbidden,
            message: '无权读取该用户的报告。',
            code: 'FORBIDDEN',
          ),
        ),
      );

      expect(find.text(AiCopy.deniedTitle), findsOneWidget);
      expect(find.textContaining(AiCopy.deniedMessage), findsOneWidget);
      expect(find.byKey(AiKeys.objectiveTaskCard), findsNothing);
      expect(find.byKey(AiKeys.section(AiSection.portrait)), findsNothing);
      expect(find.textContaining('画像要点'), findsNothing);
    });

    testWidgets('读取失败显示失败文字与数据区重试，重试后读到数据', (WidgetTester tester) async {
      bool failFirst = true;
      final StubAiAnalysisRepository repository = StubAiAnalysisRepository((
        DateTime now,
      ) async {
        if (failFirst) {
          failFirst = false;
          throw const AppFailure(
            FailureKind.server,
            message: '服务端暂时不可用。',
            code: 'INTERNAL_ERROR',
          );
        }
        return snapshotWith(
          report: reportWith(),
          tasks: <AiTaskRecord>[
            taskRecord(
              id: '1',
              status: TaskStatus.closed,
              dueAt: instantOn(const AiDay(2026, 9, 3)),
            ),
          ],
        );
      });

      await _pumpPage(tester, repository: repository);

      expect(find.text(AiCopy.loadFailedTitle), findsOneWidget);
      expect(find.textContaining('服务端暂时不可用'), findsOneWidget);
      expect(find.byKey(AiKeys.objectiveTaskCard), findsNothing);

      final AsyncRegion region = tester.widget<AsyncRegion>(
        find.byType(AsyncRegion),
      );
      expect(region.phase, AsyncPhase.failed);
      region.onRetry!();
      await _pumpFrames(tester);

      expect(repository.loadCount, 2);
      expect(find.byKey(AiKeys.objectiveTaskCard), findsOneWidget);
      expect(_textAt(tester, AiKeys.completionRateValue), '100%');
    });

    testWidgets('页面只读：没有输入控件，也没有查询他人报告的入口', (WidgetTester tester) async {
      await _pumpPage(
        tester,
        repository: StubAiAnalysisRepository.returning(
          snapshotWith(report: reportWith()),
        ),
      );

      expect(find.byType(TextField), findsNothing);
      expect(find.byType(TextFormField), findsNothing);
    });

    testWidgets('页眉不重复栏目名，也不提供刷新入口', (WidgetTester tester) async {
      await _pumpPage(
        tester,
        repository: StubAiAnalysisRepository.returning(
          snapshotWith(report: reportWith()),
        ),
      );

      expect(PageHeader.exposesRefreshAction, isFalse);
      expect(find.text('AI 分析'), findsNothing);
      // 页眉承载真实业务上下文：当前统计月份
      expect(find.text('2026.09'), findsOneWidget);
    });
  });

  group('刷新', () {
    testWidgets('已有内容时刷新进行中：旧内容保持可读，且不出现布局异常', (WidgetTester tester) async {
      final ScriptedAiAnalysisRepository repository =
          ScriptedAiAnalysisRepository();
      await _pumpPage(tester, repository: repository);

      final AiAnalysisSnapshot first = snapshotWith(
        report: reportWith(),
        tasks: <AiTaskRecord>[
          taskRecord(
            id: '1',
            status: TaskStatus.closed,
            dueAt: instantOn(const AiDay(2026, 9, 3)),
          ),
        ],
      );
      repository.complete(0, first);
      await _pumpFrames(tester);

      expect(_textAt(tester, AiKeys.completionRateValue), '100%');
      expect(tester.takeException(), isNull);

      // 第二轮保持在进行中：正文是纵向可滚动列表，此时页面必须仍然可读且不抛异常。
      final FieldPageFrame frame = tester.widget<FieldPageFrame>(
        find.byType(FieldPageFrame),
      );
      frame.onRefresh!();
      await _pumpFrames(tester);

      expect(repository.loadCount, 2);
      expect(_textAt(tester, AiKeys.completionRateValue), '100%');
      expect(_summaryText(tester, AiSection.portrait), '画像要点一');
      expect(tester.takeException(), isNull);

      repository.complete(1, first);
      await _pumpFrames(tester);
      expect(_textAt(tester, AiKeys.completionRateValue), '100%');
      expect(tester.takeException(), isNull);
    });

    testWidgets('下拉刷新只重新读取现有数据，不发起任何生成', (WidgetTester tester) async {
      final StubAiAnalysisRepository repository =
          StubAiAnalysisRepository.returning(
            snapshotWith(report: reportWith()),
          );
      await _pumpPage(tester, repository: repository);

      expect(repository.loadCount, 1);
      await _toggle(tester, AiSection.portrait);
      expect(
        find.byKey(AiKeys.sectionFull(AiSection.portrait)),
        findsOneWidget,
      );

      final FieldPageFrame frame = tester.widget<FieldPageFrame>(
        find.byType(FieldPageFrame),
      );
      expect(frame.onRefresh, isNotNull);
      frame.onRefresh!();
      await _pumpFrames(tester);

      // 只多了一次读取；端口没有生成动作，页面也没有生成入口
      expect(repository.loadCount, 2);
      expect(find.textContaining('生成报告'), findsNothing);
      // 刷新保留展开状态
      expect(
        find.byKey(AiKeys.sectionFull(AiSection.portrait)),
        findsOneWidget,
      );
    });

    testWidgets('刷新失败保留旧内容，可识别并可再次尝试', (WidgetTester tester) async {
      bool failNext = false;
      final StubAiAnalysisRepository repository = StubAiAnalysisRepository((
        DateTime now,
      ) async {
        if (failNext) {
          throw const AppFailure(FailureKind.timeout, message: '读取超时，已按失败处理。');
        }
        return snapshotWith(
          report: reportWith(),
          tasks: <AiTaskRecord>[
            taskRecord(
              id: '1',
              status: TaskStatus.closed,
              dueAt: instantOn(const AiDay(2026, 9, 3)),
            ),
            taskRecord(
              id: '2',
              status: TaskStatus.ongoing,
              dueAt: instantOn(const AiDay(2026, 9, 20)),
            ),
          ],
        );
      });
      await _pumpPage(tester, repository: repository);
      expect(_textAt(tester, AiKeys.completionRateValue), '50%');

      failNext = true;
      final FieldPageFrame frame = tester.widget<FieldPageFrame>(
        find.byType(FieldPageFrame),
      );
      frame.onRefresh!();
      await _pumpFrames(tester);

      // 旧内容保留，失败可识别
      expect(_textAt(tester, AiKeys.completionRateValue), '50%');
      expect(find.byKey(AiKeys.refreshFailureBanner), findsOneWidget);
      expect(_summaryText(tester, AiSection.portrait), '画像要点一');

      // 数据区重试：重新读取后恢复成功
      failNext = false;
      await tester.tap(
        find.descendant(
          of: find.byKey(AiKeys.refreshFailureBanner),
          matching: find.byType(PaperButton),
        ),
      );
      await _pumpFrames(tester);

      expect(repository.loadCount, 3);
      expect(find.byKey(AiKeys.refreshFailureBanner), findsNothing);
      expect(_textAt(tester, AiKeys.completionRateValue), '50%');
    });
  });

  group('未连接真实后端', () {
    testWidgets('默认构造（未注入 repository）如实失败，不显示演示数据', (
      WidgetTester tester,
    ) async {
      await tester.binding.setSurfaceSize(_surface);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: const Scaffold(body: FieldAiPage()),
        ),
      );
      await _pumpFrames(tester);

      expect(find.text(AiCopy.loadFailedTitle), findsOneWidget);
      expect(find.text(AiCopy.serviceUnavailableMessage), findsOneWidget);
      expect(find.byKey(AiKeys.objectiveTaskCard), findsNothing);
      expect(find.byKey(AiKeys.section(AiSection.portrait)), findsNothing);
      // 产品界面不出现接口 / 适配器 / 契约 / Mock 一类实现状态。
      for (final String word in <String>[
        '接口',
        '适配器',
        '契约',
        'OpenAPI',
        'Mock',
        '尚未接入',
      ]) {
        expect(find.textContaining(word), findsNothing, reason: '不应出现「$word」');
      }
    });

    testWidgets('失败与正常两种状态都能被 pumpAndSettle 收敛（无常驻动画 / 无挂起定时器）', (
      WidgetTester tester,
    ) async {
      // 外壳与集成测试用 pumpAndSettle 推进页面：任一状态留下常驻动画或
      // 未取消的定时器，都会让调用方挂住。这里把两类状态都钉住。
      await tester.binding.setSurfaceSize(_surface);
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: const Scaffold(body: FieldAiPage()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(AiCopy.loadFailedTitle), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: FieldAiPage(
              // 不同 key → 新建 State（同类型同 key 会复用旧 State 与旧 repository）。
              key: const ValueKey<String>('ai-ready'),
              repository: StubAiAnalysisRepository.returning(
                snapshotWith(report: reportWith()),
              ),
              clock: () => kNow,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(AiKeys.objectiveTaskCard), findsOneWidget);
      expect(_summaryText(tester, AiSection.portrait), '画像要点一');
      expect(tester.takeException(), isNull);
    });
  });
}
