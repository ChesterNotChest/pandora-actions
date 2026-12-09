import 'package:flutter/material.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import '../organization_archive.dart';
import '../organization_models.dart';

class OrganizationArchivePanel extends StatefulWidget {
  const OrganizationArchivePanel({
    super.key,
    required this.repository,
    required this.viewer,
  });
  final OrganizationArchiveRepository repository;
  final OrganizationViewer viewer;
  @override
  State<OrganizationArchivePanel> createState() => _ArchiveState();
}

class _ArchiveState extends State<OrganizationArchivePanel> {
  Future<List<ArchivedDepartment>>? departments;
  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    if (!canReadOrganizationArchive(widget.viewer)) {
      departments = null;
      return;
    }
    departments = widget.repository.loadArchivedDepartments();
  }

  @override
  void didUpdateWidget(covariant OrganizationArchivePanel old) {
    super.didUpdateWidget(old);
    if (old.viewer != widget.viewer || old.repository != widget.repository) {
      _reload();
    }
  }

  Future<void> _open(ArchivedOrganizationTask task) async {
    final detail = widget.repository.loadArchivedTask(task.id);
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('归档任务'),
        content: SizedBox(
          width: 560,
          child: FutureBuilder<ArchivedOrganizationTask>(
            future: detail,
            builder: (context, snapshot) {
              if (snapshot.hasError) return const Text('读取失败，请关闭后重试。');
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final value = snapshot.data!;
              if (value.departmentId != task.departmentId) {
                return const Text('任务所属部门不一致，请刷新后重试。');
              }
              return SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(value.name),
                    Text(value.statusLabel),
                    Text('负责人：${value.responsibleName}'),
                    SelectableText(value.content),
                    if (widget.repository
                        is OrganizationArchiveHistoryRepository)
                      _ArchiveHistory(
                        repository:
                            widget.repository
                                as OrganizationArchiveHistoryRepository,
                        taskId: value.id,
                      )
                    else
                      for (final entry in value.history) Text(entry),
                  ],
                ),
              );
            },
          ),
        ),
        actions: [
          PaperButton(
            label: '关闭',
            variant: PaperButtonVariant.secondary,
            onPressed: () => Navigator.pop(context),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!canReadOrganizationArchive(widget.viewer)) {
      return const Text('没有查看归档的权限。');
    }
    return FutureBuilder<List<ArchivedDepartment>>(
      future: departments,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('归档读取失败'),
              PaperButton(
                label: '重试',
                variant: PaperButtonVariant.secondary,
                onPressed: () => setState(_reload),
              ),
            ],
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.data!.isEmpty) return const Center(child: Text('暂无归档部门'));
        return ListView(
          children: [
            for (final department in snapshot.data!)
              ExpansionTile(
                title: Text(department.name),
                children: [
                  for (final team in department.teams)
                    ListTile(
                      leading: const Icon(Icons.account_tree_outlined),
                      title: Text(team),
                    ),
                  for (final task in department.tasks)
                    ListTile(
                      title: Text(task.name),
                      subtitle: Text(
                        '${task.statusLabel} · ${task.responsibleName}',
                      ),
                      onTap: () => _open(task),
                    ),
                ],
              ),
          ],
        );
      },
    );
  }
}

class _ArchiveHistory extends StatefulWidget {
  const _ArchiveHistory({required this.repository, required this.taskId});
  final OrganizationArchiveHistoryRepository repository;
  final String taskId;
  @override
  State<_ArchiveHistory> createState() => _ArchiveHistoryState();
}

class _ArchiveHistoryState extends State<_ArchiveHistory> {
  late Future<List<String>> entries;
  @override
  void initState() {
    super.initState();
    entries = widget.repository.loadArchivedTaskHistory(widget.taskId);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<String>>(
    future: entries,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return Column(
          children: [
            const Text('历史读取失败'),
            PaperButton(
              label: '重试历史',
              variant: PaperButtonVariant.secondary,
              onPressed: () => setState(() {
                entries = widget.repository.loadArchivedTaskHistory(
                  widget.taskId,
                );
              }),
            ),
          ],
        );
      }
      if (!snapshot.hasData) return const Text('正在读取历史…');
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('任务历史'),
          if (snapshot.data!.isEmpty) const Text('暂无历史'),
          for (final entry in snapshot.data!) Text(entry),
        ],
      );
    },
  );
}
