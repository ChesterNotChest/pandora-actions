import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/task_history/task_history_repository.dart';
import 'package:pandora_actions/admin/pages/admin_task_history_page.dart';
import 'package:pandora_actions/admin/shell/admin_routes.dart';

import 'web_ui_audit_support.dart';

// 仅生成页面预览图片：示例数据，不执行真实恢复或业务接口。
class PreviewHistory implements TaskHistoryRepository {
  final rows = [
    HistoryTask({
      'id': 128,
      'name': '完成客户服务平台首页优化',
      'status': 'IN_PROGRESS',
      'disabled': false,
      'versionCount': 3,
    }),
    HistoryTask({
      'id': 127,
      'name': '整理本周项目交付文档',
      'status': 'PENDING_REVIEW',
      'disabled': false,
      'versionCount': 2,
    }),
    HistoryTask({
      'id': 126,
      'name': '核对十一月运营数据',
      'status': 'IN_PROGRESS',
      'disabled': false,
      'versionCount': 0,
    }),
  ];
  final history = [
    HistoryVersion({
      'id': 503,
      'version': 3,
      'actorName': '陈晓（管理员）',
      'recordedAt': '2026-11-06T08:40:00Z',
      'summary': '修改详情、时间',
      'sourceVersionId': null,
    }),
    HistoryVersion({
      'id': 502,
      'version': 2,
      'actorName': '林雨',
      'recordedAt': '2026-11-06T03:20:00Z',
      'summary': '修改名称、关联人',
      'sourceVersionId': null,
    }),
    HistoryVersion({
      'id': 501,
      'version': 1,
      'actorName': '林雨',
      'recordedAt': '2026-11-06T01:00:00Z',
      'summary': '创建任务',
      'sourceVersionId': null,
    }),
  ];
  @override
  Future<HistoryPage<HistoryTask>> tasks(String keyword, int page) async =>
      HistoryPage(rows, 0, rows.length, true);
  @override
  Future<HistoryPage<HistoryVersion>> versions(String taskId, int page) async =>
      HistoryPage(history, 0, history.length, true);
  @override
  Future<HistoryDetail> detail(String taskId, String versionId) async =>
      HistoryDetail(
        history.firstWhere((e) => e.id == versionId),
        {
          'name': '完成客户服务平台首页优化',
          'detail': '完善任务列表的展示层级，统一按钮、间距和空状态。\n补充交付文档，并与产品负责人确认验收范围。',
          'startTime': '2026-11-06T01:00:00Z',
          'endTime': '2026-11-10T10:00:00Z',
          'allDay': false,
          'status': 'IN_PROGRESS',
          'completedTime': null,
          'creatorId': 12,
          'creatorName': '林雨',
          'createdTime': '2026-11-06T01:00:00Z',
          'disabled': false,
          'assignees': [
            {'id': 12, 'name': '林雨'},
            {'id': 18, 'name': '周宁'},
          ],
          'tags': [
            {'id': 3, 'name': '产品优化'},
            {'id': 7, 'name': '十一月交付'},
          ],
        },
        'a' * 64,
        versionId != '503',
      );
  @override
  Future<HistoryDetail> restore(
    String taskId,
    HistoryDetail version, {
    required bool assignees,
    required bool tags,
  }) => throw UnsupportedError('预览不执行恢复');
}

void main() {
  testWidgets('capture task history selection states', (tester) async {
    final output = Directory('../outputs/screenshots/task-history')
      ..createSync(recursive: true);
    await pumpAuditPage(
      tester,
      viewport: const Size(1800, 1400),
      location: AdminRoutes.taskHistory,
      page: AdminTaskHistoryPage(repository: PreviewHistory()),
    );
    await captureAuditPng(tester, '01-no-task-selected', directory: output);
    await tester.tap(find.text('完成客户服务平台首页优化'));
    await tester.pumpAndSettle();
    await captureAuditPng(tester, '02-task-selected', directory: output);
    await tester.tap(find.text('V2 · 林雨'));
    await tester.pumpAndSettle();
    await captureAuditPng(tester, '03-version-selected', directory: output);
    await tester.tap(find.text('恢复到此版本'));
    await tester.pumpAndSettle();
    await captureAuditPng(tester, '04-restore-options', directory: output);
    expect(drainLayoutExceptions(tester), isEmpty);
  });
}
