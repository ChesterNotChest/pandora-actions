import 'dart:async';

import 'package:flutter/material.dart';
import 'package:pandora_actions/admin/shell/admin_long_text.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import '../organization_controller.dart';
import '../organization_models.dart';
import '../organization_policy.dart';
import 'organization_common.dart';
import 'organization_dialogs.dart';

/// 所选节点的详情与当前操作（主从布局中的“从”）。
///
/// 一个连贯的承载区：节点上下文 → 当前身份的资格说明 → 详情与成员 → 授权动作。
/// 不把同一组团队关系再铺成第二个列表栏或额外的任命窄栏。
class OrganizationDetailPanel extends StatelessWidget {
  const OrganizationDetailPanel({
    super.key,
    required this.controller,
    this.onOpenPersonnel,
  });

  final AdminOrganizationController controller;

  /// 从成员行进入人员详情（携带用户标识）；返回后由页面刷新组织数据。
  final Future<void> Function(String userId)? onOpenPersonnel;

  @override
  Widget build(BuildContext context) {
    final snapshot = controller.snapshot;
    final selection = controller.selection;
    final policy = controller.policy;
    Widget child;
    if (snapshot == null || policy == null) {
      child = const _MessageDetail(
        icon: PaperGlyph.info,
        title: '组织详情',
        message: '选择部门或团队后，这里显示详情和可维护操作。',
      );
    } else if (selection == null) {
      child = _MessageDetail(
        icon: PaperGlyph.list,
        title: '尚未选择组织节点',
        message: '请在上方组织树中选择部门或团队。',
      );
    } else if (selection.kind == OrgNodeKind.department) {
      final department = snapshot.departmentOf(selection.id);
      child = department == null
          ? _MissingNodeDetail(controller: controller)
          : _DepartmentDetail(
              controller: controller,
              department: department,
              policy: policy,
              onOpenPersonnel: onOpenPersonnel,
            );
    } else {
      final team = snapshot.teamOf(selection.id);
      final department = snapshot.departmentOfTeam(selection.id);
      child = (team == null || department == null)
          ? _MissingNodeDetail(controller: controller)
          : _TeamDetail(
              controller: controller,
              department: department,
              team: team,
              policy: policy,
              onOpenPersonnel: onOpenPersonnel,
            );
    }
    return PaperCard(
      key: OrganizationKeys.detail,
      padding: const EdgeInsets.all(AppSpace.md),
      child: child,
    );
  }
}

class _MessageDetail extends StatelessWidget {
  const _MessageDetail({
    required this.icon,
    required this.title,
    required this.message,
  });

  final PaperGlyph icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final text = AppTheme.text(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            PaperIcon(icon, semanticLabel: title),
            const SizedBox(width: AppSpace.iconText),
            Expanded(child: Text(title, style: text.section)),
          ],
        ),
        const SizedBox(height: AppSpace.sm),
        Expanded(
          child: Align(
            alignment: Alignment.topLeft,
            child: AdminScrollableText(
              text: message,
              style: text.body,
              maxHeight: 320,
            ),
          ),
        ),
      ],
    );
  }
}

class _MissingNodeDetail extends StatelessWidget {
  const _MissingNodeDetail({required this.controller});

  final AdminOrganizationController controller;

  @override
  Widget build(BuildContext context) {
    final text = AppTheme.text(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const PaperIcon(PaperGlyph.warning, semanticLabel: '节点已不可见'),
            const SizedBox(width: AppSpace.iconText),
            Expanded(child: Text('所选节点已不可用', style: text.section)),
          ],
        ),
        const SizedBox(height: AppSpace.sm),
        AdminScrollableText(
          text: controller.selectionNotice ?? '该节点可能已被删除，或不在你可查看的范围内。请刷新后重新选择。',
          style: text.body,
        ),
        const SizedBox(height: AppSpace.sm),
        Align(
          alignment: Alignment.centerLeft,
          child: PaperButton(
            label: '刷新组织架构',
            variant: PaperButtonVariant.secondary,
            icon: PaperGlyph.refreshHint,
            onPressed: controller.isBusy ? null : controller.refresh,
          ),
        ),
      ],
    );
  }
}

/// 部门详情：负责人、部门成员、下属团队、部门删除规则与授权动作。
class _DepartmentDetail extends StatelessWidget {
  const _DepartmentDetail({
    required this.controller,
    required this.department,
    required this.policy,
    required this.onOpenPersonnel,
  });

  final AdminOrganizationController controller;
  final OrgDepartment department;
  final OrganizationPolicy policy;
  final Future<void> Function(String userId)? onOpenPersonnel;

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.colors(context);
    final text = AppTheme.text(context);
    final canManageMembers = policy.canManageDepartmentMembers(department);
    final actions = <Widget>[
      if (policy.canCreateTeamIn(department))
        PaperButton(
          key: OrganizationKeys.createTeam,
          label: '新建团队',
          icon: PaperGlyph.plus,
          onPressed: () =>
              unawaited(showCreateTeamDialog(context, controller, department)),
        ),
      if (canManageMembers)
        PaperButton(
          key: OrganizationKeys.addDepartmentMember,
          label: '添加部门成员',
          variant: PaperButtonVariant.secondary,
          icon: PaperGlyph.plus,
          onPressed: () => unawaited(
            showAddDepartmentMemberDialog(
              context,
              controller,
              department,
              preferredUserId: controller.focusUserId,
            ),
          ),
        ),
      if (policy.canEditDepartment(department))
        PaperButton(
          key: OrganizationKeys.editDepartment,
          label: '修改部门',
          variant: PaperButtonVariant.secondary,
          icon: PaperGlyph.edit,
          onPressed: () => unawaited(
            showUpdateDepartmentDialog(context, controller, department),
          ),
        ),
      if (policy.canDeleteDepartment)
        PaperButton(
          key: OrganizationKeys.deleteDepartment,
          label: '删除部门',
          variant: PaperButtonVariant.danger,
          icon: PaperGlyph.remove,
          onPressed: () => unawaited(
            showDeleteDepartmentDialog(context, controller, department),
          ),
        ),
    ];
    // 详情头部、资格说明与字段一起区内滚动，动作区固定在底部。
    // 这样在 1024×768、字号 1.3 等详情高度较小时，固定块本身不会超过卡片高度
    // 而溢出；关键动作始终可见，长内容滚动读到末尾。
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _DetailHeader(
                  icon: PaperGlyph.list,
                  title: department.name,
                  subtitle:
                      '部门 · 团队 ${department.teamCount} 个 · 成员 ${department.memberCount} 名',
                ),
                const SizedBox(height: AppSpace.sm),
                if (controller.selectionNotice != null) ...[
                  OrganizationNoticeBlock(
                    key: OrganizationKeys.selectionNotice,
                    lines: <String>[controller.selectionNotice!],
                    icon: PaperGlyph.info,
                    semanticLabel: '所选节点已切换',
                  ),
                  const SizedBox(height: AppSpace.sm),
                ],
                if (controller.initialContextNotice != null) ...[
                  OrganizationNoticeBlock(
                    key: OrganizationKeys.initialContextNotice,
                    lines: <String>[controller.initialContextNotice!],
                    icon: PaperGlyph.person,
                    tone: OrganizationNoticeTone.info,
                    semanticLabel: '从人员详情进入的上下文',
                  ),
                  const SizedBox(height: AppSpace.sm),
                ],
                const OrganizationHairline(),
                const SizedBox(height: AppSpace.sm),
                OrganizationFieldRow(
                  label: '部门负责人',
                  value: leaderLabel(department.leader),
                  icon: PaperGlyph.person,
                ),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final members = Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        OrganizationSectionTitle(
                          '部门成员（${department.memberCount}）',
                        ),
                        if (department.members.isEmpty)
                          Text(
                            '该部门暂无成员。',
                            style: text.dense.copyWith(color: colors.inkMuted),
                          )
                        else
                          for (final member in department.members)
                            OrganizationPersonRow(
                              key: OrganizationKeys.departmentMemberRow(
                                member.id,
                              ),
                              person: member,
                              trailing: _MemberActions(
                                userId: member.id,
                                canRemove: controller.canManageDepartmentMember(
                                  department,
                                  member,
                                ),
                                onOpenPersonnel: onOpenPersonnel,
                                onRemove: () => unawaited(
                                  showRemoveDepartmentMemberDialog(
                                    context,
                                    controller,
                                    department,
                                    member,
                                  ),
                                ),
                                removeKey:
                                    OrganizationKeys.removeDepartmentMember(
                                      member.id,
                                    ),
                                openKey: OrganizationKeys.openPersonnel(
                                  member.id,
                                ),
                              ),
                            ),
                        const SizedBox(height: AppSpace.sm),
                      ],
                    );
                    final teams = Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        OrganizationSectionTitle(
                          '下属团队（${department.teamCount}）',
                        ),
                        if (department.teams.isEmpty)
                          Text(
                            '该部门暂无团队。',
                            style: text.dense.copyWith(color: colors.inkMuted),
                          )
                        else
                          for (final team in department.teams)
                            _TeamLinkRow(controller: controller, team: team),
                      ],
                    );
                    if (constraints.maxWidth < 620) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[members, teams],
                      );
                    }
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Expanded(flex: 3, child: members),
                        const SizedBox(width: 24),
                        Expanded(flex: 2, child: teams),
                      ],
                    );
                  },
                ),
                const SizedBox(height: AppSpace.sm),
              ],
            ),
          ),
        ),
        Flexible(
          child: SingleChildScrollView(child: _ActionArea(actions: actions)),
        ),
      ],
    );
  }
}

/// 团队详情：归属部门（不可变更）、负责人、成员与授权动作。
class _TeamDetail extends StatelessWidget {
  const _TeamDetail({
    required this.controller,
    required this.department,
    required this.team,
    required this.policy,
    required this.onOpenPersonnel,
  });

  final AdminOrganizationController controller;
  final OrgDepartment department;
  final OrgTeam team;
  final OrganizationPolicy policy;
  final Future<void> Function(String userId)? onOpenPersonnel;

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.colors(context);
    final text = AppTheme.text(context);
    final canManageMembers = policy.canManageMembers(team);
    final canAssignLeader = policy.canAssignTeamLeader(team);
    final actions = <Widget>[
      // 团队长只有改名资格：独立入口，不把成员维护扩大成任命或团队编辑。
      if (policy.canRenameTeam(team) && !canAssignLeader)
        PaperButton(
          key: OrganizationKeys.editTeamName,
          label: '修改名称',
          variant: PaperButtonVariant.secondary,
          icon: PaperGlyph.edit,
          onPressed: () => unawaited(
            showRenameTeamDialog(context, controller, department, team),
          ),
        ),
      // 同上：打开对话框的动作不返回 Future，避免按钮停留在提交中（无限进度动画）。
      if (canAssignLeader)
        PaperButton(
          key: OrganizationKeys.editTeam,
          label: '修改团队',
          variant: PaperButtonVariant.secondary,
          icon: PaperGlyph.edit,
          onPressed: () => unawaited(
            showUpdateTeamDialog(context, controller, department, team),
          ),
        ),
      if (canAssignLeader)
        PaperButton(
          key: OrganizationKeys.deleteTeam,
          label: '删除团队',
          variant: PaperButtonVariant.danger,
          icon: PaperGlyph.remove,
          onPressed: () => unawaited(
            showDeleteTeamDialog(context, controller, department, team),
          ),
        ),
      if (canAssignLeader)
        PaperButton(
          key: OrganizationKeys.assignLeader,
          label: '任命负责人',
          icon: PaperGlyph.person,
          onPressed: () => unawaited(
            showAssignLeaderDialog(context, controller, department, team),
          ),
        ),
      if (canManageMembers)
        PaperButton(
          key: OrganizationKeys.addMember,
          label: '添加成员',
          variant: PaperButtonVariant.secondary,
          icon: PaperGlyph.plus,
          onPressed: () => unawaited(
            showAddMemberDialog(
              context,
              controller,
              team,
              preferredUserId: controller.focusUserId,
            ),
          ),
        ),
      if (policy.canManageDepartmentMembers(department))
        PaperButton(
          key: OrganizationKeys.maintainDepartmentMembers,
          label: '维护部门成员',
          variant: PaperButtonVariant.secondary,
          icon: PaperGlyph.list,
          onPressed: () =>
              controller.select(OrgSelection.department(department.id)),
        ),
    ];
    // 与部门详情相同：可滚动内容包含头部与资格说明，动作区固定底部。
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _DetailHeader(
                  icon: PaperGlyph.tasks,
                  title: team.name,
                  subtitle: '团队 · 归属部门：${department.name}',
                ),
                const SizedBox(height: AppSpace.sm),
                if (controller.selectionNotice != null) ...[
                  OrganizationNoticeBlock(
                    key: OrganizationKeys.selectionNotice,
                    lines: <String>[controller.selectionNotice!],
                    icon: PaperGlyph.info,
                    semanticLabel: '所选节点已切换',
                  ),
                  const SizedBox(height: AppSpace.sm),
                ],
                if (controller.initialContextNotice != null) ...[
                  OrganizationNoticeBlock(
                    key: OrganizationKeys.initialContextNotice,
                    lines: <String>[controller.initialContextNotice!],
                    icon: PaperGlyph.person,
                    tone: OrganizationNoticeTone.info,
                    semanticLabel: '从人员详情进入的上下文',
                  ),
                  const SizedBox(height: AppSpace.sm),
                ],
                const OrganizationHairline(),
                const SizedBox(height: AppSpace.sm),
                OrganizationFieldRow(
                  label: '归属部门',
                  value: '${department.name}（不可变更）',
                  icon: PaperGlyph.lock,
                ),
                const SizedBox(height: AppSpace.formRow),
                OrganizationFieldRow(
                  label: '团队负责人',
                  value: leaderLabel(team.leader),
                  icon: PaperGlyph.person,
                ),
                OrganizationSectionTitle('成员（${team.memberCount}）'),
                if (team.members.isEmpty)
                  Text(
                    '该团队暂无成员。',
                    style: text.dense.copyWith(color: colors.inkMuted),
                  )
                else
                  for (final member in team.members)
                    OrganizationPersonRow(
                      key: OrganizationKeys.memberRow(member.id),
                      person: member,
                      trailing: _MemberActions(
                        userId: member.id,
                        canRemove: canManageMembers,
                        onOpenPersonnel: onOpenPersonnel,
                        onRemove: () => unawaited(
                          showRemoveMemberDialog(
                            context,
                            controller,
                            team,
                            member,
                          ),
                        ),
                        removeKey: OrganizationKeys.removeMember(member.id),
                        openKey: OrganizationKeys.openPersonnel(member.id),
                      ),
                    ),
                const SizedBox(height: AppSpace.sm),
              ],
            ),
          ),
        ),
        Flexible(
          child: SingleChildScrollView(child: _ActionArea(actions: actions)),
        ),
      ],
    );
  }
}

/// 成员行的查看/移除动作：查看人员资料是只读动作，移除按当前资格提供。
class _MemberActions extends StatelessWidget {
  const _MemberActions({
    required this.userId,
    required this.canRemove,
    required this.onOpenPersonnel,
    required this.onRemove,
    required this.removeKey,
    required this.openKey,
  });

  final String userId;
  final bool canRemove;
  final Future<void> Function(String userId)? onOpenPersonnel;
  final VoidCallback onRemove;
  final Key removeKey;
  final Key openKey;

  @override
  Widget build(BuildContext context) {
    final open = onOpenPersonnel;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (open != null)
          PaperIconButton(
            key: openKey,
            glyph: PaperGlyph.person,
            semanticLabel: '查看该人员资料',
            tooltip: '查看资料',
            onPressed: () => unawaited(open(userId)),
          ),
        if (canRemove)
          PaperIconButton(
            key: removeKey,
            glyph: PaperGlyph.remove,
            semanticLabel: '移除该成员关系',
            tooltip: '移除',
            onPressed: onRemove,
          ),
      ],
    );
  }
}

class _DetailHeader extends StatelessWidget {
  const _DetailHeader({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final PaperGlyph icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.colors(context);
    final text = AppTheme.text(context);
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: colors.sky,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PaperIcon(icon, semanticLabel: subtitle),
          const SizedBox(width: AppSpace.iconText),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 节点名称是详情区标题：换行完整呈现，不截断、不额外套滚动区。
                Text(title, style: text.section),
                Text(
                  subtitle,
                  style: text.dense.copyWith(color: colors.inkMuted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TeamLinkRow extends StatelessWidget {
  const _TeamLinkRow({required this.controller, required this.team});

  final AdminOrganizationController controller;
  final OrgTeam team;

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.colors(context);
    final text = AppTheme.text(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.xs),
      child: PaperCard(
        key: OrganizationKeys.departmentTeamRow(team.id),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpace.sm,
          vertical: AppSpace.xs,
        ),
        onTap: () => controller.select(OrgSelection.team(team.id)),
        child: Row(
          children: [
            PaperIcon(
              PaperGlyph.tasks,
              size: AppIconSize.action,
              color: colors.inkMuted,
            ),
            const SizedBox(width: AppSpace.iconText),
            Expanded(
              child: OrganizationEllipsisText(
                '${team.name} · 负责人：${leaderLabel(team.leader)} · 成员 ${team.memberCount} 名',
                style: text.dense,
              ),
            ),
            PaperIcon(
              PaperGlyph.chevronRight,
              size: AppIconSize.action,
              color: colors.inkMuted,
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionArea extends StatelessWidget {
  const _ActionArea({required this.actions});

  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    if (actions.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AppSpace.sm),
        const OrganizationHairline(),
        Padding(
          padding: const EdgeInsets.only(top: AppSpace.sm),
          child: Wrap(
            spacing: AppSpace.sm,
            runSpacing: AppSpace.xs,
            children: actions,
          ),
        ),
      ],
    );
  }
}
