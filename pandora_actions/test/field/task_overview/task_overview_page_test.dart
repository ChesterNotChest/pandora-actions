import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/task_detail/task_detail_models.dart';
import 'package:pandora_actions/field/features/task_overview/task_overview_page.dart';
import 'package:pandora_actions/field/features/task_overview/task_overview_repository.dart';

OverviewTask item(String id) => OverviewTask(
  id: id,
  name: '自营产品 · 秋季新品包装与生产跟进 $id',
  status: TaskStatus.ongoing,
  deadline: DateTime(2026, 11, 12),
  detail: TaskDetailView(
    id: id,
    name: '新品包装',
    status: TaskStatus.ongoing,
    detail: '首批样品已确认，正在协调供应商排期。\n本周完成包装打样，下周安排生产。',
    startAt: DateTime(2026, 10, 1),
    deadline: DateTime(2026, 11, 12),
    creator: const TaskPerson(id: '5', name: '产品负责人'),
    assignees: const [
      TaskPerson(id: '6', name: '设计组'),
      TaskPerson(id: '7', name: '采购组'),
    ],
    viewerRole: TaskViewerRole.other,
  ),
);

class Repo implements TaskOverviewRepository {
  final calls = <int>[];
  late Future<OverviewPage> Function(int) read;
  @override
  Future<OverviewPage> loadPage(int page) {
    calls.add(page);
    return read(page);
  }
}

void main() {
  setUpAll(() async {
    final loader = FontLoader('NotoSansSC')
      ..addFont(rootBundle.load('assets/fonts/NotoSansSC-VF.ttf'));
    await loader.load();
  });
  Widget host(
    Repo repo, {
    Future<void> Function(String)? open,
    Key? boundary,
  }) => MaterialApp(
    theme: AppTheme.light(),
    home: RepaintBoundary(
      key: boundary,
      child: TaskOverviewPage(repository: repo, onOpenTask: open),
    ),
  );

  testWidgets('卡片字段、窄屏长文本、详情返回刷新，并输出验收截图', (tester) async {
    tester.view.physicalSize = const Size(390, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repo = Repo()
      ..read = (_) async =>
          OverviewPage(items: [item('1')], total: 1, last: true);
    final boundary = GlobalKey();
    var opened = '';
    await tester.pumpWidget(
      host(
        repo,
        boundary: boundary,
        open: (id) async {
          opened = id;
        },
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('紧急程度'), findsNothing);
    expect(find.textContaining('进度备注'), findsNothing);
    expect(find.textContaining('负责人（关联人）'), findsNothing);
    expect(find.text('关联人'), findsOneWidget);
    expect(find.text('设计组、采购组'), findsOneWidget);
    expect(find.text('任务详情'), findsOneWidget);
    expect(find.text('任务状态 · 进行中'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.runAsync(() async {
      final image =
          await (boundary.currentContext!.findRenderObject()
                  as RenderRepaintBoundary)
              .toImage();
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final file = File('../.ci-artifacts/task-overview-mobile.png');
      await file.parent.create(recursive: true);
      await file.writeAsBytes(bytes!.buffer.asUint8List());
      image.dispose();
    });
    await tester.ensureVisible(find.text('查看详情 →'));
    await tester.tap(find.text('查看详情 →'));
    await tester.pumpAndSettle();
    expect(opened, '1');
    expect(repo.calls, [0, 0]);
  });

  testWidgets('分页失败重试原页，去重并到达末页', (tester) async {
    var failed = false;
    final repo = Repo()
      ..read = (page) async {
        if (page == 0) {
          return OverviewPage(items: [item('1')], total: 2, last: false);
        }
        if (!failed) {
          failed = true;
          throw AppFailure.network(message: '网络中断');
        }
        return OverviewPage(
          items: [item('1'), item('2')],
          total: 2,
          last: true,
        );
      };
    await tester.pumpWidget(host(repo));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('加载更多任务'), 250);
    await tester.tap(find.text('加载更多任务'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('重试'), 150);
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    expect(repo.calls, [0, 1, 1]);
    expect(find.byKey(const ValueKey('1')), findsOneWidget);
    expect(find.byKey(const ValueKey('2')), findsOneWidget);
    expect(find.text('加载更多任务'), findsNothing);
  });

  testWidgets('失败与真正空态区分，销毁后迟到结果无异常', (tester) async {
    final repo = Repo()
      ..read = (_) async => throw AppFailure.network(message: '网络中断');
    await tester.pumpWidget(host(repo));
    await tester.pumpAndSettle();
    expect(find.text('网络中断'), findsOneWidget);
    expect(find.text('暂无有权限查看的任务。'), findsNothing);
    repo.read = (_) async =>
        const OverviewPage(items: [], total: 0, last: true);
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    expect(find.text('暂无有权限查看的任务。'), findsOneWidget);
    final pending = Completer<OverviewPage>();
    repo.read = (_) => pending.future;
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(host(repo));
    await tester.pump();
    await tester.pumpWidget(const SizedBox());
    pending.complete(const OverviewPage(items: [], total: 0, last: true));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('刷新丢弃旧分页响应，窄屏放大字体无溢出', (tester) async {
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final first = Completer<OverviewPage>();
    final second = Completer<OverviewPage>();
    final repo = Repo()..read = (_) => first.future;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.6)),
          child: TaskOverviewPage(repository: repo),
        ),
      ),
    );
    await tester.pump();
    repo.read = (_) => second.future;
    final refresh = tester
        .widget<FieldPageFrame>(find.byType(FieldPageFrame))
        .onRefresh!();
    second.complete(OverviewPage(items: [item('new')], total: 1, last: true));
    await refresh;
    await tester.pumpAndSettle();
    first.complete(OverviewPage(items: [item('old')], total: 1, last: true));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('new')), findsOneWidget);
    expect(find.byKey(const ValueKey('old')), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
