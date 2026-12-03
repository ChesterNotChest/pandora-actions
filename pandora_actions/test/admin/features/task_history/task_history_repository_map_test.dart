import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/task_history/task_history_repository.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';

final Matcher _malformed = isA<AppFailure>().having(
  (error) => error.kind,
  'kind',
  FailureKind.malformedResponse,
);

Map<String, dynamic> _taskJson() => <String, dynamic>{
  'id': 128,
  'name': '历史任务甲',
  'status': 'CLOSED',
  'versionCount': 1,
};

Map<String, dynamic> _versionJson() => <String, dynamic>{
  'id': 502,
  'version': 2,
  'actorName': '管理员甲',
  'summary': '修改详情、时间',
  'recordedAt': '2026-11-06T08:40:00Z',
  'sourceVersionId': null,
};

Map<String, dynamic> _snapshotJson() => <String, dynamic>{
  'name': '历史任务甲',
  'detail': '完善任务列表展示。',
  'startTime': '2026-11-06T01:00:00Z',
  'endTime': '2026-11-10T10:00:00Z',
  'allDay': false,
  'status': 'CLOSED',
  'completedTime': '2026-11-10T10:00:00Z',
  'creatorId': 12,
  'creatorName': '创建人甲',
  'createdTime': '2026-11-06T01:00:00Z',
  'departmentId': 10,
  'responsibleUserId': 12,
  'ownershipKnown': true,
  'assignees': <Map<String, dynamic>>[
    <String, dynamic>{'id': 12, 'name': '关联人甲'},
  ],
  'tags': <Map<String, dynamic>>[
    <String, dynamic>{'id': 3, 'name': '标签甲', 'color': '#123456'},
  ],
};

HistoryDetail _detail(Map<String, dynamic> snapshot) =>
    HistoryDetail(HistoryVersion(_versionJson()), snapshot, 'a' * 64, false);

void main() {
  test('historyTaskRejectsEachMissingOrWrongTypedRequiredField', () {
    final HistoryTask valid = HistoryTask(_taskJson());
    expect(valid.status, 'CLOSED');
    expect(valid.data.containsKey('disabled'), isFalse);

    final Map<String, Map<String, dynamic> Function()> cases =
        <String, Map<String, dynamic> Function()>{
          'missing id': () => _taskJson()..remove('id'),
          'wrong id': () => _taskJson()..['id'] = '128',
          'missing name': () => _taskJson()..remove('name'),
          'wrong name': () => _taskJson()..['name'] = 1,
          'missing status': () => _taskJson()..remove('status'),
          'wrong status': () => _taskJson()..['status'] = 1,
          'missing versionCount': () => _taskJson()..remove('versionCount'),
          'wrong versionCount': () => _taskJson()..['versionCount'] = '1',
        };
    for (final MapEntry<String, Map<String, dynamic> Function()> entry
        in cases.entries) {
      expect(
        () => HistoryTask(entry.value()),
        throwsA(_malformed),
        reason: entry.key,
      );
    }
  });

  test('historyDetailRejectsEachMissingOrWrongTypedSnapshotField', () {
    final HistoryDetail valid = _detail(_snapshotJson());
    expect(valid.snapshot['status'], 'CLOSED');
    expect(valid.snapshot.containsKey('disabled'), isFalse);

    final Map<String, void Function(Map<String, dynamic>)> cases =
        <String, void Function(Map<String, dynamic>)>{
          'missing name': (snapshot) {
            snapshot.remove('name');
          },
          'wrong name': (snapshot) {
            snapshot['name'] = 1;
          },
          'missing status': (snapshot) {
            snapshot.remove('status');
          },
          'wrong status': (snapshot) {
            snapshot['status'] = 1;
          },
          'missing startTime': (snapshot) {
            snapshot.remove('startTime');
          },
          'wrong startTime': (snapshot) {
            snapshot['startTime'] = 1;
          },
          'invalid startTime': (snapshot) {
            snapshot['startTime'] = 'not-a-date';
          },
          'missing endTime': (snapshot) {
            snapshot.remove('endTime');
          },
          'wrong endTime': (snapshot) {
            snapshot['endTime'] = 1;
          },
          'invalid endTime': (snapshot) {
            snapshot['endTime'] = 'not-a-date';
          },
          'missing createdTime': (snapshot) {
            snapshot.remove('createdTime');
          },
          'wrong createdTime': (snapshot) {
            snapshot['createdTime'] = 1;
          },
          'invalid createdTime': (snapshot) {
            snapshot['createdTime'] = 'not-a-date';
          },
          'missing allDay': (snapshot) {
            snapshot.remove('allDay');
          },
          'wrong allDay': (snapshot) {
            snapshot['allDay'] = 'false';
          },
          'missing creatorId': (snapshot) {
            snapshot.remove('creatorId');
          },
          'wrong creatorId': (snapshot) {
            snapshot['creatorId'] = '12';
          },
          'missing assignees': (snapshot) {
            snapshot.remove('assignees');
          },
          'wrong assignees': (snapshot) {
            snapshot['assignees'] = 'not-a-list';
          },
          'assignee id wrong type': (snapshot) {
            snapshot['assignees'] = <Map<String, dynamic>>[
              <String, dynamic>{'id': '12', 'name': '关联人甲'},
            ];
          },
          'assignee name wrong type': (snapshot) {
            snapshot['assignees'] = <Map<String, dynamic>>[
              <String, dynamic>{'id': 12, 'name': 1},
            ];
          },
          'missing tags': (snapshot) {
            snapshot.remove('tags');
          },
          'wrong tags': (snapshot) {
            snapshot['tags'] = 'not-a-list';
          },
          'tag id wrong type': (snapshot) {
            snapshot['tags'] = <Map<String, dynamic>>[
              <String, dynamic>{'id': '3', 'name': '标签甲'},
            ];
          },
          'tag name wrong type': (snapshot) {
            snapshot['tags'] = <Map<String, dynamic>>[
              <String, dynamic>{'id': 3, 'name': 1},
            ];
          },
          'wrong detail': (snapshot) {
            snapshot['detail'] = 1;
          },
          'wrong completedTime': (snapshot) {
            snapshot['completedTime'] = 1;
          },
          'invalid completedTime': (snapshot) {
            snapshot['completedTime'] = 'not-a-date';
          },
        };
    for (final MapEntry<String, void Function(Map<String, dynamic>)> entry
        in cases.entries) {
      final Map<String, dynamic> snapshot = _snapshotJson();
      entry.value(snapshot);
      expect(() => _detail(snapshot), throwsA(_malformed), reason: entry.key);
    }

    final Map<String, dynamic> optional = _snapshotJson()
      ..remove('detail')
      ..['completedTime'] = null;
    expect(_detail(optional).snapshot['completedTime'], isNull);
  });
}
