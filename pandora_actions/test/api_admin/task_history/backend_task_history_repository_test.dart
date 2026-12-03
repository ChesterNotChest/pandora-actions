import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/task_history/api/backend_task_history_repository.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';

import '../support/test_admin_api.dart';

final Matcher _malformed = isA<AppFailure>().having(
  (error) => error.kind,
  'kind',
  FailureKind.malformedResponse,
);

const Set<String> _listKeys = <String>{
  'id',
  'lastChangedAt',
  'lastChangedBy',
  'name',
  'status',
  'versionCount',
};

const Set<String> _snapshotKeys = <String>{
  'allDay',
  'assignees',
  'completedTime',
  'createdTime',
  'creatorId',
  'creatorName',
  'departmentId',
  'detail',
  'endTime',
  'name',
  'ownershipKnown',
  'responsibleUserId',
  'startTime',
  'status',
  'tags',
};

Map<String, dynamic> _fixture(String name) {
  final dynamic decoded = jsonDecode(
    File('test/fixtures/task_history/$name').readAsStringSync(),
  );
  return (decoded as Map<dynamic, dynamic>).cast<String, dynamic>();
}

Map<String, dynamic> _copy(Map<String, dynamic> source) =>
    (jsonDecode(jsonEncode(source)) as Map<dynamic, dynamic>)
        .cast<String, dynamic>();

void main() {
  late MockBackend backend;
  late BackendTaskHistoryRepository repository;
  late Map<String, dynamic> listFixture;
  late Map<String, dynamic> detailFixture;

  setUp(() {
    backend = MockBackend();
    addTearDown(backend.api.close);
    repository = BackendTaskHistoryRepository(backend.api);
    listFixture = _fixture('list_current.json');
    detailFixture = _fixture('detail_current.json');
  });

  test('currentListPayloadWithoutDisabledParses', () async {
    backend.handler = (request) async {
      expect(request.url.path, '/api/admin/task-history');
      return ok(_copy(listFixture));
    };

    final page = await repository.tasks('', 0);
    expect(page.page, 0);
    expect(page.total, 1);
    expect(page.last, isTrue);
    final item = page.items.single;
    expect(item.id, '128');
    expect(item.name, '历史任务甲');
    expect(item.status, 'CLOSED');
    expect(item.versionCount, 1);
    expect(item.data.keys.toSet(), _listKeys);
    expect(item.data.containsKey('disabled'), isFalse);
  });

  test('currentDetailPayloadWithoutDisabledParses', () async {
    backend.handler = (request) async {
      expect(request.url.path, '/api/admin/task-history/128/versions/502');
      return ok(_copy(detailFixture));
    };

    final detail = await repository.detail('128', '502');
    expect(detail.version.id, '502');
    expect(detail.version.number, 2);
    expect(detail.version.actor, '管理员甲');
    expect(detail.snapshot['status'], 'CLOSED');
    expect(detail.snapshot['completedTime'], '2026-11-10T10:00:00Z');
    expect(detail.snapshot.keys.toSet(), _snapshotKeys);
    expect(detail.snapshot.containsKey('disabled'), isFalse);
    expect(detail.currentToken.length, 64);
    expect(detail.canRestore, isFalse);

    // Coverage note 的 null 边界：原始 JSON 的单字段 null 仍经真实
    // generated 链解析，并在页面模型收到的 Map 中保留 null。
    for (final String field in <String>['detail', 'completedTime']) {
      final Map<String, dynamic> payload = _copy(detailFixture);
      final Map<String, dynamic> snapshot =
          payload['snapshot'] as Map<String, dynamic>;
      snapshot[field] = null;
      backend.handler = (request) async {
        expect(request.url.path, '/api/admin/task-history/128/versions/502');
        return ok(payload);
      };

      final parsedDetail = await repository.detail('128', '502');
      expect(parsedDetail.snapshot.containsKey(field), isTrue, reason: field);
      expect(parsedDetail.snapshot[field], isNull, reason: field);
    }
  });

  test('generatedListMissingStatusOrIdFailsMalformedResponse', () async {
    for (final String field in <String>['status', 'id']) {
      final Map<String, dynamic> payload = _copy(listFixture);
      final Map<String, dynamic> item =
          (payload['items'] as List<dynamic>).single as Map<String, dynamic>;
      item.remove(field);
      backend.handler = (request) async => ok(payload);

      await expectLater(
        repository.tasks('', 0),
        throwsA(_malformed),
        reason: field,
      );
    }
  });

  test(
    'generatedDetailMissingStartTimeOrAllDayFailsMalformedResponse',
    () async {
      for (final String field in <String>['startTime', 'allDay']) {
        final Map<String, dynamic> payload = _copy(detailFixture);
        final Map<String, dynamic> snapshot =
            payload['snapshot'] as Map<String, dynamic>;
        snapshot.remove(field);
        backend.handler = (request) async => ok(payload);

        await expectLater(
          repository.detail('128', '502'),
          throwsA(_malformed),
          reason: field,
        );
      }
    },
  );
}
