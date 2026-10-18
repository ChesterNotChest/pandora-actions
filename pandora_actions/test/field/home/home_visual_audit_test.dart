import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/ui/task_status.dart';
import 'package:pandora_actions/field/features/home/home_models.dart';
import 'package:pandora_actions/field/features/home/home_repository.dart';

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
        final String path = await captureHomeAuditPng(tester, name);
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
        final String path = await captureHomeAuditPng(tester, name);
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
        title: i == 1 ? '跟进华东区域仓储自动化试点验收' : '关联任务 $i',
        status: i.isEven ? TaskStatus.closed : TaskStatus.ongoing,
        dueAt: DateTime(2026, 9, 20 + i),
      ),
  ]
  ..journals = <HomeJournalSummary>[testJournal('j1', DateTime(2026, 9, 20))];

HomeTestRepository _readyAuditRepository() => HomeTestRepository()
  ..goals = <HomeGoalSummary>[
    testGoal('g1'),
    const HomeGoalSummary(id: 'g2', text: '把跨境履约时效从平均 72 小时压缩到 48 小时以内'),
  ]
  ..companyTasks = <HomeCompanyTaskEntry>[
    HomeCompanyTaskEntry(
      task: HomeTaskSummary(
        id: 't1',
        title: '完成第三季度经营复盘与下季度目标拆解',
        status: TaskStatus.ongoing,
        dueAt: DateTime(2026, 9, 22),
      ),
    ),
    HomeCompanyTaskEntry(
      task: HomeTaskSummary(
        id: 't2',
        title: '整理客户成功分级服务标准',
        status: TaskStatus.closed,
        dueAt: DateTime(2026, 9, 21),
      ),
    ),
  ]
  ..related = <HomeTaskSummary>[
    for (int i = 1; i <= 8; i++)
      HomeTaskSummary(
        id: 'r$i',
        title: i == 1 ? '跟进华东区域仓储自动化试点验收' : '关联任务 $i',
        status: i.isEven ? TaskStatus.closed : TaskStatus.ongoing,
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
