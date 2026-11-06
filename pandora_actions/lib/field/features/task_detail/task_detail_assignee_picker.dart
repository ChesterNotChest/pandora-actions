import 'package:flutter/material.dart';
import 'package:pandora_actions/shared/people_lookup/people_lookup_page.dart';
import 'package:pandora_actions/shared/people_lookup/people_lookup_repository.dart';

import 'task_detail_models.dart';
import 'task_detail_repository.dart';

LookupPerson _lookup(TaskPerson person) =>
    LookupPerson(id: person.id, name: person.name, username: '', position: '');

PeopleLookupRepository _tree(TaskAssigneeDirectory directory) =>
    directory is PeopleLookupSource
    ? (directory as PeopleLookupSource).peopleLookupRepository
    : const UnavailablePeopleLookupRepository();

/// 新建、编辑、重提及通知详情共用；取消保留原草稿。
Future<List<TaskPerson>?> showTaskAssigneePicker(
  BuildContext context, {
  required TaskAssigneeDirectory directory,
  required List<TaskPerson> selected,
}) async {
  final people = await showPeoplePicker(
    context,
    repository: _tree(directory),
    selected: selected.map(_lookup).toList(),
    title: '选择关联人',
  );
  return people
      ?.map((person) => TaskPerson(id: person.id, name: person.name))
      .toList();
}

/// 保留可注入页面入口，使用相同职工树，不构造虚假组织。
class TaskAssigneePickerSheet extends StatelessWidget {
  const TaskAssigneePickerSheet({
    super.key,
    required this.directory,
    required this.selected,
  });
  final TaskAssigneeDirectory directory;
  final List<TaskPerson> selected;

  @override
  Widget build(BuildContext context) => PeopleLookupPage(
    repository: _tree(directory),
    scope: const PeopleLookupScope(
      key: 'task-assignees',
      requireBusinessAccess: false,
    ),
    selectionMode: true,
    selectionTitle: '选择关联人',
    initialSelected: selected.map(_lookup).toList(),
    onSelectionConfirmed: (people) => Navigator.of(context).pop(
      people
          .map((person) => TaskPerson(id: person.id, name: person.name))
          .toList(),
    ),
  );
}
