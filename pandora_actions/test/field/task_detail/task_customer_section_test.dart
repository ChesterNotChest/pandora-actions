import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/ui/task_status.dart';
import 'package:pandora_actions/field/features/customer/customer_models.dart';
import 'package:pandora_actions/field/features/customer/customer_repository.dart';
import 'package:pandora_actions/field/features/customer/customer_route_pages.dart';
import 'package:pandora_actions/field/features/customer/widgets/task_customer_section.dart';
import 'package:pandora_actions/field/features/task_detail/task_detail_body.dart';
import 'package:pandora_actions/field/features/task_detail/task_detail_models.dart';
import 'package:pandora_actions/field/navigation/field_page_visibility.dart';

import 'fakes.dart';

const _candidate = CustomerView(
  id: 4,
  name: '可关联客户',
  type: CustomerType.enterprise,
);

class _Repository implements CustomerRepository {
  final requestedKeywords = <String>[];
  final writes = <String>[];
  bool bound = false;
  bool pagedCandidates = false;
  bool failNextPage = false;
  bool denyTaskCustomers = false;
  Completer<void>? bindGate;
  Completer<void>? candidatePageGate;
  int customerReads = 0;

  @override
  Future<CustomerPage<CustomerView>> listTaskCustomers(
    int taskId, {
    required int page,
    required int size,
  }) async {
    customerReads++;
    if (denyTaskCustomers) throw AppFailure.forbidden();
    return CustomerPage(
      items: bound ? [_candidate] : [],
      page: page,
      size: size,
      total: bound ? 1 : 0,
    );
  }

  @override
  Future<CustomerPage<CustomerView>> listTaskCandidates(
    int taskId, {
    required String keyword,
    required int page,
    required int size,
  }) async {
    requestedKeywords.add(keyword);
    if (keyword == '新查询') {
      return const CustomerPage(
        items: [_candidate],
        page: 0,
        size: 20,
        total: 1,
      );
    }
    if (pagedCandidates) {
      if (page == 1 && failNextPage) {
        failNextPage = false;
        throw StateError('page unavailable');
      }
      if (page == 1) await candidatePageGate?.future;
      final all = List.generate(
        21,
        (index) => CustomerView(
          id: index + 1,
          name: '候选 ${index + 1}',
          type: CustomerType.ordinary,
        ),
      );
      return CustomerPage(
        items: all.skip(page * size).take(size).toList(),
        page: page,
        size: size,
        total: all.length,
      );
    }
    return CustomerPage(items: [_candidate], page: page, size: size, total: 1);
  }

  @override
  Future<void> bindTaskCustomer(int taskId, int customerId) async {
    writes.add('bind:$taskId:$customerId');
    await bindGate?.future;
    bound = true;
  }

  @override
  Future<void> unbindTaskCustomer(int taskId, int customerId) async {
    writes.add('unbind:$taskId:$customerId');
    bound = false;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Widget _page(_Repository repository, {required bool editable}) => MaterialApp(
  home: Scaffold(
    body: ListView(
      children: [
        const Text('审核区'),
        TaskCustomerSection(
          repository: repository,
          taskId: 7,
          canEdit: editable,
        ),
      ],
    ),
  ),
);

void main() {
  testWidgets('审核与客户资格分开：关联时失权会刷新客户区', (tester) async {
    final gate = Completer<void>();
    final repository = _Repository()
      ..bindGate = gate
      ..bound = true;
    await tester.pumpWidget(_page(repository, editable: true));
    await tester.pumpAndSettle();
    expect(find.text('解绑'), findsOneWidget);
    await tester.tap(find.byTooltip('关联客户'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text(_candidate.name),
      ),
    );
    await tester.pumpAndSettle();
    repository.denyTaskCustomers = true;
    gate.completeError(AppFailure.forbidden());
    await tester.pumpAndSettle();
    expect(repository.customerReads, 2);
    expect(find.text(_candidate.name), findsNothing);
    expect(find.text('解绑'), findsNothing);
    expect(find.text('审核区'), findsOneWidget);
  });

  testWidgets('候选分页和失败保留：切换搜索时丢弃迟到的旧第二页', (tester) async {
    final gate = Completer<void>();
    final repository = _Repository()
      ..pagedCandidates = true
      ..candidatePageGate = gate;
    await tester.pumpWidget(_page(repository, editable: true));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('关联客户'));
    await tester.pumpAndSettle();
    final more = find.text('加载更多（共 21 位客户）');
    await tester.scrollUntilVisible(
      more,
      250,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(more);
    await tester.pump();
    await tester.enterText(find.byType(TextField), '新查询');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.text(_candidate.name), findsOneWidget);
    gate.complete();
    await tester.pumpAndSettle();
    expect(repository.requestedKeywords, ['', '', '新查询']);
    expect(find.text(_candidate.name), findsOneWidget);
    expect(find.text('候选 21'), findsNothing);
    expect(more, findsNothing);
  });

  testWidgets('紧凑入口与立即生效：关联防重且失败保留任务详情', (tester) async {
    final gate = Completer<void>();
    final repository = _Repository()..bindGate = gate;
    await tester.pumpWidget(_page(repository, editable: true));
    await tester.pumpAndSettle();
    final add = find.byWidgetPredicate(
      (widget) => widget is IconButton && widget.tooltip == '关联客户',
    );
    await tester.tap(add);
    await tester.pumpAndSettle();
    await tester.tap(find.text(_candidate.name));
    await tester.pumpAndSettle();
    expect(tester.widget<IconButton>(add).onPressed, isNull);
    await tester.tap(add, warnIfMissed: false);
    expect(repository.writes, ['bind:7:4']);
    gate.completeError(AppFailure.network());
    await tester.pumpAndSettle();
    expect(find.text('关联操作未完成，请重试'), findsOneWidget);
    expect(find.text('审核区'), findsOneWidget);
    expect(find.text(_candidate.name), findsNothing);
    expect(tester.widget<IconButton>(add).onPressed, isNotNull);
  });

  for (final (status, role, edit, review) in [
    (TaskStatus.ongoing, TaskViewerRole.responsible, true, false),
    (TaskStatus.rejected, TaskViewerRole.responsible, true, false),
    (TaskStatus.pendingReview, TaskViewerRole.strictSuperior, false, true),
    (TaskStatus.toBeClosed, TaskViewerRole.strictSuperior, false, true),
    (TaskStatus.toBeClosed, TaskViewerRole.responsible, false, false),
    (TaskStatus.closed, TaskViewerRole.responsible, false, false),
  ]) {
    testWidgets('任务详情客户与审核入口 ${status.name}/${role.name}', (tester) async {
      tester.view.physicalSize = const Size(900, 2100);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final visibility = FieldPageVisibilityController();
      addTearDown(visibility.dispose);
      final tasks = FakeTaskDetailRepository(
        view: buildView(id: '7', status: status, viewerRole: role),
      );
      final customers = _Repository()..denyTaskCustomers = true;
      await tester.pumpWidget(
        MaterialApp(
          home: CustomerRepositoryScope(
            repository: customers,
            child: FieldPageScope(
              controller: visibility,
              isVisible: true,
              child: TaskDetailBody(
                taskId: '7',
                repository: tasks,
                assigneeDirectory: FakeAssigneeDirectory(),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('关联客户'), findsOneWidget);
      expect(find.byTooltip('关联客户'), edit ? findsOneWidget : findsNothing);
      expect(find.text(_candidate.name), findsNothing);
      expect(find.text('解绑'), findsNothing);
      expect(find.text('驳回'), review ? findsOneWidget : findsNothing);
      expect(tasks.calls, ['load']);
      if (status == TaskStatus.pendingReview) {
        await tester.tap(find.text('接受'));
        await tester.pumpAndSettle();
        expect(tasks.calls, ['load', 'accept']);
        expect(tasks.view.status, TaskStatus.ongoing);
      }
    });
  }

  testWidgets('任务编辑失权后收起已打开的客户候选', (tester) async {
    final repository = _Repository();
    await tester.pumpWidget(_page(repository, editable: true));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('关联客户'));
    await tester.pumpAndSettle();
    expect(find.text('可关联客户'), findsOneWidget);

    await tester.pumpWidget(_page(repository, editable: false));
    await tester.pumpAndSettle();
    expect(find.text('可关联客户'), findsNothing);
    expect(find.text('当前无法关联客户'), findsOneWidget);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('关联客户'), findsNothing);
    expect(find.text('审核区'), findsOneWidget);
    expect(repository.writes, isEmpty);
  });

  testWidgets('紧凑入口与立即生效：绑定解绑只刷新客户区', (tester) async {
    final repository = _Repository();
    await tester.pumpWidget(_page(repository, editable: true));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('关联客户'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('可关联客户'));
    await tester.pumpAndSettle();
    expect(repository.writes, ['bind:7:4']);
    expect(find.text('可关联客户'), findsOneWidget);
    await tester.tap(find.text('解绑'));
    await tester.pumpAndSettle();
    expect(repository.writes, ['bind:7:4', 'unbind:7:4']);
    expect(find.text('可关联客户'), findsNothing);
    expect(find.text('审核区'), findsOneWidget);
  });

  testWidgets('候选搜索上限', (tester) async {
    final repository = _Repository();
    await tester.pumpWidget(_page(repository, editable: true));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('关联客户'));
    await tester.pumpAndSettle();
    final field = find.byType(TextField);
    final accepted = List.filled(128, '😀').join();
    await tester.enterText(field, ' $accepted ');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    await tester.enterText(field, '$accepted😀');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(repository.requestedKeywords, ['', accepted]);
    expect(find.text('最多输入 128 个字符'), findsOneWidget);
    expect(find.text(_candidate.name), findsOneWidget);
  });

  testWidgets('uneditable task does not publish relation actions', (
    tester,
  ) async {
    final repository = _Repository()..bound = true;
    await tester.pumpWidget(_page(repository, editable: false));
    await tester.pumpAndSettle();
    expect(find.text('可关联客户'), findsOneWidget);
    expect(find.byTooltip('关联客户'), findsNothing);
    expect(find.text('解绑'), findsNothing);
    expect(find.text('审核区'), findsOneWidget);
  });

  testWidgets('候选分页和失败保留：失败后重试并保留授权总数', (tester) async {
    final repository = _Repository()
      ..pagedCandidates = true
      ..failNextPage = true;
    await tester.pumpWidget(_page(repository, editable: true));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('关联客户'));
    await tester.pumpAndSettle();
    final more = find.text('加载更多（共 21 位客户）');
    await tester.scrollUntilVisible(
      more,
      250,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(more);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('候选 20'),
      250,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('候选 20'), findsOneWidget);
    expect(find.text('候选 21'), findsNothing);
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    expect(find.text('候选 21'), findsOneWidget);
    expect(repository.requestedKeywords, ['', '', '']);
  });
}
