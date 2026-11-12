import 'package:pandora_actions/core/errors/app_failure.dart';

typedef HistoryJson = Map<String, dynamic>;

class HistoryPage<T> {
  const HistoryPage(this.items, this.page, this.total, this.last);
  final List<T> items;
  final int page;
  final int total;
  final bool last;
}

class HistoryTask {
  HistoryTask(this.data) {
    if (data['id'] is! num ||
        data['name'] is! String ||
        data['status'] is! String ||
        data['disabled'] is! bool ||
        data['versionCount'] is! num) {
      throw AppFailure.malformedResponse();
    }
  }
  final HistoryJson data;
  String get id => '${data['id']}';
  String get name => data['name'] as String;
  String get status => data['status'] as String;
  bool get disabled => data['disabled'] == true;
  int get versionCount => (data['versionCount'] as num).toInt();
}

class HistoryVersion {
  HistoryVersion(this.data) {
    if (data['id'] is! num ||
        data['version'] is! num ||
        data['actorName'] is! String ||
        data['summary'] is! String ||
        data['recordedAt'] is! String ||
        DateTime.tryParse(data['recordedAt'] as String) == null) {
      throw AppFailure.malformedResponse();
    }
  }
  final HistoryJson data;
  String get id => '${data['id']}';
  int get number => (data['version'] as num).toInt();
  String get actor => data['actorName'] as String;
  String get recordedAt => data['recordedAt'] as String;
  String get summary => data['summary'] as String;
  String? get sourceId => data['sourceVersionId']?.toString();
}

class HistoryDetail {
  HistoryDetail(
    this.version,
    this.snapshot,
    this.currentToken,
    this.canRestore,
  ) {
    for (final field in ['name', 'status']) {
      if (snapshot[field] is! String) throw AppFailure.malformedResponse();
    }
    for (final field in ['startTime', 'endTime', 'createdTime']) {
      if (snapshot[field] is! String ||
          DateTime.tryParse(snapshot[field] as String) == null) {
        throw AppFailure.malformedResponse();
      }
    }
    if (snapshot['detail'] != null && snapshot['detail'] is! String ||
        snapshot['allDay'] is! bool ||
        snapshot['disabled'] is! bool ||
        snapshot['creatorId'] is! num ||
        snapshot['completedTime'] != null &&
            (snapshot['completedTime'] is! String ||
                DateTime.tryParse(snapshot['completedTime'] as String) ==
                    null)) {
      throw AppFailure.malformedResponse();
    }
    for (final field in ['assignees', 'tags']) {
      final values = snapshot[field];
      if (values is! List ||
          values.any(
            (value) =>
                value is! Map ||
                value['id'] is! num ||
                value['name'] != null && value['name'] is! String,
          )) {
        throw AppFailure.malformedResponse();
      }
    }
  }
  final HistoryVersion version;
  final HistoryJson snapshot;
  final String currentToken;
  final bool canRestore;
}

abstract interface class TaskHistoryRepository {
  Future<HistoryPage<HistoryTask>> tasks(String keyword, int page);
  Future<HistoryPage<HistoryVersion>> versions(String taskId, int page);
  Future<HistoryDetail> detail(String taskId, String versionId);
  Future<HistoryDetail> restore(
    String taskId,
    HistoryDetail version, {
    required bool assignees,
    required bool tags,
  });
}

class UnavailableTaskHistoryRepository implements TaskHistoryRepository {
  const UnavailableTaskHistoryRepository();
  Never _unavailable() => throw AppFailure.backendUnavailable();
  @override
  Future<HistoryPage<HistoryTask>> tasks(String keyword, int page) async =>
      _unavailable();
  @override
  Future<HistoryPage<HistoryVersion>> versions(String taskId, int page) async =>
      _unavailable();
  @override
  Future<HistoryDetail> detail(String taskId, String versionId) async =>
      _unavailable();
  @override
  Future<HistoryDetail> restore(
    String taskId,
    HistoryDetail version, {
    required bool assignees,
    required bool tags,
  }) async => _unavailable();
}
