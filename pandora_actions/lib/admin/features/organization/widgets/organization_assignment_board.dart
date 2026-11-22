import 'organization_dialogs.dart';
import 'organization_common.dart';
import '../organization_archive.dart';
import 'organization_archive_panel.dart';

import 'package:flutter/material.dart';

import '../organization_controller.dart';
import '../organization_models.dart';
import '../organization_placement.dart';

class OrganizationAssignmentBoard extends StatefulWidget {
  const OrganizationAssignmentBoard({
    super.key,
    required this.controller,
    this.onOpenPersonnel,
  });
  final AdminOrganizationController controller;
  final Future<void> Function(String userId)? onOpenPersonnel;
  @override
  State<OrganizationAssignmentBoard> createState() => _BoardState();
}

class _BoardState extends State<OrganizationAssignmentBoard> {
  String query = '';
  OrgPosition? roleFilter;
  AdminOrganizationController get controller => widget.controller;
  Widget person(OrgPerson p, {bool readOnly = false}) {
    final tile = Card(
      child: ListTile(
        dense: true,
        title: Text(p.name),
        subtitle: Text(
          [if (p.username.isNotEmpty) p.username, p.position.label].join(' · '),
        ),
        onTap: widget.onOpenPersonnel == null
            ? null
            : () => widget.onOpenPersonnel!(p.id),
      ),
    );
    if (readOnly ||
        controller.isBusy ||
        !p.isEnabled ||
        !p.position.canBeDepartmentParticipant) {
      return tile;
    }
    return Draggable<OrgPerson>(
      data: p,
      feedback: Material(
        elevation: 6,
        child: SizedBox(width: 220, child: tile),
      ),
      childWhenDragging: Opacity(opacity: .4, child: tile),
      child: tile,
    );
  }

  String destinationLabel(OrgPlacement destination) {
    final id = destination.organizationId;
    final department = id == null
        ? null
        : controller.snapshot?.departmentOf(id);
    final team = id == null ? null : controller.snapshot?.teamOf(id);
    final parent = team == null
        ? null
        : controller.snapshot?.departmentOf(team.departmentId);
    return switch (destination.kind) {
      OrgPlacementKind.pool => '用户池；清空部门、团队和负责人岗位，角色变为员工',
      OrgPlacementKind.departmentMember =>
        '部门「${department?.name}」普通成员；清空团队并卸任负责人，角色变为员工',
      OrgPlacementKind.teamMember =>
        '部门「${parent?.name}」的团队「${team?.name}」普通成员；替换原团队并卸任负责人，角色变为员工',
      OrgPlacementKind.departmentLeader =>
        '部门「${department?.name}」负责人；角色变为部门老总，释放原岗位',
      OrgPlacementKind.teamLeader =>
        '部门「${parent?.name}」的团队「${team?.name}」负责人；角色变为团队长，释放原岗位',
      OrgPlacementKind.teamRemoval => '移出团队「${team?.name}」；保留部门，角色变为员工',
    };
  }

  Widget poolSearch() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Text('用户池'),
      TextField(
        decoration: const InputDecoration(labelText: '姓名或账号'),
        onChanged: (v) => setState(() => query = v),
      ),
      DropdownButton<OrgPosition?>(
        value: roleFilter,
        isExpanded: true,
        items: [
          const DropdownMenuItem(value: null, child: Text('全部身份')),
          for (final role in [
            OrgPosition.employee,
            OrgPosition.teamLeader,
            OrgPosition.departmentHead,
          ])
            DropdownMenuItem(value: role, child: Text(role.label)),
        ],
        onChanged: (v) => setState(() => roleFilter = v),
      ),
    ],
  );

  Widget target(
    String label,
    OrgPlacement destination,
    List<OrgPerson> people,
  ) => DragTarget<OrgPerson>(
    onWillAcceptWithDetails: (d) =>
        controller.canPlacePerson(d.data, destination),
    onAcceptWithDetails: (d) async {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('移动 ${d.data.name}'),
          content: Text(
            '确认将 ${d.data.name} 移动到${destinationLabel(destination)}？',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('确认'),
            ),
          ],
        ),
      );
      if (confirmed == true && mounted) {
        await controller.placePerson(d.data, destination);
      }
    },
    builder: (context, candidates, rejected) => Container(
      key: ValueKey(
        'org.drop.${destination.kind.name}.${destination.organizationId ?? 'pool'}',
      ),
      margin: const EdgeInsets.all(6),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        border: Border.all(
          color: candidates.isEmpty
              ? Theme.of(context).dividerColor
              : Theme.of(context).colorScheme.primary,
          width: candidates.isEmpty ? 1 : 2,
        ),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              if (people.isNotEmpty &&
                  (destination.kind == OrgPlacementKind.departmentLeader ||
                      destination.kind == OrgPlacementKind.teamLeader) &&
                  controller.canPlacePerson(people.first, destination))
                TextButton(
                  onPressed: () async {
                    final confirmed = await showDialog<bool>(
                      context: context,
                      builder: (context) => AlertDialog(
                        title: const Text('清空负责人'),
                        content: const Text('确认释放该负责人岗位？人员记录仍保留。'),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(context, false),
                            child: const Text('取消'),
                          ),
                          FilledButton(
                            onPressed: () => Navigator.pop(context, true),
                            child: const Text('确认'),
                          ),
                        ],
                      ),
                    );
                    if (confirmed == true && mounted) {
                      await controller.clearOrganizationLeader(
                        destination.kind == OrgPlacementKind.departmentLeader
                            ? OrgSelection.department(
                                destination.organizationId!,
                              )
                            : OrgSelection.team(destination.organizationId!),
                      );
                    }
                  },
                  child: const Text('清空'),
                ),
            ],
          ),
          if (people.isEmpty)
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text(
                destination.kind == OrgPlacementKind.departmentLeader ||
                        destination.kind == OrgPlacementKind.teamLeader
                    ? '未任命负责人'
                    : destination.kind == OrgPlacementKind.teamRemoval
                    ? '拖到此处移出团队'
                    : '暂无成员',
              ),
            ),
          for (final p in people) person(p),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final snapshot = controller.snapshot!;
    final roots = snapshot.directory
        .where((p) => p.isEnabled && p.position.isAdminLevel)
        .toList();
    final pool = snapshot.sortedDirectory
        .where(
          (p) =>
              p.isEnabled &&
              p.position.canBeDepartmentParticipant &&
              p.departmentId == null &&
              p.teamId == null &&
              (roleFilter == null || p.position == roleFilter) &&
              '${p.name} ${p.username}'.toLowerCase().contains(
                query.toLowerCase(),
              ),
        )
        .toList();
    final treeChildren = <Widget>[
      if (snapshot.isPartial)
        Text(
          snapshot.partialReason ?? '当前展示部分组织',
          key: OrganizationKeys.partialNotice,
        ),
      if (controller.initialContextNotice != null)
        Text(controller.initialContextNotice!),
      if (controller.selectionNotice != null) Text(controller.selectionNotice!),
      if (controller.viewer != null &&
          canReadOrganizationArchive(controller.viewer!))
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            icon: const Icon(Icons.inventory_2_outlined),
            label: const Text('部门归档'),
            onPressed: () => showDialog<void>(
              context: context,
              builder: (context) => Dialog(
                child: SizedBox(
                  width: 800,
                  height: 600,
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            const Expanded(child: Text('部门归档')),
                            IconButton(
                              onPressed: () => Navigator.pop(context),
                              icon: const Icon(Icons.close),
                            ),
                          ],
                        ),
                        Expanded(
                          child:
                              controller.repository
                                  is OrganizationArchiveRepository
                              ? OrganizationArchivePanel(
                                  repository:
                                      controller.repository
                                          as OrganizationArchiveRepository,
                                  viewer: controller.viewer!,
                                )
                              : const Center(child: Text('暂时无法读取归档，请稍后重试。')),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      if (roots.isNotEmpty) ...[
        const Text('创始人和管理员'),
        for (final p in roots) person(p, readOnly: true),
      ],
      if (snapshot.departments.isEmpty) ...[
        const Text('当前没有部门'),
        if (controller.policy?.canCreateDepartment == true)
          TextButton(
            key: OrganizationKeys.emptyCreateDepartment,
            onPressed: () => showCreateDepartmentDialog(context, controller),
            child: const Text('新建部门'),
          ),
      ],
      for (final d in controller.visibleDepartments)
        ExpansionTile(
          key: PageStorageKey('org.department.${d.id}'),
          initiallyExpanded: true,
          onExpansionChanged: (expanded) {
            if (expanded) controller.select(OrgSelection.department(d.id));
          },
          title: Text(d.name, key: OrganizationKeys.departmentNode(d.id)),
          leading: PopupMenuButton<String>(
            tooltip: '部门操作',
            onSelected: (value) async {
              switch (value) {
                case 'rename':
                  return showUpdateDepartmentDialog(context, controller, d);
                case 'team':
                  return showCreateTeamDialog(context, controller, d);
                case 'archive':
                  return showDeleteDepartmentDialog(context, controller, d);
              }
            },
            itemBuilder: (context) => [
              if (controller.policy?.canEditDepartment(d) == true)
                const PopupMenuItem(value: 'rename', child: Text('修改名称')),
              if (controller.policy?.canCreateTeamIn(d) == true)
                const PopupMenuItem(value: 'team', child: Text('新建团队')),
              if (controller.policy?.canDeleteDepartment == true)
                const PopupMenuItem(value: 'archive', child: Text('归档部门')),
            ],
          ),
          subtitle: Text('${d.memberCount} 人'),
          children: [
            target('负责人', OrgPlacement.departmentLeader(d.id), [
              if (d.leader != null) d.leader!,
            ]),
            target(
              '部门成员',
              OrgPlacement.departmentMember(d.id),
              d.members
                  .where(
                    (p) =>
                        p.id != d.leader?.id &&
                        !d.teams.any(
                          (t) => t.hasMember(p.id) || t.leader?.id == p.id,
                        ),
                  )
                  .toList(),
            ),
            for (final t in d.teams)
              ExpansionTile(
                key: PageStorageKey('org.team.${t.id}'),
                initiallyExpanded:
                    controller.selection == OrgSelection.team(t.id),
                onExpansionChanged: (expanded) {
                  if (expanded) controller.select(OrgSelection.team(t.id));
                },
                title: Text(t.name, key: OrganizationKeys.teamNode(t.id)),
                leading: PopupMenuButton<String>(
                  tooltip: '团队操作',
                  onSelected: (value) async {
                    switch (value) {
                      case 'rename':
                        return showRenameTeamDialog(context, controller, d, t);
                      case 'delete':
                        return showDeleteTeamDialog(context, controller, d, t);
                    }
                  },
                  itemBuilder: (context) => [
                    if (controller.policy?.canRenameTeam(t) == true)
                      const PopupMenuItem(value: 'rename', child: Text('修改名称')),
                    if (controller.policy?.canAssignTeamLeader(t) == true)
                      const PopupMenuItem(value: 'delete', child: Text('删除团队')),
                  ],
                ),
                children: [
                  target('负责人', OrgPlacement.teamLeader(t.id), [
                    if (t.leader != null) t.leader!,
                  ]),
                  target(
                    '团队成员',
                    OrgPlacement.teamMember(t.id),
                    t.members.where((p) => p.id != t.leader?.id).toList(),
                  ),
                  if (controller.policy?.canManageMembers(t) == true)
                    target(
                      '移出团队（保留部门）',
                      OrgPlacement.teamRemoval(t.id),
                      const [],
                    ),
                ],
              ),
          ],
        ),
    ];
    final tree = KeyedSubtree(
      key: OrganizationKeys.tree,
      child: ListView(
        key: const PageStorageKey('org.assignment.scroll'),
        children: treeChildren,
      ),
    );
    final poolPane = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        poolSearch(),
        Expanded(
          child: ListView(
            children: [target('未分配人员', const OrgPlacement.pool(), pool)],
          ),
        ),
      ],
    );
    return LayoutBuilder(
      builder: (context, constraints) =>
          constraints.maxWidth >= 820 &&
              MediaQuery.textScalerOf(context).scale(1) <= 1.3
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(flex: 2, child: tree),
                const SizedBox(width: 16),
                Expanded(child: poolPane),
              ],
            )
          : KeyedSubtree(
              key: OrganizationKeys.tree,
              child: ListView(
                key: const PageStorageKey('org.assignment.scroll'),
                children: [
                  ...treeChildren,
                  const SizedBox(height: 16),
                  poolSearch(),
                  target('未分配人员', const OrgPlacement.pool(), pool),
                ],
              ),
            ),
    );
  }
}
