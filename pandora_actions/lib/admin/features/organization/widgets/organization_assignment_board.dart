import 'organization_dialogs.dart';
import 'organization_common.dart';
import '../organization_archive.dart';
import 'organization_archive_panel.dart';

import 'package:flutter/material.dart';
import 'package:pandora_actions/core/ui/editorial_icon.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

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
  final treeScrollKey = GlobalKey();
  String query = '';
  OrgPosition? roleFilter;
  bool treeInitialized = false;
  final openDepartments = <String>{};
  final openTeams = <String>{};
  final searches = <String, TextEditingController>{};
  AdminOrganizationController get controller => widget.controller;

  @override
  void dispose() {
    for (final search in searches.values) {
      search.dispose();
    }
    super.dispose();
  }

  TextEditingController searchFor(String scope) =>
      searches.putIfAbsent(scope, () => TextEditingController());

  bool matches(OrgPerson person, String query) =>
      '${person.name} ${person.username}'.toLowerCase().contains(
        query.trim().toLowerCase(),
      );

  Widget person(OrgPerson p, {bool readOnly = false, double width = 136}) {
    final tile = SizedBox(
      width: width,
      child: Tooltip(
        message: [
          p.name,
          if (p.username.isNotEmpty) p.username,
          p.position.label,
        ].join(' · '),
        child: Material(
          color: Theme.of(context).colorScheme.surface,
          shape: RoundedRectangleBorder(
            borderRadius: AppTheme.colors(context)
                .panelRadius(BorderRadius.circular(5)),
            side: BorderSide(
              color: AppTheme.colors(context).isAdminLight
                  ? AppTheme.colors(context).hairline
                  : Theme.of(context).dividerColor.withValues(alpha: .25),
            ),
          ),
          child: InkWell(
            borderRadius: AppTheme.colors(context)
                .panelRadius(BorderRadius.circular(5)),
            onTap: widget.onOpenPersonnel == null
                ? null
                : () => widget.onOpenPersonnel!(p.id),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              child: Row(
                children: [
                  if (AppTheme.colors(context).isAdminLight)
                    EditorialIcon(
                      readOnly ? EditorialGlyph.lock : EditorialGlyph.handle,
                      color: AppTheme.colors(context).inkMuted,
                      size: 14,
                    )
                  else
                    Icon(
                      readOnly
                          ? Icons.verified_user_outlined
                          : Icons.drag_indicator,
                      size: 14,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          p.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.labelMedium
                              ?.copyWith(fontSize: 12, height: 1.3),
                        ),
                        Text(
                          p.position.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(fontSize: 10, height: 1.3),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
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
        elevation: 4,
        borderRadius: AppTheme.colors(context)
            .panelRadius(BorderRadius.circular(5)),
        child: tile,
      ),
      childWhenDragging: Opacity(opacity: .3, child: tile),
      child: tile,
    );
  }

  // A team leader may release a member from their team, without gaining
  // department maintenance or permission to release any leader appointment.
  OrgPlacement effectiveDestination(
    OrgPerson person,
    OrgPlacement destination,
  ) {
    if (destination.kind == OrgPlacementKind.departmentMember &&
        person.departmentId == destination.organizationId &&
        person.teamId != null &&
        !controller.canPlacePerson(person, destination)) {
      return OrgPlacement.teamRemoval(person.teamId!);
    }
    return destination;
  }

  Widget dropSurface(
    OrgPlacement destination,
    Widget Function(bool active) builder, {
    String? headerKey,
  }) {
    bool accepts(OrgPerson person) => controller.canPlacePerson(
      person,
      effectiveDestination(person, destination),
    );
    if (!controller.snapshot!.directory.any(accepts)) return builder(false);
    return DragTarget<OrgPerson>(
      key: headerKey == null ? null : ValueKey(headerKey),
      onWillAcceptWithDetails: (d) => accepts(d.data),
      onAcceptWithDetails: (d) => controller.placePerson(
        d.data,
        effectiveDestination(d.data, destination),
      ),
      builder: (context, candidates, rejected) =>
          builder(candidates.isNotEmpty),
    );
  }

  Widget organizationTitle(String name, Key key, OrgPlacement destination) =>
      dropSurface(
        destination,
        (active) => Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 4),
          decoration: BoxDecoration(
            color: active
                ? Theme.of(context).colorScheme.primaryContainer
                : Colors.transparent,
            borderRadius: AppTheme.colors(context)
                .panelRadius(BorderRadius.circular(6)),
          ),
          child: Text(
            name,
            key: key,
            style: Theme.of(context).textTheme.titleSmall,
          ),
        ),
        headerKey:
            'org.header.${destination.kind.name}.${destination.organizationId}',
      );

  Widget memberSearch(String scope, String label, {bool pool = false}) {
    final input = searchFor(scope);
    return Align(
      alignment: Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 280),
        child: Row(
          children: [
            Expanded(
              child: PaperTextField(
                key: ValueKey('org.search.$scope'),
                label: pool ? '姓名或账号' : label,
                controller: input,
                onChanged: (v) => setState(() {
                  if (pool) query = v;
                }),
              ),
            ),
            if (input.text.isNotEmpty)
              PaperIconButton(
                key: ValueKey('org.search.clear.$scope'),
                glyph: PaperGlyph.close,
                semanticLabel: '清除搜索',
                tooltip: '清除搜索',
                onPressed: () => setState(() {
                  input.clear();
                  if (pool) query = '';
                }),
              ),
          ],
        ),
      ),
    );
  }

  Widget poolSearch() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          AppTheme.colors(context).isAdminLight
              ? EditorialIcon(
                  EditorialGlyph.people,
                  color: AppTheme.colors(context).violetMark,
                  size: 18,
                )
              : const Icon(Icons.people_outline, size: 18),
          const SizedBox(width: 6),
          Text('用户池', style: Theme.of(context).textTheme.titleSmall),
        ],
      ),
      const SizedBox(height: 4),
      Text('拖入组织分配 · 拖回此处离开部门', style: Theme.of(context).textTheme.bodySmall),
      const SizedBox(height: 8),
      memberSearch('pool', '姓名或账号', pool: true),
      const SizedBox(height: 8),
      PaperDropdownField<String>(
        label: '身份',
        hintText: '全部身份',
        value: roleFilter?.name ?? '',
        items: [
          const PaperDropdownItem(value: '', label: '全部身份'),
          for (final role in [
            OrgPosition.employee,
            OrgPosition.teamLeader,
            OrgPosition.departmentHead,
          ])
            PaperDropdownItem(value: role.name, label: role.label),
        ],
        onChanged: (value) => setState(() {
          roleFilter = value == null || value.isEmpty
              ? null
              : OrgPosition.values.firstWhere((role) => role.name == value);
        }),
      ),
      const SizedBox(height: 8),
    ],
  );

  Widget target(
    String label,
    OrgPlacement destination,
    List<OrgPerson> people, {
    int? total,
  }) {
    final leader =
        destination.kind == OrgPlacementKind.departmentLeader ||
        destination.kind == OrgPlacementKind.teamLeader;
    final pool = destination.kind == OrgPlacementKind.pool;
    final scope =
        '${destination.kind == OrgPlacementKind.departmentMember ? 'department' : 'team'}.${destination.organizationId}';
    final needle = leader || pool ? '' : searchFor(scope).text;
    final visible = people.where((p) => matches(p, needle)).toList();
    final searching =
        needle.trim().isNotEmpty ||
        (pool && (query.trim().isNotEmpty || roleFilter != null));
    return dropSurface(
      destination,
      (active) => Container(
        key: ValueKey(
          'org.drop.${destination.kind.name}.${destination.organizationId ?? 'pool'}',
        ),
        width: double.infinity,
        padding: const EdgeInsets.all(8),
        constraints: const BoxConstraints(minHeight: 74),
        decoration: BoxDecoration(
          color: active
              ? Theme.of(context).colorScheme.primaryContainer
                    .withValues(alpha: .65)
              : Theme.of(context).colorScheme.surfaceContainerLow,
          border: Border.all(
            color: active
                ? Theme.of(context).colorScheme.primary
                : AppTheme.colors(context).isAdminLight
                ? AppTheme.colors(context).hairline
                : Theme.of(context).dividerColor.withValues(alpha: .3),
            width: active ? 2 : 1,
          ),
          borderRadius: AppTheme.colors(context)
              .panelRadius(BorderRadius.circular(7)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (AppTheme.colors(context).isAdminLight)
                  EditorialIcon(
                    leader ? EditorialGlyph.person : EditorialGlyph.people,
                    color: leader
                        ? AppTheme.colors(context).ochreIcon
                        : AppTheme.colors(context).blueIcon,
                    size: 14,
                  )
                else
                  Icon(
                    leader ? Icons.person_outline : Icons.people_outline,
                    size: 14,
                  ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    label,
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                ),
                Text(
                  searching
                      ? '${visible.length} / ${total ?? people.length}'
                      : '${total ?? people.length}',
                  key: ValueKey(
                    'org.count.${destination.kind.name}.${destination.organizationId ?? 'pool'}',
                  ),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
            if (!leader && !pool) ...[
              const SizedBox(height: 6),
              memberSearch(
                scope,
                destination.kind == OrgPlacementKind.departmentMember
                    ? '搜索无分组部门成员'
                    : '搜索本团队成员',
              ),
            ],
            const SizedBox(height: 6),
            if (visible.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  leader
                      ? '未任命负责人 · 拖入任命'
                      : searching
                      ? '没有匹配的成员'
                      : pool
                      ? '拖到这里离开部门'
                      : '暂无成员 · 拖入加入',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            LayoutBuilder(
              builder: (context, constraints) {
                final columns =
                    ((constraints.maxWidth + 4) / (pool ? 112 : 124))
                        .floor()
                        .clamp(1, 1000);
                final width =
                    ((constraints.maxWidth - (columns - 1) * 4) / columns)
                        .clamp(0.0, 136.0);
                return Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  children: [for (final p in visible) person(p, width: width)],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget slots(
    OrgPlacement leader,
    OrgPerson? occupant,
    String memberLabel,
    OrgPlacement members,
    List<OrgPerson> people,
  ) => LayoutBuilder(
    builder: (context, constraints) {
      final leaderSlot = target('负责人', leader, [?occupant]);
      final memberStack = target(memberLabel, members, people);
      return constraints.maxWidth >= 420
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(width: 160, child: leaderSlot),
                const SizedBox(width: 8),
                Expanded(child: memberStack),
              ],
            )
          : Column(
              children: [leaderSlot, const SizedBox(height: 8), memberStack],
            );
    },
  );

  void initializeTree(List<OrgDepartment> departments) {
    if (departments.isEmpty) return;
    final lostDepartment = openDepartments.any(
      (id) => !departments.any((d) => d.id == id),
    );
    openDepartments.removeWhere((id) => !departments.any((d) => d.id == id));
    openTeams.removeWhere(
      (id) => !departments.any((d) => d.teams.any((t) => t.id == id)),
    );
    if (treeInitialized && !(lostDepartment && openDepartments.isEmpty)) return;
    final selected = controller.selection;
    final team = selected?.kind == OrgNodeKind.team
        ? controller.snapshot!.teamOf(selected!.id)
        : null;
    final id =
        team?.departmentId ??
        (selected?.kind == OrgNodeKind.department ? selected?.id : null);
    final department = departments.firstWhere(
      (d) => d.id == id,
      orElse: () => departments.first,
    );
    openDepartments.add(department.id);
    if (department.teams.isNotEmpty) {
      openTeams.add(
        department.teams.any((t) => t.id == team?.id)
            ? team!.id
            : department.teams.first.id,
      );
    }
    treeInitialized = true;
  }

  void toggleDepartment(OrgDepartment d) {
    setState(() {
      if (!openDepartments.remove(d.id)) openDepartments.add(d.id);
    });
    if (openDepartments.contains(d.id)) {
      controller.select(OrgSelection.department(d.id));
    }
  }

  void toggleTeam(OrgTeam t) {
    setState(() {
      if (!openTeams.remove(t.id)) openTeams.add(t.id);
    });
    if (openTeams.contains(t.id)) controller.select(OrgSelection.team(t.id));
  }

  Widget treeRow({
    required String kind,
    required String id,
    required String name,
    required bool opened,
    required int count,
    required Key titleKey,
    required OrgPlacement destination,
    required VoidCallback toggle,
    required Widget menu,
  }) => Container(
    key: ValueKey('org.row.$kind.$id'),
    constraints: const BoxConstraints(minHeight: 32),
    margin: const EdgeInsets.only(bottom: 2),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerLow,
      borderRadius: AppTheme.colors(context)
          .panelRadius(BorderRadius.circular(4)),
    ),
    child: Row(
      children: [
        PaperIconButton(
          key: ValueKey('org.toggle.$kind.$id'),
          glyph: opened ? PaperGlyph.chevronDown : PaperGlyph.chevronRight,
          semanticLabel: '${opened ? '收起' : '展开'}$name',
          tooltip: '${opened ? '收起' : '展开'}$name',
          size: 18,
          onPressed: toggle,
        ),
        if (AppTheme.colors(context).isAdminLight)
          EditorialIcon(
            kind == 'department'
                ? EditorialGlyph.organization
                : EditorialGlyph.people,
            color: kind == 'department'
                ? AppTheme.colors(context).ochreIcon
                : AppTheme.colors(context).greenIcon,
            size: 17,
          )
        else
          Icon(
            kind == 'department'
                ? Icons.business_outlined
                : Icons.groups_outlined,
            size: 17,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        const SizedBox(width: 4),
        Expanded(
          child: InkWell(
            onTap: toggle,
            child: organizationTitle(name, titleKey, destination),
          ),
        ),
        Text(
          kind == 'department' ? '部门' : '团队',
          style: Theme.of(context).textTheme.labelSmall,
        ),
        const SizedBox(width: 6),
        Text('$count', style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(width: 4),
        SizedBox(width: 30, height: 30, child: menu),
      ],
    ),
  );

  Widget treeBranch(String id, List<({String id, Widget child})> children) =>
      Container(
        key: ValueKey('org.branch.$id'),
        margin: const EdgeInsets.only(left: 14),
        decoration: BoxDecoration(
          border: Border(
            left: BorderSide(
              color: Theme.of(context).colorScheme.outline
                  .withValues(alpha: .55),
            ),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final entry in children)
              Stack(
                children: [
                  Positioned(
                    left: 0,
                    top: 16,
                    width: 14,
                    height: 1,
                    child: ColoredBox(
                      key: ValueKey('org.connector.${entry.id}'),
                      color: Theme.of(context).colorScheme.outline
                          .withValues(alpha: .55),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(left: 14, bottom: 6),
                    child: entry.child,
                  ),
                ],
              ),
          ],
        ),
      );

  Widget departmentMenu(OrgDepartment d) => PopupMenuButton<String>(
    tooltip: '部门操作',
    padding: EdgeInsets.zero,
    iconSize: 17,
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
  );

  Widget teamMenu(OrgDepartment d, OrgTeam t) => PopupMenuButton<String>(
    tooltip: '团队操作',
    padding: EdgeInsets.zero,
    iconSize: 17,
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
  );

  Widget teamPanel(OrgDepartment d, OrgTeam t) => Column(
    key: ValueKey('org.team.panel.${t.id}'),
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      treeRow(
        kind: 'team',
        id: t.id,
        name: t.name,
        opened: openTeams.contains(t.id),
        count: t.memberCount,
        titleKey: OrganizationKeys.teamNode(t.id),
        destination: OrgPlacement.teamMember(t.id),
        toggle: () => toggleTeam(t),
        menu: teamMenu(d, t),
      ),
      if (openTeams.contains(t.id))
        treeBranch('team.${t.id}', [
          (
            id: 'team.slots.${t.id}',
            child: slots(
              OrgPlacement.teamLeader(t.id),
              t.leader,
              '团队成员',
              OrgPlacement.teamMember(t.id),
              t.members.where((p) => p.id != t.leader?.id).toList(),
            ),
          ),
        ]),
    ],
  );

  Widget departmentPanel(OrgDepartment d) => Column(
    key: ValueKey('org.department.panel.${d.id}'),
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      treeRow(
        kind: 'department',
        id: d.id,
        name: d.name,
        opened: openDepartments.contains(d.id),
        count: d.memberCount,
        titleKey: OrganizationKeys.departmentNode(d.id),
        destination: OrgPlacement.departmentMember(d.id),
        toggle: () => toggleDepartment(d),
        menu: departmentMenu(d),
      ),
      if (openDepartments.contains(d.id))
        treeBranch('department.${d.id}', [
          (
            id: 'department.slots.${d.id}',
            child: slots(
              OrgPlacement.departmentLeader(d.id),
              d.leader,
              '无分组部门成员',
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
          ),
          for (final t in d.teams) (id: 'team.${t.id}', child: teamPanel(d, t)),
        ]),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final snapshot = controller.snapshot!;
    final departments = controller.visibleDepartments;
    initializeTree(departments);
    final roots = snapshot.directory
        .where((p) => p.isEnabled && p.position.isAdminLevel)
        .toList();
    final allPool = snapshot.sortedDirectory
        .where(
          (p) =>
              p.isEnabled &&
              p.position.canBeDepartmentParticipant &&
              p.departmentId == null &&
              p.teamId == null,
        )
        .toList();
    final pool = allPool
        .where(
          (p) =>
              (roleFilter == null || p.position == roleFilter) &&
              matches(p, query),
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
      if (roots.isNotEmpty) ...[
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerLow,
            borderRadius: AppTheme.colors(context)
                .panelRadius(BorderRadius.circular(10)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('创始人和管理员', style: Theme.of(context).textTheme.labelSmall),
              const SizedBox(height: 4),
              Wrap(
                spacing: 4,
                runSpacing: 4,
                children: [for (final p in roots) person(p, readOnly: true)],
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
      ],
      Text('组织架构', style: Theme.of(context).textTheme.titleSmall),
      Text(
        '展开目录查看人员 · 拖到负责人槽任命，拖到组织名称或成员区调动',
        style: Theme.of(context).textTheme.bodySmall,
      ),
      const SizedBox(height: 8),

      if (snapshot.departments.isEmpty) ...[
        const Text('当前没有部门'),
        if (controller.policy?.canCreateDepartment == true)
          PaperButton(
            key: OrganizationKeys.emptyCreateDepartment,
            label: '新建部门',
            variant: PaperButtonVariant.secondary,
            onPressed: () => showCreateDepartmentDialog(context, controller),
          ),
      ],
      for (final d in departments) departmentPanel(d),
    ];
    final tree = KeyedSubtree(
      key: OrganizationKeys.tree,
      child: ListView(key: treeScrollKey, children: treeChildren),
    );
    final poolPane = dropSurface(
      const OrgPlacement.pool(),
      (active) => Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          borderRadius: AppTheme.colors(context)
              .panelRadius(BorderRadius.circular(10)),
          border: Border.all(
            color: active
                ? Theme.of(context).colorScheme.primary
                : AppTheme.colors(context).isAdminLight
                ? AppTheme.colors(context).hairline
                : Theme.of(context).dividerColor.withValues(alpha: .35),
            width: active ? 2 : 1,
          ),
          color: active
              ? Theme.of(context).colorScheme.primaryContainer
                    .withValues(alpha: .3)
              : Theme.of(context).brightness == Brightness.light
              ? AppTheme.colors(context).lilac
              : Color.alphaBlend(
                  Theme.of(context).colorScheme.primary.withValues(alpha: .12),
                  Theme.of(context).colorScheme.surfaceContainerLow,
                ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            poolSearch(),
            Expanded(
              child: ListView(
                children: [
                  target(
                    '未分配人员',
                    const OrgPlacement.pool(),
                    pool,
                    total: allPool.length,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    return LayoutBuilder(
      builder: (context, constraints) =>
          constraints.maxWidth >= 820 &&
              MediaQuery.textScalerOf(context).scale(1) <= 1.3
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: tree),
                const SizedBox(width: 12),
                SizedBox(
                  width: (constraints.maxWidth * .28).clamp(260.0, 360.0),
                  child: poolPane,
                ),
              ],
            )
          : KeyedSubtree(
              key: OrganizationKeys.tree,
              child: ListView(
                key: treeScrollKey,
                children: [
                  ...treeChildren,
                  const SizedBox(height: 12),
                  poolSearch(),
                  target(
                    '未分配人员',
                    const OrgPlacement.pool(),
                    pool,
                    total: allPool.length,
                  ),
                ],
              ),
            ),
    );
  }
}

Widget organizationArchiveButton(
  BuildContext context,
  AdminOrganizationController controller,
) {
  if (controller.viewer == null ||
      !canReadOrganizationArchive(controller.viewer!)) {
    return const SizedBox.shrink();
  }
  return TextButton.icon(
    icon: AppTheme.colors(context).isAdminLight
        ? EditorialIcon(
            EditorialGlyph.archive,
            color: AppTheme.colors(context).ochreIcon,
          )
        : const Icon(Icons.inventory_2_outlined),
    label: const Text('部门归档'),
    onPressed: () => showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        child: SizedBox(
          width: 960,
          height: 640,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                Row(
                  children: [
                    const Expanded(child: Text('部门归档')),
                    PaperIconButton(
                      glyph: PaperGlyph.close,
                      semanticLabel: '关闭部门归档',
                      tooltip: '关闭部门归档',
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
                Expanded(
                  child: controller.repository is OrganizationArchiveRepository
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
  );
}
