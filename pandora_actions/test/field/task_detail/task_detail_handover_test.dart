import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/people_lookup/people_lookup_repository.dart';
import 'package:pandora_actions/field/features/task_detail/task_detail_body.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/task_detail/task_detail_models.dart';
import 'package:pandora_actions/field/features/task_detail/task_detail_repository.dart';

import 'fakes.dart';
import 'task_detail_page_test.dart' show pumpPage;

class HandoverFake extends FakeTaskDetailRepository
    implements TaskHandoverRepository {
  HandoverFake(TaskDetailView view) : super(view: view);
  final decisions = <bool>[];
  Completer<void>? reviewGate;
  bool loseAccessOnAccept = false;
  TaskDetailFailure? requestFailure;
  TaskDetailFailure? reviewFailure;
  final requests = <String>[];
  @override
  Future<void> requestHandover(
    String taskId,
    String targetId,
    String idempotencyKey,
  ) async {
    requests.add(targetId);
    if (requestFailure != null) throw requestFailure!;
    view = view.copyWith(
      handover: TaskHandover(
        id: 3,
        target: const TaskPerson(id: 'u2', name: '李二'),
        reviewEligible: false,
      ),
    );
  }

  @override
  Future<void> reviewHandover(
    String taskId,
    int requestId,
    bool accept, {
    int? notificationId,
  }) async {
    decisions.add(accept);
    if (reviewGate != null) await reviewGate!.future;
    if (reviewFailure != null) throw reviewFailure!;
    if (accept && loseAccessOnAccept) {
      failLoad = TaskDetailFailure.forbidden;
    }
    view = view.copyWith(clearHandover: true);
  }
}

class RecordingDirectory extends FakeAssigneeDirectory {
  PeopleLookupLocation? lastLocation;
  @override
  Future<List<PeopleLookupRow>> load(
    PeopleLookupLocation location, {
    required String keyword,
    required PeopleLookupScope scope,
  }) {
    lastLocation = location;
    return super.load(location, keyword: keyword, scope: scope);
  }
}

void main() {
  testWidgets('审核资格变化后提交被拒并收束交接入口', (tester) async {
    final repo = HandoverFake(
      buildView(viewerRole: TaskViewerRole.other).copyWith(
        handover: const TaskHandover(
          id: 3,
          target: TaskPerson(id: '2', name: '新负责人'),
          reviewEligible: true,
        ),
      ),
    );
    await pumpPage(tester, repository: repo);
    expect(find.text('同意交接'), findsOneWidget);
    repo.view = repo.view.copyWith(
      handover: const TaskHandover(
        id: 3,
        target: TaskPerson(id: '2', name: '新负责人'),
        reviewEligible: false,
      ),
    );
    repo.reviewFailure = TaskDetailFailure.forbidden;
    final responsible = repo.view.responsible;
    await tester.tap(find.text('同意交接'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('确认'));
    await tester.pumpAndSettle();
    expect(repo.decisions, [true]);
    expect(repo.loadCount, greaterThan(1));
    expect(find.text('同意交接'), findsNothing);
    expect(find.text('驳回交接'), findsNothing);
    expect(repo.view.responsible, responsible);
  });
  test('交接查找与搜索始终限定任务部门，排除当前负责人', () async {
    final delegate = RecordingDirectory();
    final directory = HandoverDepartmentDirectory(delegate, 23, 'u2');
    final rows = await directory.load(
      const PeopleLookupLocation.root(),
      keyword: '赵',
      scope: const PeopleLookupScope(
        key: 'handover',
        requireBusinessAccess: false,
      ),
    );
    expect(delegate.lastLocation!.level, PeopleLookupLevel.departmentPeople);
    expect(delegate.lastLocation!.id, '23');
    expect(rows.single.person!.name, '赵四');
    final all = await directory.load(
      const PeopleLookupLocation.root(),
      keyword: '',
      scope: const PeopleLookupScope(
        key: 'handover',
        requireBusinessAccess: false,
      ),
    );
    expect(all.map((e) => e.person!.id), ['u4']);
  });
  testWidgets('待审核时只关闭新申请', (tester) async {
    final repository = HandoverFake(
      buildView(status: TaskStatus.pendingReview),
    );
    await pumpPage(tester, repository: repository);
    expect(find.text('申请交接'), findsNothing);
    expect(repository.requests, isEmpty);
    final reviewer = HandoverFake(
      buildView(
        status: TaskStatus.pendingReview,
        viewerRole: TaskViewerRole.other,
      ).copyWith(
        handover: const TaskHandover(
          id: 3,
          target: TaskPerson(id: '2', name: '接交人'),
          reviewEligible: true,
        ),
      ),
    );
    await pumpPage(tester, repository: reviewer);
    expect(find.text('同意交接'), findsOneWidget);
    expect(find.text('驳回交接'), findsOneWidget);
  });
  testWidgets('提交后仍显示原负责人', (tester) async {
    final repo = HandoverFake(
      buildView(
        responsible: const TaskPerson(id: 'u1', name: '张一'),
      ),
    );
    await pumpPage(tester, repository: repo);
    expect(
      tester.getSize(find.byKey(const Key('task-identity-creator'))).height,
      tester.getSize(find.byKey(const Key('task-identity-responsible'))).height,
    );
    await tester.tap(find.text('申请交接'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('李二'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('确认'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('确认'));
    await tester.pumpAndSettle();
    expect(repo.requests, ['u2']);
    expect(repo.view.status, TaskStatus.ongoing);
    expect(find.text('接交人：李二'), findsOneWidget);
    final progressCard = find
        .ancestor(of: find.text('交接审核中'), matching: find.byType(PaperCard))
        .last;
    final status = find.descendant(
      of: progressCard,
      matching: find.byType(TaskStatusChip),
    );
    final handoverStatus = find.byKey(const Key('handover-status'));
    expect(tester.getTopLeft(handoverStatus).dy, tester.getTopLeft(status).dy);
    expect(
      tester.getSize(handoverStatus).height,
      tester.getSize(status).height,
    );
    expect(
      tester.getTopLeft(find.text('交接审核中')).dy,
      tester.getTopLeft(find.text('接交人：李二')).dy,
    );
    expect(find.text('申请交接'), findsNothing);
    expect(repo.view.responsible!.name, '张一');
  });

  testWidgets('快速重复点击只打开一个人员选择页', (tester) async {
    final repo = HandoverFake(buildView());
    await pumpPage(tester, repository: repo);
    await tester.tap(find.text('申请交接'));
    await tester.tap(find.text('申请交接'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.text('选择交接负责人'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('窄屏下身份卡等高且交接按钮可用', (tester) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpPage(tester, repository: HandoverFake(buildView()));
    expect(
      tester.getSize(find.byKey(const Key('task-identity-creator'))).height,
      tester.getSize(find.byKey(const Key('task-identity-responsible'))).height,
    );
    expect(find.text('申请交接'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('通过后刷新权限与身份', (tester) async {
    final repo = HandoverFake(
      buildView(
        status: TaskStatus.ongoing,
        viewerRole: TaskViewerRole.other,
      ).copyWith(
        handover: const TaskHandover(
          id: 3,
          target: TaskPerson(id: '2', name: '新负责人'),
          reviewEligible: true,
        ),
      ),
    )..loseAccessOnAccept = true;
    await pumpPage(tester, repository: repo);
    await tester.tap(find.text('同意交接'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('确认'));
    await tester.pumpAndSettle();
    expect(repo.decisions, [true]);
    expect(repo.loadCount, greaterThan(1));
    expect(find.text('同意交接'), findsNothing);
    expect(find.textContaining('没有查看'), findsWidgets);
  });

  testWidgets('当前审核人在任务详情处理交接', (tester) async {
    final gate = Completer<void>();
    final repo = HandoverFake(
      buildView(
        status: TaskStatus.ongoing,
        viewerRole: TaskViewerRole.other,
      ).copyWith(
        handover: const TaskHandover(
          id: 3,
          target: TaskPerson(id: '2', name: '特别长的交接负责人姓名'),
          reviewEligible: true,
        ),
      ),
    )..reviewGate = gate;
    await pumpPage(tester, repository: repo, viewportWidth: 320);
    expect(find.text('编辑任务'), findsNothing);
    expect(find.text('同意交接'), findsOneWidget);
    expect(find.text('驳回交接'), findsOneWidget);
    await tester.ensureVisible(find.text('同意交接'));
    await tester.tap(find.text('同意交接'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('确认'));
    await tester.pump();
    await tester.tap(find.text('同意交接'));
    await tester.pump();
    expect(repo.decisions, [true]);
    gate.complete();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
  testWidgets('无绕过审核的直接转交入口', (tester) async {
    final repo = HandoverFake(buildView());
    await pumpPage(tester, repository: repo);
    expect(find.text('申请交接'), findsOneWidget);
    expect(find.text('直接转交'), findsNothing);
    expect(find.text('更换负责人'), findsNothing);
    expect(repo.requests, isEmpty);
    expect(repo.view.responsible, buildView().responsible);
  });
  testWidgets('拒绝后正常继续任务', (tester) async {
    final repo = HandoverFake(
      buildView(
        status: TaskStatus.ongoing,
        responsible: const TaskPerson(id: '1', name: '原负责人'),
        viewerRole: TaskViewerRole.other,
      ).copyWith(
        handover: const TaskHandover(
          id: 3,
          target: TaskPerson(id: '2', name: '新负责人'),
          reviewEligible: true,
        ),
      ),
    );
    await pumpPage(tester, repository: repo);
    expect(find.text('接交人：新负责人'), findsOneWidget);
    await tester.tap(find.text('驳回交接'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('确认'));
    await tester.pumpAndSettle();
    expect(repo.decisions, [false]);
    expect(find.text('接交人：新负责人'), findsNothing);
    expect(find.text('原负责人'), findsWidgets);
  });

  testWidgets('只读任务和非法候选', (tester) async {
    final completed = HandoverFake(buildView(status: TaskStatus.closed));
    await pumpPage(tester, repository: completed);
    expect(find.text('申请交接'), findsNothing);
    expect(completed.requests, isEmpty);
    final historicalCreator = HandoverFake(
      buildView(viewerRole: TaskViewerRole.other),
    );
    await pumpPage(tester, repository: historicalCreator);
    expect(find.text('申请交接'), findsNothing);
    expect(find.text('编辑任务'), findsNothing);
    final archived = HandoverFake(buildView())
      ..failLoad = TaskDetailFailure.notFound;
    await pumpPage(tester, repository: archived);
    expect(find.text('申请交接'), findsNothing);
    final invalid = HandoverFake(buildView())
      ..requestFailure = const TaskDetailFailure(
        TaskDetailFailureKind.validation,
        message: '交接目标已失效',
      );
    await pumpPage(tester, repository: invalid);
    await tester.tap(find.text('申请交接'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('李二'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('确认'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('确认'));
    await tester.pumpAndSettle();
    expect(find.textContaining('交接目标已失效'), findsWidgets);
    expect(invalid.view.handover, isNull);
    expect(invalid.view.responsible, buildView().responsible);
  });
}
