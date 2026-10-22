import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/ui/task_status.dart';
import 'package:pandora_actions/field/features/home/home_models.dart';
import 'package:pandora_actions/field/features/home/home_repository.dart';
import 'package:pandora_actions/field/features/home/home_tiles.dart';

import 'home_audit_support.dart';

/// 用生产 Widget 在真实窄屏逻辑尺寸下渲染主页状态，并输出 PNG 证据。
///
/// 截图不是 golden：文字像素随字体栅格化可能略有差异，这里用于人工复核
/// 格内密度、按钮文字是否完整、空态是否仍出现可见重试。
///
/// 覆盖：
/// - 360×800 的 1.0 / 1.3 字号、浅/深色；
/// - 390×844 的 1.3 字号、浅/深色；
/// - 加载中 / 真实空结果 / 读取失败 / 有内容。
void main() {
  _registerAudit(
    viewport: const Size(360, 800),
    textScale: 1.0,
    brightnesses: <Brightness>[Brightness.light, Brightness.dark],
  );
  _registerAudit(
    viewport: const Size(360, 800),
    textScale: 1.3,
    brightnesses: <Brightness>[Brightness.light, Brightness.dark],
  );
  _registerAudit(
    viewport: const Size(390, 844),
    textScale: 1.3,
    brightnesses: <Brightness>[Brightness.light, Brightness.dark],
  );
  _registerMixedAudit();
  _registerMinorUiAudit();
}

/// 两处小 UI 修复的验收截图：360/390 亮暗、1.3 字号，含长目标与真实四格。
void _registerMinorUiAudit() {
  const List<String> goals = <String>[
    '把跨境履约时效从平均 72 小时压缩到 48 小时以内，并完成华东、华南两个区域的仓配流程复盘、责任人确认和下一季度改进计划。',
    '在第四季度前建立客户成功分级服务标准，覆盖重点客户的续约风险、服务响应与季度复盘节奏。',
    '完成供应商准入材料复核与重点客户季度服务响应计划，明确责任人和复盘时间。',
  ];
  for (final Size viewport in <Size>[
    const Size(360, 800),
    const Size(390, 844),
  ]) {
    for (final Brightness brightness in <Brightness>[
      Brightness.light,
      Brightness.dark,
    ]) {
      final String name =
          'home-goals-${viewportToken(viewport)}-'
          '${brightnessToken(brightness)}-1.3';
      testWidgets('${viewportToken(viewport)} / 1.3 / '
          '${brightnessToken(brightness)}：目标圆角描边框截图', (
        WidgetTester tester,
      ) async {
        final HomeTestRepository repository = readyHomeRepository()
          ..goals = <HomeGoalSummary>[
            for (int i = 0; i < goals.length; i++)
              HomeGoalSummary(id: 'g$i', text: goals[i]),
          ];
        await pumpHomeAudit(
          tester,
          repository: repository,
          viewport: viewport,
          brightness: brightness,
          textScale: 1.3,
        );
        expect(tester.takeException(), isNull);
        expect(find.byType(HomeGoalTile), findsOneWidget);
        expect(find.text(viewport.width == 390 ? '+2' : '+3'), findsOneWidget);
        final String path = await captureHomeAuditPng(
          tester,
          name,
          outputDirectory: homeAuditCacheDirectory(
            'followup-20261019/minor-ui',
          ),
        );
        debugPrint('HOME_MINOR_UI_AUDIT $path');
      });
    }
  }
}

/// 空、失败、有内容同时在场：验证三种状态不互相替代，且只有失败格有可见重试。
void _registerMixedAudit() {
  for (final Size viewport in <Size>[
    const Size(360, 800),
    const Size(390, 844),
  ]) {
    for (final Brightness brightness in <Brightness>[
      Brightness.light,
      Brightness.dark,
    ]) {
      final String name =
          '${viewportToken(viewport)}-scale-1.3'
          '-${brightnessToken(brightness)}-mixed';
      testWidgets('${viewportToken(viewport)} / 1.3 / '
          '${brightnessToken(brightness)}：空/失败/有内容混合', (
        WidgetTester tester,
      ) async {
        await pumpHomeAudit(
          tester,
          repository: _mixedAuditRepository(),
          viewport: viewport,
          brightness: brightness,
        );
        expect(tester.takeException(), isNull);
        final String path = await captureHomeAuditPng(
          tester,
          name,
          outputDirectory: homeAuditCacheDirectory('home-density-final'),
        );
        debugPrint('HOME_AUDIT $path');
      });
    }
  }
}

void _registerAudit({
  required Size viewport,
  required double textScale,
  required List<Brightness> brightnesses,
}) {
  for (final Brightness brightness in brightnesses) {
    for (final _HomeAuditState state in _HomeAuditState.values) {
      final String name =
          '${viewportToken(viewport)}-scale-${textScale.toStringAsFixed(1)}'
          '-${brightnessToken(brightness)}-${state.token}';
      testWidgets('${viewportToken(viewport)} / $textScale / '
          '${brightnessToken(brightness)}：${state.label}', (
        WidgetTester tester,
      ) async {
        final HomeTestRepository repository = switch (state) {
          _HomeAuditState.loading => loadingHomeRepository(),
          _HomeAuditState.empty => emptyHomeRepository(),
          _HomeAuditState.error => failedHomeRepository(),
          _HomeAuditState.ready => _readyAuditRepository(),
        };
        await pumpHomeAudit(
          tester,
          repository: repository,
          viewport: viewport,
          brightness: brightness,
          textScale: textScale,
        );
        expect(tester.takeException(), isNull);
        final String path = await captureHomeAuditPng(
          tester,
          name,
          outputDirectory: homeAuditCacheDirectory('home-density-final'),
        );
        debugPrint('HOME_AUDIT $path');

        if (state == _HomeAuditState.loading) {
          // 结束未完成的读取，避免留下只挂在测试里的 Future。
          repository.goalsGate!.complete(const <Never>[]);
          repository.companyTasksGate!.complete(const <Never>[]);
          repository.relatedGate!.complete(const <Never>[]);
          repository.journalsGate!.complete(const <Never>[]);
          await tester.pump();
        }
      });
    }
  }
}

HomeTestRepository _mixedAuditRepository() => HomeTestRepository()
  // 左上公司目标：真实空结果。
  ..companyTasksError = const FieldHomeFailure(
    HomeFailureKind.unknown,
    '服务暂时不可用，请稍后重试。',
  )
  ..related = <HomeTaskSummary>[
    for (int i = 1; i <= 4; i++)
      HomeTaskSummary(
        id: 'r$i',
        title: const <String>[
          '跟进华东区域仓储自动化试点验收',
          '推进客户成功分级服务标准与续约风险复盘',
          '完成华南区域仓配流程复盘与责任人确认',
          '整理第三季度经营复盘缺口数据并同步区域负责人',
        ][i - 1],
        status: TaskStatus.values[i % TaskStatus.values.length],
        dueAt: DateTime(2026, 9, 20 + i),
      ),
  ]
  ..journals = <HomeJournalSummary>[testJournal('j1', DateTime(2026, 9, 20))];

HomeTestRepository _readyAuditRepository() => HomeTestRepository()
  ..goals = <HomeGoalSummary>[
    testGoal('g1'),
    const HomeGoalSummary(id: 'g2', text: '把跨境履约时效从平均 72 小时压缩到 48 小时以内'),
  ]
  ..companyTasks = <HomeTaskSummary>[
    HomeTaskSummary(
      id: 't1',
      title: '完成第三季度经营复盘与下季度目标拆解',
      status: TaskStatus.ongoing,
      dueAt: DateTime(2026, 9, 21),
    ),
    HomeTaskSummary(
      id: 't2',
      title: '整理客户成功分级服务标准与续约风险清单',
      status: TaskStatus.closed,
      dueAt: DateTime(2026, 9, 22),
    ),
    HomeTaskSummary(
      id: 't3',
      title: '供应商准入材料与合规复核',
      status: TaskStatus.pendingReview,
      dueAt: DateTime(2026, 9, 23),
    ),
    HomeTaskSummary(
      id: 't4',
      title: '预算调整申请与费用重排说明',
      status: TaskStatus.rejected,
      dueAt: DateTime(2026, 9, 24),
    ),
  ]
  ..related = <HomeTaskSummary>[
    for (int i = 1; i <= 8; i++)
      HomeTaskSummary(
        id: 'r$i',
        title: const <String>[
          '跟进华东区域仓储自动化试点验收',
          '推进客户成功分级服务标准与续约风险复盘',
          '完成华南区域仓配流程复盘与责任人确认',
          '整理第三季度经营复盘缺口数据并同步区域负责人',
          '制定供应商准入材料复核清单',
          '确认重点客户季度服务响应与续约计划',
          '完成预算调整说明与费用重排方案',
          '跟进客户现场需求复盘与交付风险确认',
        ][i - 1],
        status: TaskStatus.values[i % TaskStatus.values.length],
        dueAt: DateTime(2026, 9, 20 + i),
      ),
  ]
  ..journals = <HomeJournalSummary>[
    testJournal('j1', DateTime(2026, 9, 20)),
    testJournal('j2', DateTime(2026, 9, 19)),
  ];

enum _HomeAuditState {
  loading('首次读取中', 'loading'),
  empty('全部真实空结果', 'empty'),
  error('全部读取失败', 'error'),
  ready('四格有内容', 'ready');

  const _HomeAuditState(this.label, this.token);

  final String label;
  final String token;
}
