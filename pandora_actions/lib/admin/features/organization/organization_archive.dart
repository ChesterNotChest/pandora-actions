import 'package:flutter/foundation.dart';

import 'organization_models.dart';
import '../../../core/ui/task_status.dart';

@immutable
class ArchivedDepartment {
  const ArchivedDepartment({
    required this.id,
    required this.name,
    this.teams = const [],
    this.tasks = const [],
  });
  final String id;
  final String name;
  final List<String> teams;
  final List<ArchivedOrganizationTask> tasks;
}

@immutable
class ArchivedOrganizationTask {
  const ArchivedOrganizationTask({
    required this.id,
    required this.name,
    required this.departmentId,
    required this.status,
    required this.responsibleName,
    this.content = '',
    this.history = const [],
  });
  final String id;
  final String name;
  final String departmentId;
  final String status;
  final String responsibleName;
  final String content;
  final List<String> history;
  String get statusLabel => TaskStatus.tryParse(status)?.label ?? status;
}

/// Implemented only by the dedicated administrator archive-query adapter.
/// These immutable results cannot be supplied to normal task write flows.
abstract interface class OrganizationArchiveRepository {
  Future<List<ArchivedDepartment>> loadArchivedDepartments();
  Future<ArchivedOrganizationTask> loadArchivedTask(String id);
}

bool canReadOrganizationArchive(OrganizationViewer viewer) =>
    viewer.isKnown && viewer.position == OrgPosition.admin;

/// Separate read failure lets archived content remain readable when history fails.
abstract interface class OrganizationArchiveHistoryRepository {
  Future<List<String>> loadArchivedTaskHistory(String id);
}
