import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/pages/ai_page.dart';
import 'package:pandora_actions/field/pages/journal_page.dart';

import 'support/fake_api.dart';
import 'support/field_server.dart';

/// 日志页与 AI 页的**呈现**用例。
///
/// 这两页刚改过一轮排版，用例盯的就是「改成什么样了」，尤其是三件不该随排版
/// 一起动摇的事：
///
/// - 日志页的日志条只以「任务下展开」这一种形态出现，不再另起一块聚合；
/// - AI 页只重排模型给的文本，**一个字都不改**（渲染出来的字必须都能在模型
///   返回值里找到，反过来模型写的字也不能少）；
/// - 失败与空值照实说，不兜底、不补写。
///
/// 行为用例在 test/field_pages_test.dart，控件覆盖在 test/button_coverage_*。
void main() {
  // ── 日志页：原文 → 任务 → 展开看到日志条 ──────────────────────

  testWidgets('日志页：原文两段齐备，日志条只在任务行下展开，不再单独成块', (tester) async {
    await runWithApi(fieldHandler(), (session) async {
      await pumpPage(
        tester,
        session,
        const FieldJournalPage(),
        size: const Size(1080, 4200),
      );
      expect(tester.takeException(), isNull);

      // 原文：两段都在，且是同一张卡
      expect(find.text('日志原文'), findsOneWidget);
      expect(find.text('当天的工作'), findsOneWidget);
      expect(find.text('未来的计划'), findsOneWidget);
      expect(find.text('重构了容器镜像归属的取数路径。'), findsOneWidget);
      expect(find.text('明天把快照回落的边界补上。'), findsOneWidget);

      // 不再有单独一块「拆解出的日志条」
      expect(find.text('拆解出的日志条'), findsNothing);

      // 相关任务行：没展开时只有一句「本页日志拆出 ×n」
      expect(find.text('本页日志拆出 ×2'), findsOneWidget);
      expect(find.text('改完了 image_id 的解析'), findsNothing);

      // 点开这一行，日志条就在任务名下方
      await tester.tap(find.text('本页日志拆出 ×2'));
      await tester.pumpAndSettle();

      expect(find.text('本页日志拆出的日志条'), findsOneWidget);
      expect(find.text('改完了 image_id 的解析'), findsOneWidget);
      expect(find.text('补了快照回落'), findsOneWidget);
      expect(find.textContaining('记于'), findsNWidgets(2));
      // 任务本身的信息也一并给出
      expect(find.text('打开任务详情'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('日志页：没拆到的那几项说清为什么空着，且不假装知道更多', (tester) async {
    await runWithApi(fieldHandler(), (session) async {
      await pumpPage(
        tester,
        session,
        const FieldJournalPage(),
        size: const Size(1080, 4200),
      );

      // 这一天的日志只拆到「容器镜像归属改造」，另两项挂着但没有本页的条目
      expect(find.text('本页日志未拆到这项任务'), findsNWidgets(2));
      expect(find.text('改完了 image_id 的解析'), findsNothing);

      await tester.tap(find.text('本页日志未拆到这项任务').first);
      await tester.pumpAndSettle();

      expect(find.text('这条日志没有拆到这项任务。'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('日志页：任务累计的条数与本页拆出的条数不等时说清差在哪', (tester) async {
    // 任务 1 名下共 2 条（服务端给的 entryCount），本页这条日志只拆出 1 条。
    final journal = journalJson();
    final data = journal['data']! as Map<String, Object?>;
    data['entries'] = [
      {
        'id': 11,
        'taskId': 1,
        'taskName': '容器镜像归属改造',
        'content': '改完了 image_id 的解析',
        'createdAt': '2026-09-23T20:00:01',
      },
    ];

    await runWithApi(fieldHandler(journal: journal), (session) async {
      await pumpPage(
        tester,
        session,
        const FieldJournalPage(),
        size: const Size(1080, 4200),
      );

      expect(find.text('本页日志拆出 ×1'), findsOneWidget);
      await tester.tap(find.text('本页日志拆出 ×1'));
      await tester.pumpAndSettle();

      expect(
        find.text('这项任务名下共 2 条，其余来自其它日期的日志。'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('日志页：日志条挂到的任务不在相关任务清单里时，照实补一行出来', (tester) async {
    final journal = journalJson();
    final data = journal['data']! as Map<String, Object?>;
    data['entries'] = [
      {
        'id': 11,
        'taskId': 1,
        'taskName': '容器镜像归属改造',
        'content': '改完了 image_id 的解析',
        'createdAt': '2026-09-23T20:00:01',
      },
      {
        // 服务端给的关联清单里没有这项任务，日志条不该因此消失
        'id': 12,
        'taskId': 77,
        'taskName': '日志里冒出来的任务',
        'content': '清单里没有它，条目照常列出',
        'createdAt': '2026-09-23T20:00:02',
      },
    ];

    await runWithApi(fieldHandler(journal: journal), (session) async {
      await pumpPage(
        tester,
        session,
        const FieldJournalPage(),
        size: const Size(1080, 4200),
      );

      expect(find.text('日志里冒出来的任务'), findsOneWidget);
      await tester.tap(find.text('本页日志拆出 ×1').last);
      await tester.pumpAndSettle();

      expect(find.text('清单里没有它，条目照常列出'), findsOneWidget);
      // 这一行没有任务可言，故不摆「打开任务详情」
      expect(find.text('打开任务详情'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('日志页：这一天没写日志时，任务行展开也不编出日志条', (tester) async {
    await runWithApi(fieldHandler(journal: noJournalJson()), (session) async {
      await pumpPage(
        tester,
        session,
        const FieldJournalPage(),
        size: const Size(1080, 4200),
      );

      expect(find.text('这一天还没有日志'), findsWidgets);
      await tester.tap(find.text('这一天还没有日志').first);
      await tester.pumpAndSettle();

      expect(find.text('这一天还没有日志，也就还没有从原文拆出的日志条。'), findsOneWidget);
      expect(find.text('本页日志拆出的日志条'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  // ── AI 页：只重排，不改写 ──────────────────────────────────────

  testWidgets('AI 页：四节齐备，三节各有抬头，正文按模型自己的结构排开', (tester) async {
    await runWithApi(fieldHandler(insight: _structuredInsight()), (session) async {
      await pumpPage(
        tester,
        session,
        const FieldAiPage(),
        size: const Size(1080, 4200),
      );
      expect(tester.takeException(), isNull);

      // 规格定死的四样都在
      expect(find.text('客观数据'), findsOneWidget);
      expect(find.text('画像'), findsOneWidget);
      expect(find.text('近期建议'), findsOneWidget);
      expect(find.text('职业规划建议'), findsOneWidget);
      expect(find.textContaining('报告日期'), findsOneWidget);

      final rendered = _renderedText(tester);

      // 模型自己标的重：记号去掉，字留下
      expect(rendered, contains('先跑通链路，再补边界。'));
      expect(rendered, isNot(contains('**')));
      // 小标题带「：」的按标题排，但那一行原样留着
      expect(rendered, contains('优势：'));
      // 一行里挤着的两个分点被拆开，记号原样带出
      expect(find.text('一、'), findsOneWidget);
      expect(find.text('二、'), findsOneWidget);
      expect(rendered, contains('把容器镜像收口'));
      expect(rendered, contains('再开新线。'));
      // 每一节都还在（三节都排出来了，没有哪一节被吃掉）
      expect(rendered, contains('沿着平台工程方向继续加深。'));
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('AI 页：模型没给内容的一节照实说空，不替它补一段', (tester) async {
    final insight = _structuredInsight();
    final data = insight['data']! as Map<String, Object?>;
    final report = data['report']! as Map<String, Object?>;
    report['recentAdvice'] = '   ';

    await runWithApi(fieldHandler(insight: insight), (session) async {
      await pumpPage(
        tester,
        session,
        const FieldAiPage(),
        size: const Size(1080, 4200),
      );

      expect(find.text('（模型这次没有给出内容）'), findsOneWidget);
      expect(find.text('近期建议'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('AI 页：模型自己写出的数字带量词作强调，字不动', (tester) async {
    await runWithApi(fieldHandler(insight: _structuredInsight()), (session) async {
      await pumpPage(
        tester,
        session,
        const FieldAiPage(),
        size: const Size(1080, 4200),
      );

      final emphasized = _emphasizedSpans(tester).toList();
      expect(emphasized, contains('3 周'));
      expect(emphasized, contains('80%'));
      // 强调只是分段，整句一字不少
      expect(_renderedText(tester), contains('预计 3 周内完成，覆盖 80% 的场景。'));
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('AI 页：分析失败时显示服务端那句话，不摆一份替代结果', (tester) async {
    final api = FakeApi(fallback: fieldHandler())
      ..fail('POST', '/api/ai/analyze', 502, '分析未完成：模型服务不可用（AI 凭据未在部署目标生效）');

    await runWithApi(api.handler, (session) async {
      await pumpPage(
        tester,
        session,
        const FieldAiPage(),
        size: const Size(1080, 4200),
      );

      await tester.tap(find.text('重新分析'));
      await tester.pumpAndSettle();

      expect(find.text('分析未完成'), findsOneWidget);
      expect(
        find.text('分析未完成：模型服务不可用（AI 凭据未在部署目标生效）'),
        findsOneWidget,
      );
      // 上一次取到的报告还摆在那儿，没有被换成一份假的
      expect(find.text('画像'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}

/// 一份「模型写得很结构化」的报告：小标题、分点、一行里挤两个分点、
/// Markdown 粗体、带量词的数字 —— 用来验排版认不认得出这些形态。
Map<String, Object?> _structuredInsight() => {
      'success': true,
      'data': {
        'objective': {
          'taskTotal': 3,
          'taskInProgress': 2,
          'taskClosed': 1,
          'closedRatio': 0.33,
          'journalCount': 5,
          'entryCount': 12,
          'taskSeries': [
            for (var i = 13; i >= 0; i--)
              {
                'date': dateText(DateTime(today.year, today.month, today.day - i)),
                'count': i % 3,
              },
          ],
        },
        'report': {
          'id': 9,
          'reportDate': dateText(today),
          'portrait': '**先跑通链路，再补边界。**\n\n优势：\n- 交付快\n- 口径清楚\n',
          'recentAdvice': '一、把容器镜像收口；二、再开新线。\n\n'
              '预计 3 周内完成，覆盖 80% 的场景。',
          'careerAdvice': '沿着平台工程方向继续加深。',
        },
        'reportUnavailableReason': null,
      },
    };

/// 整页渲染出来的字。用它断言「模型写的字一个不少、记号没漏出来」。
String _renderedText(WidgetTester tester) => tester
    .widgetList<RichText>(find.byType(RichText))
    .map((widget) => widget.text.toPlainText())
    .join('\n');

/// 页面上被强调的片段（数字带量词的那些），按渲染出来的原样给出。
Iterable<String> _emphasizedSpans(WidgetTester tester) sync* {
  for (final widget in tester.widgetList<RichText>(find.byType(RichText))) {
    for (final span in _spansOf(widget.text)) {
      final text = span.text;
      if (text == null || text.isEmpty) continue;
      if (span.style?.fontWeight != FontWeight.w600) continue;
      yield text;
    }
  }
}

Iterable<TextSpan> _spansOf(InlineSpan span) sync* {
  if (span is! TextSpan) return;
  yield span;
  for (final child in span.children ?? const <InlineSpan>[]) {
    yield* _spansOf(child);
  }
}
