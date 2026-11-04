import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/ui/task_status.dart';
import 'package:pandora_actions/field/features/home/home_models.dart';

import 'home_audit_support.dart';

/// 新 1:5 首屏的真实 Widget 截图证据；不是 golden。
///
/// 覆盖亮/暗、360/390、1.3 字号、长文本与失败态，便于人工复核摘要密度、
/// 通知入口和每日事项月历是否被顶部两区挤压。
void main() {
  Future<void> capture(
    WidgetTester tester, {
    required String name,
    required Size viewport,
    required Brightness brightness,
    required HomeTestRepository repository,
  }) async {
    await pumpHomeAudit(
      tester,
      repository: repository,
      viewport: viewport,
      brightness: brightness,
      textScale: 1.3,
    );
    expect(tester.takeException(), isNull);
    final String path = await captureHomeAuditPng(tester, name);
    final File file = File(path);
    expect(file.existsSync(), isTrue);
    expect(file.lengthSync(), greaterThan(0));
  }

  testWidgets('360x800 / 1.3 浅色首屏截图', (WidgetTester tester) async {
    await capture(
      tester,
      name: 'home-1to5-360x800-light',
      viewport: const Size(360, 800),
      brightness: Brightness.light,
      repository: readyHomeRepository(),
    );
  });

  testWidgets('390x844 / 1.3 深色首屏截图', (WidgetTester tester) async {
    await capture(
      tester,
      name: 'home-1to5-390x844-dark',
      viewport: const Size(390, 844),
      brightness: Brightness.dark,
      repository: readyHomeRepository(),
    );
  });

  testWidgets('360x800 / 1.3 长文本首屏截图', (WidgetTester tester) async {
    final String longText = '公司目标与重要事项的完整长文本，用于检查换行、省略与可读性。' * 5;
    final HomeTestRepository repository = HomeTestRepository()
      ..goals = <HomeGoalSummary>[HomeGoalSummary(id: 'g-long', text: longText)]
      ..companyTasks = <HomeTaskSummary>[
        HomeTaskSummary(
          id: 't-long',
          title: longText,
          status: TaskStatus.ongoing,
          dueAt: DateTime(2030, 1, 1),
        ),
      ];
    await capture(
      tester,
      name: 'home-1to5-360x800-long-text',
      viewport: const Size(360, 800),
      brightness: Brightness.light,
      repository: repository,
    );
  });

  testWidgets('390x844 / 1.3 失败态首屏截图', (WidgetTester tester) async {
    await capture(
      tester,
      name: 'home-1to5-390x844-failed',
      viewport: const Size(390, 844),
      brightness: Brightness.light,
      repository: failedHomeRepository(),
    );
  });
}
