import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:pandora_actions/admin/shell/admin_long_text.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import '../organization_models.dart';

/// 组织架构页测试与集成断言使用的稳定标识。
///
/// 页面与测试都只引用这些常量，不依赖文案或控件内部结构。
class OrganizationKeys {
  const OrganizationKeys._();

  static const Key workspace = Key('org.workspace');
  static const Key scopeBar = Key('org.scopeBar');
  static const Key returnToOrigin = Key('org.action.return');
  static const Key tree = Key('org.tree');
  static const Key treeList = Key('org.tree.list');
  static const Key detail = Key('org.detail');
  static const Key selectionNotice = Key('org.selectionNotice');
  static const Key filterField = Key('org.filter');
  static const Key clearFilter = Key('org.filter.clear');
  static const Key refresh = Key('org.refresh');
  static const Key actionFeedback = Key('org.feedback');
  static const Key refreshFailure = Key('org.refreshFailure');
  static const Key partialNotice = Key('org.partial');
  static const Key emptyCreateDepartment = Key('org.empty.createDepartment');

  static const Key dialog = Key('org.dialog');
  static const Key dialogSubmit = Key('org.dialog.submit');
  static const Key dialogCancel = Key('org.dialog.cancel');
  static const Key dialogError = Key('org.dialog.error');
  static const Key dialogRecovery = Key('org.dialog.recovery');
  static const Key joinDepartment = Key('org.recovery.joinDepartment');
  static const Key joinDepartmentDialog = Key('org.recovery.dialog');
  static const Key joinDepartmentConfirm = Key('org.recovery.confirm');
  static const Key joinDepartmentCancel = Key('org.recovery.cancel');
  static const Key joinDepartmentError = Key('org.recovery.error');

  static const Key createDepartment = Key('org.action.createDepartment');
  static const Key editDepartment = Key('org.action.editDepartment');
  static const Key deleteDepartment = Key('org.action.deleteDepartment');
  static const Key createTeam = Key('org.action.createTeam');
  static const Key editTeam = Key('org.action.editTeam');
  static const Key editTeamName = Key('org.action.editTeamName');
  static const Key deleteTeam = Key('org.action.deleteTeam');
  static const Key assignLeader = Key('org.action.assignLeader');
  static const Key addMember = Key('org.action.addMember');
  static const Key addDepartmentMember = Key('org.action.addDepartmentMember');
  static const Key maintainDepartmentMembers = Key(
    'org.action.maintainDepartmentMembers',
  );
  static const Key initialContextNotice = Key('org.initialContextNotice');
  static const Key departmentMemberSection = Key('org.departmentMemberSection');

  static Key departmentNode(String id) => Key('org.node.department.$id');
  static Key departmentToggle(String id) =>
      Key('org.node.department.toggle.$id');
  static Key teamNode(String id) => Key('org.node.team.$id');
  static Key teamToggle(String id) => Key('org.node.team.toggle.$id');
  static Key memberRow(String userId) => Key('org.member.$userId');
  static Key departmentMemberRow(String userId) =>
      Key('org.departmentMember.$userId');
  static Key removeMember(String userId) =>
      Key('org.action.removeMember.$userId');
  static Key removeDepartmentMember(String userId) =>
      Key('org.action.removeDepartmentMember.$userId');
  static Key identityFilter(String fieldId) =>
      Key('org.filter.identity.$fieldId');
  static Key openPersonnel(String userId) =>
      Key('org.action.openPersonnel.$userId');
  static Key formField(String fieldId) => Key('org.field.$fieldId');

  /// 部门详情里用于切换到某个团队的行。
  static Key departmentTeamRow(String teamId) =>
      Key('org.department.team.$teamId');
}

/// 负责人文案：未任命时如实写明，不用占位人名或空值。
String leaderLabel(OrgPerson? leader) =>
    leader == null ? '尚未任命负责人' : leader.displayLabel;

/// 成员摘要：人数与姓名（单行省略，完整名单在团队详情里不截断呈现）。
String memberSummary(OrgTeam team) {
  if (team.members.isEmpty) return '成员：暂无';
  final names = team.members.map((member) => member.name).join('、');
  return '成员 ${team.memberCount} 名：$names';
}

/// 提示条语义色调：颜色不是唯一区分手段，每条都必须带图标与文字。
enum OrganizationNoticeTone { info, warning, success, danger }

/// 组织架构页的公共小块：均由 `core/ui` 与 `core/theme` 的共享角色组合而成，
/// 不自建第二套颜色、字号或圆角。
class OrganizationHairline extends StatelessWidget {
  const OrganizationHairline({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: AppStroke.hair,
      color: AppTheme.colors(context).hairline,
    );
  }
}

/// 管理端单行只读文本：保持列布局，放不下时显示省略号；**鼠标悬停或键盘焦点
/// 到达**时在工作区内给出同一份完整原文的阅读浮层。
///
/// 直接复用 `frontend--admin-shell` 的 [AdminOverflowText]（其契约 §5），
/// 不套用员工端的自动滚动与触摸拖动，也不自建只靠悬停提示的第二套实现。
class OrganizationEllipsisText extends StatelessWidget {
  const OrganizationEllipsisText(
    this.text, {
    super.key,
    this.style,
    this.semanticsLabel,
    this.focusNode,
  });

  final String text;
  final TextStyle? style;
  final String? semanticsLabel;

  /// 可注入焦点节点（测试与需要接管焦点顺序的场景）。
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    return AdminOverflowText(
      text: text,
      style: style,
      semanticsLabel: semanticsLabel,
      focusNode: focusNode,
    );
  }
}

/// 多行说明块：图标 + 有序文字，背景取共享色板角色。
class OrganizationNoticeBlock extends StatelessWidget {
  const OrganizationNoticeBlock({
    super.key,
    required this.lines,
    this.icon = PaperGlyph.info,
    this.tone = OrganizationNoticeTone.info,
    this.semanticLabel,
    this.trailing,
    this.compact = false,
  });

  final bool compact;
  final List<String> lines;
  final PaperGlyph icon;
  final OrganizationNoticeTone tone;
  final String? semanticLabel;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.colors(context);
    final text = AppTheme.text(context);
    final (Color background, Color border, Color foreground) = switch (tone) {
      OrganizationNoticeTone.info => (colors.sky, colors.hairline, colors.ink),
      OrganizationNoticeTone.warning => (colors.butter, colors.ink, colors.ink),
      OrganizationNoticeTone.success => (
        colors.mint,
        colors.hairline,
        colors.ink,
      ),
      OrganizationNoticeTone.danger => (
        colors.coral,
        colors.danger,
        colors.danger,
      ),
    };
    return Container(
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppRadius.field),
        border: Border.all(color: border, width: AppStroke.hair),
      ),
      padding: compact
          ? const EdgeInsets.symmetric(
              horizontal: AppSpace.sm,
              vertical: AppSpace.xxs,
            )
          : const EdgeInsets.all(AppSpace.sm),
      child: Row(
        crossAxisAlignment: compact
            ? CrossAxisAlignment.center
            : CrossAxisAlignment.start,
        children: [
          PaperIcon(
            icon,
            size: AppIconSize.action,
            color: foreground,
            semanticLabel: semanticLabel,
          ),
          const SizedBox(width: AppSpace.iconText),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final line in lines)
                  Padding(
                    padding: EdgeInsets.only(
                      bottom: compact ? 0 : AppSpace.xxs,
                    ),
                    child: Text(
                      line,
                      style: text.dense.copyWith(color: foreground),
                    ),
                  ),
              ],
            ),
          ),
          if (trailing != null) ?trailing,
        ],
      ),
    );
  }
}

/// 只读字段行：标签 + 值（多行段落用 shell 的只读阅读组件，完整可读不截断）。
class OrganizationFieldRow extends StatelessWidget {
  const OrganizationFieldRow({
    super.key,
    required this.label,
    required this.value,
    this.icon,
    this.trailing,
    this.valueKey,
  });

  static const double labelWidth = AppSpace.xl * 3;

  final String label;
  final String value;
  final PaperGlyph? icon;
  final Widget? trailing;
  final Key? valueKey;

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.colors(context);
    final text = AppTheme.text(context);
    // 标签列随系统字号放宽，但设上限：2 倍字号下四个中文字仍完整，
    // 同时给右侧值留出阅读宽度，不把长值压成单字竖排。
    final double scaledLabelWidth = math.min(
      labelWidth * 1.67,
      labelWidth * MediaQuery.textScalerOf(context).scale(1),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.formRow),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: scaledLabelWidth,
            child: Text(
              label,
              style: text.dense.copyWith(color: colors.inkMuted),
            ),
          ),
          if (icon != null) ...[
            PaperIcon(icon!, size: AppIconSize.action, color: colors.inkMuted),
            const SizedBox(width: AppSpace.iconText),
          ],
          Expanded(
            child: AdminScrollableText(
              text: value,
              key: valueKey,
              style: text.body,
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: AppSpace.xs),
            trailing!,
          ],
        ],
      ),
    );
  }
}

/// 区块标题（20 / 600）。
class OrganizationSectionTitle extends StatelessWidget {
  const OrganizationSectionTitle(this.title, {super.key, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final text = AppTheme.text(context);
    return Padding(
      padding: const EdgeInsets.only(top: AppSpace.sm, bottom: AppSpace.xs),
      child: Row(
        children: [
          Expanded(child: Text(title, style: text.section)),
          if (trailing != null) ?trailing,
        ],
      ),
    );
  }
}

/// 人员只读行：姓名（职位）+ 可选动作。
class OrganizationPersonRow extends StatelessWidget {
  const OrganizationPersonRow({
    super.key,
    required this.person,
    this.roleLabel,
    this.trailing,
  });

  final OrgPerson person;
  final String? roleLabel;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.colors(context);
    final text = AppTheme.text(context);
    final label = roleLabel == null
        ? person.displayLabel
        : '$roleLabel：${person.displayLabel}';
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.xs),
      child: Row(
        children: [
          PaperIcon(
            PaperGlyph.person,
            size: AppIconSize.action,
            color: colors.inkMuted,
          ),
          const SizedBox(width: AppSpace.iconText),
          Expanded(child: OrganizationEllipsisText(label, style: text.body)),
          if (trailing != null) ?trailing,
        ],
      ),
    );
  }
}
