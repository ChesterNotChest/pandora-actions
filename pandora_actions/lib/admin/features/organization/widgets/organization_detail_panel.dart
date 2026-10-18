import 'dart:async';

import 'package:flutter/material.dart';
import 'package:pandora_actions/admin/shell/admin_long_text.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import '../organization_controller.dart';
import '../organization_messages.dart';
import '../organization_models.dart';
import '../organization_policy.dart';
import 'organization_common.dart';
import 'organization_dialogs.dart';

/// 所选节点的详情与当前操作（主从布局中的“从”）。
///
/// 一个连贯的承载区：节点上下文 → 当前身份的资格说明 → 详情与成员 → 授权动作。
/// 不把同一组团队关系再铺成第二个列表栏或额外的任命窄栏。
class OrganizationDetailPanel extends StatelessWidget {
  const OrganizationDetailPanel({super.key, required this.controller});

  final AdminOrganizationController controller;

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
        message: '读取组织架构后，这里显示所选节点的详情与维护动作。',
      );
    } else if (selection == null) {
      child = _MessageDetail(
        icon: PaperGlyph.list,
        title: '尚未选择组织节点',
        message: '请在上方组织树中选择部门或团队。\n${policy.scopeSummary}',
      );
    } else if (selection.kind == OrgNodeKind.department) {
      final department = snapshot.departmentOf(selection.id);
      child = department == null
          ? _MissingNodeDetail(controller: controller)
          : _DepartmentDetail(
              controller: controller,
              department: department,
              policy: policy,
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
            Expanded(child: Text('所选节点已不在当前读取结果中', style: text.section)),
          ],
        ),
        const SizedBox(height: AppSpace.sm),
        AdminScrollableText(
          text:
              controller.selectionNotice ??
              '该节点可能已被逻辑删除或超出当前查看范围，请重新读取组织架构后重新选择。',
          style: text.body,
        ),
        const SizedBox(height: AppSpace.sm),
        Align(
          alignment: Alignment.centerLeft,
          child: PaperButton(
            label: '重新读取组织架构',
            variant: PaperButtonVariant.secondary,
            icon: PaperGlyph.refreshHint,
            onPressed: controller.isBusy ? null : controller.refresh,
          ),
        ),
      ],
    );
  }
}

/// 部门详情：负责人、下属团队、部门删除规则与授权动作。
class _DepartmentDetail extends StatelessWidget {
  const _DepartmentDetail({
    required this.controller,
    required this.department,
    required this.policy,
  });

  final AdminOrganizationController controller;
  final OrgDepartment department;
  final OrganizationPolicy policy;

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.colors(context);
    final text = AppTheme.text(context);
    final rule = DepartmentDeletionRule(
      departmentName: department.name,
      teamCount: department.teamCount,
      teamNames: department.teams
          .map((team) => team.name)
          .toList(growable: false),
    );
    final actions = <Widget>[
      // 打开对话框的动作**不返回** showDialog 的 Future：PaperButton 在 onPressed
      // 返回 Future 期间会进入提交中并显示进度动画，而该 Future 要到对话框关闭才完成，
      // 会让按钮在对话框打开期间一直转圈（进度动画永不结束）。
      if (policy.canCreateTeamIn(department))
        PaperButton(
          key: OrganizationKeys.createTeam,
          label: '新建团队',
          icon: PaperGlyph.plus,
          onPressed: () =>
              unawaited(showCreateTeamDialog(context, controller, department)),
        ),
      if (policy.canManageDepartmentRecords)
        PaperButton(
          key: OrganizationKeys.editDepartment,
          label: '修改部门',
          variant: PaperButtonVariant.secondary,
          icon: PaperGlyph.edit,
          onPressed: () => unawaited(
            showUpdateDepartmentDialog(context, controller, department),
          ),
        ),
      if (policy.canManageDepartmentRecords)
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
                  subtitle: '部门 · 团队 ${department.teamCount} 个',
                ),
                const SizedBox(height: AppSpace.sm),
                OrganizationNoticeBlock(
                  key: OrganizationKeys.scopeNote,
                  lines: <String>[
                    policy.scopeSummary,
                    policy.maintenanceHintForDepartment(department),
                    if (controller.selectionNotice != null)
                      controller.selectionNotice!,
                  ],
                  icon: PaperGlyph.info,
                  semanticLabel: '当前身份的维护范围',
                ),
                const SizedBox(height: AppSpace.sm),
                const OrganizationHairline(),
                const SizedBox(height: AppSpace.sm),
                OrganizationFieldRow(
                  label: '部门负责人',
                  value: leaderLabel(department.leader),
                  icon: PaperGlyph.person,
                ),
                OrganizationSectionTitle('下属团队（${department.teamCount}）'),
                if (department.teams.isEmpty)
                  Text(
                    '该部门暂无团队。',
                    style: text.dense.copyWith(color: colors.inkMuted),
                  )
                else
                  for (final team in department.teams)
                    _TeamLinkRow(controller: controller, team: team),
                const SizedBox(height: AppSpace.sm),
                const OrganizationSectionTitle('部门删除规则（逻辑删除）'),
                AdminScrollableText(
                  text: rule.lines.join('\n'),
                  key: OrganizationKeys.logicDeleteRule,
                  style: text.body,
                ),
                const SizedBox(height: AppSpace.sm),
                const OrganizationSectionTitle('维护范围说明'),
                AdminScrollableText(
                  text:
                      '用户—部门关系（含普通成员）不在本页维护：本页维护团队、团队负责人与团队成员关系；'
                      '${OrganizationPolicy.scopeSeparationNote}',
                  style: text.dense.copyWith(color: colors.inkMuted),
                ),
                const SizedBox(height: AppSpace.sm),
              ],
            ),
          ),
        ),
        _ActionArea(actions: actions, emptyNote: '当前身份没有该部门的维护入口，仅按查看权限浏览。'),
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
  });

  final AdminOrganizationController controller;
  final OrgDepartment department;
  final OrgTeam team;
  final OrganizationPolicy policy;

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.colors(context);
    final text = AppTheme.text(context);
    final canManageMembers = policy.canManageMembers(team);
    final actions = <Widget>[
      // 同上：打开对话框的动作不返回 Future，避免按钮停留在提交中（无限进度动画）。
      if (policy.canAssignTeamLeader(team))
        PaperButton(
          key: OrganizationKeys.editTeam,
          label: '修改团队',
          variant: PaperButtonVariant.secondary,
          icon: PaperGlyph.edit,
          onPressed: () => unawaited(
            showUpdateTeamDialog(context, controller, department, team),
          ),
        ),
      if (policy.canAssignTeamLeader(team))
        PaperButton(
          key: OrganizationKeys.deleteTeam,
          label: '删除团队',
          variant: PaperButtonVariant.danger,
          icon: PaperGlyph.remove,
          onPressed: () => unawaited(
            showDeleteTeamDialog(context, controller, department, team),
          ),
        ),
      if (policy.canAssignTeamLeader(team))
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
          onPressed: () =>
              unawaited(showAddMemberDialog(context, controller, team)),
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
                OrganizationNoticeBlock(
                  key: OrganizationKeys.scopeNote,
                  lines: <String>[
                    policy.scopeSummary,
                    policy.maintenanceHintForTeam(team),
                    if (controller.selectionNotice != null)
                      controller.selectionNotice!,
                  ],
                  icon: PaperGlyph.info,
                  semanticLabel: '当前身份的维护范围',
                ),
                const SizedBox(height: AppSpace.sm),
                const OrganizationHairline(),
                const SizedBox(height: AppSpace.sm),
                OrganizationFieldRow(
                  label: '归属部门',
                  value: '${department.name}（不可变更）',
                  icon: PaperGlyph.lock,
                ),
                AdminScrollableText(
                  text:
                      '团队归属部门由显式关联决定：本页不提供改属入口，任何角色都不能改属，'
                      '服务端同样以 FORBIDDEN 拒绝改属请求。',
                  style: text.dense.copyWith(color: colors.inkMuted),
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
                      trailing: canManageMembers
                          ? PaperIconButton(
                              key: OrganizationKeys.removeMember(member.id),
                              glyph: PaperGlyph.remove,
                              semanticLabel:
                                  '将「${member.name}」移出团队「${team.name}」',
                              tooltip: '移除成员',
                              onPressed: () => unawaited(
                                showRemoveMemberDialog(
                                  context,
                                  controller,
                                  team,
                                  member,
                                ),
                              ),
                            )
                          : null,
                    ),
                const SizedBox(height: AppSpace.sm),
                AdminScrollableText(
                  text:
                      '负责人与成员的用户—部门关系必须包含团队所属部门；不满足时服务端返回 '
                      'VALIDATION_FAILED，本页不自动补建部门关系。',
                  style: text.dense.copyWith(color: colors.inkMuted),
                ),
                const SizedBox(height: AppSpace.sm),
              ],
            ),
          ),
        ),
        _ActionArea(actions: actions, emptyNote: '当前身份没有该团队的维护入口，仅按查看权限浏览。'),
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
    return Row(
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
  const _ActionArea({required this.actions, required this.emptyNote});

  final List<Widget> actions;
  final String emptyNote;

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.colors(context);
    final text = AppTheme.text(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AppSpace.sm),
        const OrganizationHairline(),
        if (actions.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.xs),
            child: Text(
              emptyNote,
              style: text.dense.copyWith(color: colors.inkMuted),
            ),
          )
        else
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
