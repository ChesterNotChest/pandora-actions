import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/personnel/personnel_list_controller.dart';
import 'package:pandora_actions/admin/features/personnel/personnel_models.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import 'support/fake_personnel_repository.dart';

void main() {
  List<Personnel> manyPeople(int count) => <Personnel>[
    for (int i = 1; i <= count; i++)
      testPersonnel(id: 'u-$i', name: '成员$i', phone: '010-000$i'),
  ];

  PersonnelListController build(
    FakePersonnelRepository repository, {
    PersonnelAccess? access,
    int pageSize = PersonnelListController.defaultPageSize,
  }) {
    return PersonnelListController(
      repository: repository,
      access: access ?? PersonnelAccess.forOperator(adminViewer),
      pageSize: pageSize,
    );
  }

  group('首屏与分页', () {
    test('首屏读取一页并保留服务端总数', () async {
      final FakePersonnelRepository repository = FakePersonnelRepository(
        records: manyPeople(25),
      );
      final PersonnelListController controller = build(
        repository,
        pageSize: 20,
      );
      addTearDown(controller.dispose);

      await controller.loadInitialIfNeeded();

      expect(controller.items.length, 20);
      expect(controller.total, 25);
      expect(controller.hasMore, isTrue);
      expect(controller.phase, AsyncPhase.ready);
      expect(repository.calls, <String>['list(0,20)']);
    });

    test('下一页追加，末页由服务端 hasMore 显式给出后不再请求', () async {
      final FakePersonnelRepository repository = FakePersonnelRepository(
        records: manyPeople(25),
      );
      final PersonnelListController controller = build(
        repository,
        pageSize: 10,
      );
      addTearDown(controller.dispose);

      await controller.loadInitialIfNeeded();
      expect(controller.items.length, 10);
      expect(controller.hasMore, isTrue);

      await controller.loadMore();
      expect(controller.items.length, 20);

      await controller.loadMore();
      expect(controller.items.length, 25);
      expect(controller.hasMore, isFalse);

      await controller.loadMore();
      expect(repository.listCallCount, 3);
      expect(repository.calls.last, 'list(20,10)');
    });

    test('空结果是空态而不是失败，也不造假数据', () async {
      final FakePersonnelRepository repository = FakePersonnelRepository();
      final PersonnelListController controller = build(repository);
      addTearDown(controller.dispose);

      await controller.loadInitialIfNeeded();

      expect(controller.items, isEmpty);
      expect(controller.phase, AsyncPhase.empty);
      expect(controller.failure, isNull);
      expect(controller.total, 0);
    });

    test('页面不可见时不请求', () async {
      final FakePersonnelRepository repository = FakePersonnelRepository(
        records: manyPeople(3),
      );
      final PersonnelListController controller = build(repository);
      addTearDown(controller.dispose);

      controller.setVisible(false);
      await controller.loadInitialIfNeeded();

      expect(repository.listCallCount, 0);
      expect(controller.items, isEmpty);
    });
  });

  group('失败与权限', () {
    test('后端未连接是显式失败，不显示为空列表', () async {
      final FakePersonnelRepository repository = FakePersonnelRepository()
        ..listFailure = const PersonnelFailure(
          PersonnelFailureKind.backendUnavailable,
        );
      final PersonnelListController controller = build(repository);
      addTearDown(controller.dispose);

      await controller.loadInitialIfNeeded();

      expect(controller.phase, AsyncPhase.failed);
      expect(controller.errorMessage, contains('暂时无法访问人员数据'));
      expect(controller.items, isEmpty);
      expect(controller.hasBlockingFailure, isTrue);
    });

    test('无权限读取进入权限态，文案统一不枚举对象', () async {
      final FakePersonnelRepository repository = FakePersonnelRepository()
        ..listFailure = const PersonnelFailure(PersonnelFailureKind.forbidden);
      final PersonnelListController controller = build(repository);
      addTearDown(controller.dispose);

      await controller.loadInitialIfNeeded();

      expect(controller.phase, AsyncPhase.denied);
      expect(controller.errorMessage, '没有执行该操作的权限。');
    });

    test('页面级无查看权限时不调用 repository', () async {
      final FakePersonnelRepository repository = FakePersonnelRepository(
        records: manyPeople(3),
      );
      final PersonnelListController controller = build(
        repository,
        access: PersonnelAccess.denied,
      );
      addTearDown(controller.dispose);

      await controller.loadInitialIfNeeded();
      await controller.loadMore();

      expect(repository.listCallCount, 0);
      expect(controller.phase, AsyncPhase.denied);
    });

    test('下一页失败保留已加载内容，重试后继续', () async {
      final FakePersonnelRepository repository = FakePersonnelRepository(
        records: manyPeople(25),
      );
      final PersonnelListController controller = build(
        repository,
        pageSize: 10,
      );
      addTearDown(controller.dispose);

      await controller.loadInitialIfNeeded();
      repository.listFailure = const PersonnelFailure(
        PersonnelFailureKind.internalError,
      );

      await controller.loadMore();

      expect(controller.items.length, 10, reason: '失败不丢弃已加载内容');
      expect(controller.hasMore, isTrue, reason: '失败不得显示为已到末尾');
      expect(controller.nextPageErrorMessage, contains('服务暂时不可用'));

      repository.listFailure = null;
      await controller.retry();

      expect(controller.items.length, 20);
      expect(controller.nextPageErrorMessage, isNull);
    });

    test('刷新失败如实呈现失败，不把旧数据当作最新结果', () async {
      final FakePersonnelRepository repository = FakePersonnelRepository(
        records: manyPeople(5),
      );
      final PersonnelListController controller = build(repository);
      addTearDown(controller.dispose);

      await controller.loadInitialIfNeeded();
      repository.listFailure = const PersonnelFailure(
        PersonnelFailureKind.timeout,
      );

      await controller.refresh();

      expect(controller.items, isEmpty, reason: '首批重建后旧内容已作废');
      expect(controller.phase, AsyncPhase.failed);
      expect(controller.errorMessage, contains('操作超时'));

      repository.listFailure = null;
      await controller.retry();
      expect(controller.items.length, 5);
      expect(controller.phase, AsyncPhase.ready);
    });
  });

  group('查询条件', () {
    test('变更查询条件按新条件重建并保留总数', () async {
      final FakePersonnelRepository repository = FakePersonnelRepository(
        records: <Personnel>[
          testPersonnel(id: 'u-1', name: '张三'),
          testPersonnel(id: 'u-2', name: '李四'),
        ],
      );
      final PersonnelListController controller = build(repository);
      addTearDown(controller.dispose);

      await controller.loadInitialIfNeeded();
      expect(controller.items.length, 2);

      await controller.applyQuery(const PersonnelQuery(keyword: ' 李 '));

      expect(repository.listQueries.last.keyword, '李');
      expect(controller.items.map((Personnel p) => p.name).toList(), <String>[
        '李四',
      ]);
      expect(controller.total, 1);
      expect(controller.query.keyword, '李');
    });

    test('相同查询条件不重复请求', () async {
      final FakePersonnelRepository repository = FakePersonnelRepository(
        records: manyPeople(3),
      );
      final PersonnelListController controller = build(repository);
      addTearDown(controller.dispose);

      await controller.loadInitialIfNeeded();
      await controller.applyQuery(const PersonnelQuery());

      expect(repository.listCallCount, 1);
    });

    test('过期响应不写入当前列表（新查询结果为准）', () async {
      final _StaleRepository repository = _StaleRepository();
      final PersonnelListController controller = build(repository);
      addTearDown(controller.dispose);

      final Future<void> stale = controller.loadInitialIfNeeded();
      await controller.applyQuery(const PersonnelQuery(keyword: '新'));
      repository.gate.complete();
      await stale;

      expect(controller.items.map((Personnel p) => p.id).toList(), <String>[
        'u-fresh',
      ]);
      expect(controller.total, 7, reason: '旧响应的总数不得覆盖新查询');
    });
  });

  group('写入能力事实', () {
    test('仅管理员获得管理他人标记', () {
      final FakePersonnelRepository repository = FakePersonnelRepository();
      final PersonnelListController admin = build(repository);
      final PersonnelListController head = build(
        repository,
        access: PersonnelAccess.forOperator(headViewer),
      );
      addTearDown(admin.dispose);
      addTearDown(head.dispose);

      expect(admin.canManageOthers, isTrue);
      expect(head.canManageOthers, isFalse);
    });
  });
}

/// 第一次读取挂起并返回旧结果；后续读取立即返回新结果。
class _StaleRepository extends FakePersonnelRepository {
  _StaleRepository()
    : super(
        records: <Personnel>[testPersonnel(id: 'u-stale', name: '旧响应')],
      );

  final Completer<void> gate = Completer<void>();
  bool _gated = false;

  @override
  Future<PersonnelSlice> listPersonnel({
    required PersonnelQuery query,
    required int offset,
    required int limit,
  }) async {
    listCallCount += 1;
    listQueries.add(query);
    if (!_gated) {
      _gated = true;
      await gate.future;
      return PersonnelSlice(
        items: <Personnel>[testPersonnel(id: 'u-stale', name: '旧响应')],
        hasMore: false,
        total: 1,
      );
    }
    return PersonnelSlice(
      items: <Personnel>[testPersonnel(id: 'u-fresh', name: '新结果')],
      hasMore: false,
      total: 7,
    );
  }
}
