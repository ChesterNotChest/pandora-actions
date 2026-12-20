import 'package:pandora_actions/core/ui/paper_ui.dart';

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/task_history/task_history_repository.dart';
import 'package:pandora_actions/admin/pages/admin_task_history_page.dart';
import 'package:pandora_actions/admin/shell/admin_routes.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';

import 'task_history_preview_test.dart' show PreviewHistory;
import 'web_ui_audit_support.dart';

class ControlledHistory extends PreviewHistory {
  final restores = <(bool, bool)>[];
  Object? restoreError;
  Object? taskError;
  int taskReads = 0;
  int versionReads = 0;
  @override
  Future<HistoryPage<HistoryTask>> tasks(String keyword, int page) {
    taskReads++;
    if (taskError != null) return Future.error(taskError!);
    return super.tasks(keyword, page);
  }

  Completer<HistoryDetail>? pendingRestore;
  final pendingVersions = <String, Completer<HistoryPage<HistoryVersion>>>{};
  final pendingDetails = <String, Completer<HistoryDetail>>{};
  final detailErrors = <String, Object>{};
  Future<HistoryDetail> sampleDetail(String taskId, String versionId) =>
      super.detail(taskId, versionId);
  @override
  Future<HistoryDetail> detail(String taskId, String versionId) {
    final key = '$taskId/$versionId';
    final error = detailErrors[key];
    if (error != null) return Future.error(error);
    return pendingDetails[key]?.future ?? super.detail(taskId, versionId);
  }

  @override
  Future<HistoryPage<HistoryVersion>> versions(String taskId, int page) {
    versionReads++;
    return pendingVersions[taskId]?.future ?? super.versions(taskId, page);
  }

  @override
  Future<HistoryDetail> restore(
    String taskId,
    HistoryDetail version, {
    required bool assignees,
    required bool tags,
  }) async {
    restores.add((assignees, tags));
    if (restoreError != null) throw restoreError!;
    if (pendingRestore != null) return pendingRestore!.future;
    return super.detail(taskId, '503');
  }
}

class EmptyRelationsHistory extends ControlledHistory {
  @override
  Future<HistoryDetail> detail(String taskId, String versionId) async {
    final value = await super.detail(taskId, versionId);
    return HistoryDetail(
      value.version,
      {...value.snapshot, 'assignees': <Object>[], 'tags': <Object>[]},
      value.currentToken,
      value.canRestore,
    );
  }
}

void main() {
  testWidgets('详情中空的关联人和标签明确显示无', (tester) async {
    await pumpAuditPage(
      tester,
      viewport: const Size(800, 600),
      location: AdminRoutes.taskHistory,
      page: AdminTaskHistoryPage(repository: EmptyRelationsHistory()),
    );
    await tester.tap(find.text('完成客户服务平台首页优化'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('V2 · 林雨'));
    await tester.pumpAndSettle();
    expect(find.text('无'), findsNWidgets(2));
    expect(drainLayoutExceptions(tester), isEmpty);
  });

  testWidgets('窄屏按选择顺序开放详情且人名不显示编号', (tester) async {
    await pumpAuditPage(
      tester,
      viewport: const Size(800, 600),
      location: AdminRoutes.taskHistory,
      page: AdminTaskHistoryPage(repository: ControlledHistory()),
    );
    PaperButton button(String label) =>
        tester.widget<PaperButton>(find.widgetWithText(PaperButton, label));
    expect(button('时间线').onPressed, isNull);
    expect(button('详情').onPressed, isNull);
    await tester.tap(find.text('完成客户服务平台首页优化'));
    await tester.pumpAndSettle();
    expect(button('时间线').onPressed, isNotNull);
    expect(button('详情').onPressed, isNull);
    await tester.tap(find.text('V2 · 林雨'));
    await tester.pumpAndSettle();
    expect(button('详情').onPressed, isNotNull);
    expect(find.text('林雨'), findsOneWidget);
    expect(find.text('林雨、周宁'), findsOneWidget);
    expect(find.textContaining('林雨 (#'), findsNothing);
    expect(find.textContaining('周宁 (#'), findsNothing);
    expect(drainLayoutExceptions(tester), isEmpty);
  });

  testWidgets('800宽两倍字号可切换任务、时间线和详情', (tester) async {
    final repo = ControlledHistory();
    await pumpAuditPage(
      tester,
      viewport: const Size(800, 600),
      textScale: 2,
      adminDensity: true,
      location: AdminRoutes.taskHistory,
      page: AdminTaskHistoryPage(repository: repo),
    );
    await tester.tap(find.text('完成客户服务平台首页优化'));
    await tester.pumpAndSettle();
    expect(find.text('V2 · 林雨'), findsOneWidget);
    await tester.ensureVisible(find.text('V2 · 林雨'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('V2 · 林雨'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('详情').first);
    await tester.pumpAndSettle();
    expect(find.text('恢复到此版本'), findsOneWidget);
    expect(drainLayoutExceptions(tester), isEmpty);
  });

  Future<void> pump(WidgetTester tester, ControlledHistory repo) =>
      pumpAuditPage(
        tester,
        viewport: const Size(1800, 1400),
        location: AdminRoutes.taskHistory,
        page: AdminTaskHistoryPage(repository: repo),
      );
  Future<void> choose(WidgetTester tester) async {
    await tester.tap(find.text('完成客户服务平台首页优化'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('V2 · 林雨'));
    await tester.pumpAndSettle();
  }

  Future<void> dialog(WidgetTester tester) async {
    await tester.tap(find.text('恢复到此版本'));
    await tester.pumpAndSettle();
  }

  testWidgets('三列等宽且空选择无提示，选任务不自动选版本', (tester) async {
    final repo = ControlledHistory();
    await pump(tester, repo);
    expect(find.textContaining('请选择'), findsNothing);
    expect(find.textContaining('请先选择'), findsNothing);
    final widths = [
      '任务',
      '版本时间线',
      '版本详情',
    ].map((name) => tester.getSize(find.text(name).first).width).toList();
    // 标题在各个横向拉伸面板中，宽度应一致。
    expect(widths[0], widths[1]);
    expect(widths[1], widths[2]);
    await tester.tap(find.text('完成客户服务平台首页优化'));
    await tester.pumpAndSettle();
    expect(find.text('V2 · 林雨'), findsOneWidget);
    expect(find.text('恢复到此版本'), findsNothing);
    expect(drainLayoutExceptions(tester), isEmpty);
  });
  testWidgets('取消不请求，默认不恢复关系，勾选项独立传递', (tester) async {
    final repo = ControlledHistory();
    await pump(tester, repo);
    await choose(tester);
    await dialog(tester);
    expect(
      tester
          .widgetList<CheckboxListTile>(find.byType(CheckboxListTile))
          .every((e) => e.value == false),
      isTrue,
    );
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(repo.restores, isEmpty);
    await dialog(tester);
    await tester.tap(find.text('确认恢复'));
    await tester.pumpAndSettle();
    expect(repo.restores, [(false, false)]);
    expect(find.text('V3 · 陈晓（管理员）'), findsNWidgets(2));
    await tester.tap(find.text('V2 · 林雨'));
    await tester.pumpAndSettle();
    await dialog(tester);
    await tester.tap(find.text('恢复关联人'));
    await tester.pump();
    await tester.tap(find.text('确认恢复'));
    await tester.pumpAndSettle();
    expect(repo.restores.last, (true, false));
  });
  testWidgets('恢复后时间线及来源刷新', (tester) async {
    final repo = ControlledHistory()
      ..pendingRestore = Completer<HistoryDetail>();
    await pump(tester, repo);
    await choose(tester);
    final reads = repo.versionReads;
    await dialog(tester);
    await tester.tap(find.text('确认恢复'));
    await tester.pump();
    final previous = await repo.sampleDetail('128', '503');
    final restored = HistoryVersion({
      ...previous.version.data,
      'id': 504,
      'version': 4,
      'sourceVersionId': 502,
    });
    repo.history.insert(0, restored);
    repo.pendingRestore!.complete(
      HistoryDetail(restored, previous.snapshot, previous.currentToken, false),
    );
    await tester.pumpAndSettle();
    expect(repo.versionReads, greaterThan(reads));
    expect(repo.restores, [(false, false)]);
    expect(find.textContaining('V4 ·'), findsWidgets);
    expect(find.text('恢复自历史记录 #502'), findsOneWidget);
  });

  testWidgets('恢复失败保留上下文，不显示成功，允许刷新重试', (tester) async {
    final repo = ControlledHistory()
      ..restoreError = const AppFailure(
        FailureKind.validation,
        fields: {'restoreTags': '历史标签已失效，请取消恢复标签后重试。'},
      );
    await pump(tester, repo);
    await choose(tester);
    await dialog(tester);
    await tester.tap(find.text('确认恢复'));
    await tester.pumpAndSettle();
    expect(find.text('历史标签已失效，请取消恢复标签后重试。'), findsOneWidget);
    expect(find.textContaining('已恢复并生成'), findsNothing);
    expect(find.text('刷新版本详情'), findsOneWidget);
    expect(find.text('恢复到此版本'), findsOneWidget);
  });
  testWidgets('详情在途切换任务，旧响应不留下加载或覆盖未选版本的空白', (tester) async {
    final repo = ControlledHistory();
    final late = await repo.sampleDetail('128', '502');
    repo.pendingDetails['128/502'] = Completer();
    await pump(tester, repo);
    await tester.tap(find.text('完成客户服务平台首页优化'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('V2 · 林雨'));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.tap(find.text('整理本周项目交付文档'));
    await tester.pumpAndSettle();
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('恢复到此版本'), findsNothing);
    repo.pendingDetails['128/502']!.complete(late);
    await tester.pumpAndSettle();
    expect(find.text('恢复到此版本'), findsNothing);
    await tester.tap(find.text('V2 · 林雨'));
    await tester.pumpAndSettle();
    expect(find.text('恢复到此版本'), findsOneWidget);
  });
  testWidgets('搜索作废在途详情，迟到失败不恢复错误或加载', (tester) async {
    final repo = ControlledHistory();
    repo.pendingDetails['128/502'] = Completer();
    await pump(tester, repo);
    await tester.tap(find.text('完成客户服务平台首页优化'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('V2 · 林雨'));
    await tester.pump();
    await tester.enterText(find.byType(TextField), '文档');
    await tester.tap(find.text('搜索'));
    await tester.pumpAndSettle();
    expect(find.byType(CircularProgressIndicator), findsNothing);
    repo.pendingDetails['128/502']!.completeError(
      const AppFailure(FailureKind.network, message: '旧详情读取失败'),
    );
    await tester.pumpAndSettle();
    expect(find.text('旧详情读取失败'), findsNothing);
    expect(find.text('重试'), findsNothing);
  });
  testWidgets('详情失败后搜索清除错误和无效重试目标', (tester) async {
    final repo = ControlledHistory();
    repo.detailErrors['128/502'] = const AppFailure(
      FailureKind.network,
      message: '旧详情读取失败',
    );
    await pump(tester, repo);
    await choose(tester);
    expect(find.text('旧详情读取失败'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '文档');
    await tester.tap(find.text('搜索'));
    await tester.pumpAndSettle();
    expect(find.text('旧详情读取失败'), findsNothing);
    expect(find.text('重试'), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('V2 · 林雨'), findsNothing);
  });
  testWidgets('任务切换后旧时间线响应不可覆盖新任务', (tester) async {
    final repo = ControlledHistory();
    repo.pendingVersions['128'] = Completer();
    await pump(tester, repo);
    await tester.tap(find.text('完成客户服务平台首页优化'));
    await tester.pump();
    await tester.tap(find.text('整理本周项目交付文档'));
    await tester.pumpAndSettle();
    repo.pendingVersions['128']!.complete(const HistoryPage([], 0, 0, true));
    await tester.pumpAndSettle();
    expect(find.text('V2 · 林雨'), findsOneWidget);
    expect(find.textContaining('尚无版本记录'), findsNothing);
  });
  testWidgets('恢复中禁用重复提交，权限失败清除敏感数据', (tester) async {
    final repo = ControlledHistory()..pendingRestore = Completer();
    await pump(tester, repo);
    await choose(tester);
    await dialog(tester);
    await tester.tap(find.text('确认恢复'));
    await tester.pump();
    expect(find.text('正在恢复…'), findsOneWidget);
    expect(repo.restores.length, 1);
    repo.pendingRestore!.completeError(const AppFailure(FailureKind.forbidden));
    await tester.pumpAndSettle();
    expect(find.text('无权限查看任务历史，请使用管理员账号。'), findsOneWidget);
    expect(find.text('完成客户服务平台首页优化'), findsNothing);
    expect(find.text('V2 · 林雨'), findsNothing);
  });
  for (final fails in [false, true]) {
    testWidgets('列表刷新失败后恢复在途禁用重试，${fails ? '失败' : '成功'}后释放交互', (tester) async {
      final repo = ControlledHistory();
      await pump(tester, repo);
      await choose(tester);
      repo.taskError = const AppFailure(
        FailureKind.network,
        message: '任务列表刷新失败',
      );
      await dialog(tester);
      await tester.tap(find.text('确认恢复'));
      await tester.pumpAndSettle();
      expect(find.text('任务列表刷新失败'), findsOneWidget);
      await tester.tap(find.text('V2 · 林雨'));
      await tester.pumpAndSettle();
      repo.pendingRestore = Completer();
      await dialog(tester);
      await tester.tap(find.text('确认恢复'));
      await tester.pump();
      final retry = find.widgetWithText(PaperButton, '重试');
      expect(tester.widget<PaperButton>(retry).onPressed, isNull);
      final reads = repo.taskReads;
      await tester.tap(retry);
      await tester.pump();
      expect(repo.taskReads, reads);
      expect(repo.restores.length, 2);
      expect(find.text('正在恢复…'), findsOneWidget);
      expect(tester.widget<TextField>(find.byType(TextField)).enabled, isFalse);
      if (fails) {
        repo.pendingRestore!.completeError(
          const AppFailure(FailureKind.network, message: '本次恢复失败'),
        );
      } else {
        repo.pendingRestore!.complete(await repo.sampleDetail('128', '503'));
      }
      await tester.pumpAndSettle();
      expect(find.text('正在恢复…'), findsNothing);
      expect(tester.widget<TextField>(find.byType(TextField)).enabled, isTrue);
      expect(tester.widget<PaperButton>(retry).onPressed, isNotNull);
      if (fails) {
        expect(find.text('本次恢复失败'), findsOneWidget);
        expect(
          tester
              .widget<PaperButton>(find.widgetWithText(PaperButton, '恢复到此版本'))
              .onPressed,
          isNotNull,
        );
      } else {
        expect(find.text('V3 · 陈晓（管理员）'), findsNWidgets(2));
      }
      repo.taskError = null;
      await tester.tap(retry);
      await tester.pumpAndSettle();
      expect(repo.taskReads, greaterThan(reads));
      expect(find.text('任务列表刷新失败'), findsNothing);
      expect(find.text('正在恢复…'), findsNothing);
    });
  }

  testWidgets('分页图标使用共享密度且命中足够', (tester) async {
    final repo = ControlledHistory();
    await pumpAuditPage(
      tester,
      viewport: const Size(1600, 1800),
      adminDensity: true,
      location: AdminRoutes.taskHistory,
      page: AdminTaskHistoryPage(repository: repo),
    );
    await tester.pumpAndSettle();
    for (final Finder control in <Finder>[
      find.byTooltip('上一页'),
      find.byTooltip('下一页'),
    ]) {
      expect(control, findsOneWidget);
      expect(tester.getSize(control).height, greaterThanOrEqualTo(44));
      expect(
        tester
            .getSize(
              find
                  .descendant(of: control, matching: find.byType(Container))
                  .first,
            )
            .height,
        lessThanOrEqualTo(28),
      );
    }
  });
}
