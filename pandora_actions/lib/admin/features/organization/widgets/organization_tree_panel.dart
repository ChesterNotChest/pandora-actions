import 'package:flutter/material.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import '../organization_controller.dart';
import '../organization_models.dart';
import 'organization_common.dart';

/// 组织树浏览面板（主从布局中的“主”）。
///
/// 呈现部门 → 团队 → 负责人/成员摘要；筛选只作用于已读取的可见节点，
/// 不伪造节点、不把维护范围当成查看范围。
class OrganizationTreePanel extends StatefulWidget {
  const OrganizationTreePanel({
    super.key,
    required this.controller,
    this.internallyScrollable = true,
  });

  final AdminOrganizationController controller;

  /// 固矮堆叠布局下由外层页面统一滚动：关闭树列表的独立滚动，
  /// 避免滚轮被内层列表吞掉、外层详情无法到达。
  final bool internallyScrollable;

  @override
  State<OrganizationTreePanel> createState() => _OrganizationTreePanelState();
}

class _OrganizationTreePanelState extends State<OrganizationTreePanel> {
  late final TextEditingController _filterController = TextEditingController(
    text: widget.controller.filter,
  );

  @override
  void dispose() {
    _filterController.dispose();
    super.dispose();
  }

  void _clearFilter() {
    _filterController.clear();
    widget.controller.clearFilter();
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final colors = AppTheme.colors(context);
    final text = AppTheme.text(context);

    final Widget header = Row(
      children: [
        PaperIcon(PaperGlyph.list, semanticLabel: '组织树', color: colors.ink),
        const SizedBox(width: AppSpace.iconText),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('组织节点', style: text.nav),
              OrganizationEllipsisText(
                '共 ${controller.visibleDepartments.length} 个部门 / '
                '${controller.visibleTeamCount} 个团队',
                style: text.dense.copyWith(color: colors.inkMuted),
              ),
            ],
          ),
        ),
        PaperIconButton(
          key: OrganizationKeys.refresh,
          glyph: PaperGlyph.refreshHint,
          semanticLabel: '刷新组织架构',
          tooltip: '刷新',
          enabled: !controller.isBusy,
          onPressed: controller.isBusy ? null : controller.refresh,
        ),
      ],
    );

    final Widget filter = Row(
      children: [
        Expanded(
          child: PaperTextField(
            key: OrganizationKeys.filterField,
            label: '筛选部门或团队名称',
            hintText: '输入名称筛选',
            controller: _filterController,
            onChanged: controller.setFilter,
          ),
        ),
        if (controller.isFiltered) ...[
          const SizedBox(width: AppSpace.xs),
          PaperIconButton(
            key: OrganizationKeys.clearFilter,
            glyph: PaperGlyph.close,
            semanticLabel: '清除筛选',
            tooltip: '清除筛选',
            onPressed: _clearFilter,
          ),
        ],
      ],
    );

    final List<Widget> notices = <Widget>[
      if (controller.isFiltered) ...[
        const SizedBox(height: AppSpace.xs),
        OrganizationEllipsisText(
          '筛选「${controller.filter.trim()}」：匹配 '
          '${controller.visibleDepartments.length} 个部门 / '
          '${controller.visibleTeamCount} 个团队',
          style: text.dense.copyWith(color: colors.inkMuted),
        ),
      ],
      if (controller.isPartial) ...[
        const SizedBox(height: AppSpace.xs),
        OrganizationNoticeBlock(
          key: OrganizationKeys.partialNotice,
          lines: <String>[controller.partialReason ?? '部分组织信息未能加载。'],
          icon: PaperGlyph.warning,
          tone: OrganizationNoticeTone.warning,
          semanticLabel: '部分数据提示',
        ),
      ],
    ];

    return PaperCard(
      color: colors.lilac,
      key: OrganizationKeys.tree,
      padding: const EdgeInsets.all(AppSpace.sm),
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          // 堆叠布局下组织树占满工作区宽（≥600）。把标题与筛选放到同一行，
          // 可把 1.3 字号下原本约 148 高的固定头部压到约 80，给树列表留出
          // 至少两行节点；并排布局的 340 窄栏仍保持标题、筛选上下排列。
          // 文字放大到 1.3 以上时仍上下排列：300 宽的筛选栏在 2 倍字号下
          // 会让输入提示折成多行，反而比纵向排列更高。
          final double textScale = MediaQuery.textScalerOf(context).scale(1);
          final bool horizontalHeader =
              constraints.maxWidth >= 600 && textScale <= 1.3;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (horizontalHeader)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: header),
                    const SizedBox(width: AppSpace.md),
                    SizedBox(width: 300, child: filter),
                  ],
                )
              else ...[
                header,
                const SizedBox(height: AppSpace.xs),
                filter,
              ],
              ...notices,
              const SizedBox(height: AppSpace.xs),
              if (widget.internallyScrollable)
                Expanded(child: _buildTreeList(context, controller))
              else
                _buildTreeList(context, controller),
            ],
          );
        },
      ),
    );
  }

  Widget _buildTreeList(
    BuildContext context,
    AdminOrganizationController controller,
  ) {
    if (controller.isFiltered && !controller.hasFilterMatches) {
      final Widget empty = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OrganizationNoticeBlock(
            lines: <String>['没有匹配「${controller.filter.trim()}」的部门或团队。'],
            icon: PaperGlyph.info,
            tone: OrganizationNoticeTone.info,
            semanticLabel: '筛选无结果',
          ),
          const SizedBox(height: AppSpace.sm),
          PaperButton(
            label: '清除筛选',
            variant: PaperButtonVariant.secondary,
            icon: PaperGlyph.close,
            onPressed: _clearFilter,
          ),
        ],
      );
      return widget.internallyScrollable
          ? SingleChildScrollView(child: empty)
          : empty;
    }
    final nodes = <Widget>[];
    for (final department in controller.visibleDepartments) {
      nodes.add(
        _DepartmentTreeTile(controller: controller, department: department),
      );
      if (!controller.isDepartmentExpanded(department.id)) continue;
      nodes.add(
        _OrganizationInfoRow(
          depth: 1,
          icon: PaperGlyph.person,
          text: '部门负责人：${leaderLabel(department.leader)}',
        ),
      );
      if (department.teams.isEmpty) {
        nodes.add(
          const _OrganizationInfoRow(
            depth: 1,
            icon: PaperGlyph.info,
            text: '该部门暂无团队。',
          ),
        );
      }
      for (final team in department.teams) {
        nodes.add(_TeamTreeTile(controller: controller, team: team));
        if (!controller.isTeamExpanded(team.id)) continue;
        nodes.add(
          _OrganizationInfoRow(
            depth: 2,
            icon: PaperGlyph.person,
            text: '团队负责人：${leaderLabel(team.leader)}',
          ),
        );
        nodes.add(
          _OrganizationInfoRow(
            depth: 2,
            icon: PaperGlyph.person,
            text: memberSummary(team),
          ),
        );
      }
    }
    if (!widget.internallyScrollable) {
      // 不创建内层 Scrollable：外层页面接管滚轮，详情区才能被滚到。
      return Column(
        key: OrganizationKeys.treeList,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: nodes,
      );
    }
    return ListView.builder(
      key: OrganizationKeys.treeList,
      padding: EdgeInsets.zero,
      itemCount: nodes.length,
      itemBuilder: (context, index) => nodes[index],
    );
  }
}

class _DepartmentTreeTile extends StatelessWidget {
  const _DepartmentTreeTile({
    required this.controller,
    required this.department,
  });

  final AdminOrganizationController controller;
  final OrgDepartment department;

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.colors(context);
    final text = AppTheme.text(context);
    final selected =
        controller.selection == OrgSelection.department(department.id);
    final expanded = controller.isDepartmentExpanded(department.id);
    final String countLabel =
        '团队 ${department.teamCount} · 成员 ${department.memberCount}';
    return Semantics(
      selected: selected,
      button: true,
      child: Padding(
        padding: const EdgeInsets.only(bottom: AppSpace.xxs),
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final double textScale = MediaQuery.textScalerOf(context).scale(1);
            final double effectiveWidth =
                constraints.maxWidth / (textScale > 1 ? textScale : 1);
            // 窄树的计数移到名称下方，避免固定宽度的「团队…成员…」把姓名
            // 挤成省略号；1600×900 的并排树仍保持单行计数。
            final bool compact = effectiveWidth < 420;
            return PaperCard(
              key: OrganizationKeys.departmentNode(department.id),
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpace.xs,
                vertical: AppSpace.xxs,
              ),
              color: selected ? colors.sky : colors.surface,
              emphasized: false,
              onTap: () =>
                  controller.select(OrgSelection.department(department.id)),
              child: Row(
                children: [
                  PaperIconButton(
                    key: OrganizationKeys.departmentToggle(department.id),
                    glyph: expanded
                        ? PaperGlyph.chevronDown
                        : PaperGlyph.chevronRight,
                    semanticLabel: expanded
                        ? '收起部门「${department.name}」'
                        : '展开部门「${department.name}」',
                    tooltip: expanded ? '收起' : '展开',
                    onPressed: () => controller.toggleDepartment(department.id),
                  ),
                  PaperIcon(
                    PaperGlyph.list,
                    size: AppIconSize.action,
                    color: colors.inkMuted,
                    semanticLabel: '部门',
                  ),
                  const SizedBox(width: AppSpace.iconText),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        OrganizationEllipsisText(
                          department.name,
                          style: text.nav,
                        ),
                        OrganizationEllipsisText(
                          '负责人：${leaderLabel(department.leader)}',
                          style: text.dense.copyWith(color: colors.inkMuted),
                        ),
                        if (compact)
                          Text(
                            countLabel,
                            style: text.dense.copyWith(color: colors.inkMuted),
                          ),
                      ],
                    ),
                  ),
                  if (!compact) ...[
                    const SizedBox(width: AppSpace.xs),
                    Text(
                      countLabel,
                      style: text.dense.copyWith(color: colors.inkMuted),
                    ),
                  ],
                  if (selected) ...[
                    const SizedBox(width: AppSpace.xxs),
                    const PaperIcon(
                      PaperGlyph.check,
                      semanticLabel: '当前选中的部门',
                      size: AppIconSize.action,
                    ),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _TeamTreeTile extends StatelessWidget {
  const _TeamTreeTile({required this.controller, required this.team});

  final AdminOrganizationController controller;
  final OrgTeam team;

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.colors(context);
    final text = AppTheme.text(context);
    final selected = controller.selection == OrgSelection.team(team.id);
    final expanded = controller.isTeamExpanded(team.id);
    return Semantics(
      selected: selected,
      button: true,
      child: Padding(
        padding: EdgeInsets.only(left: AppSpace.md, bottom: AppSpace.xxs),
        child: PaperCard(
          key: OrganizationKeys.teamNode(team.id),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpace.xs,
            vertical: AppSpace.xxs,
          ),
          color: selected ? colors.sky : colors.surface,
          emphasized: false,
          onTap: () => controller.select(OrgSelection.team(team.id)),
          child: Row(
            children: [
              PaperIconButton(
                key: OrganizationKeys.teamToggle(team.id),
                glyph: expanded
                    ? PaperGlyph.chevronDown
                    : PaperGlyph.chevronRight,
                semanticLabel: expanded
                    ? '收起团队「${team.name}」的负责人与成员'
                    : '展开团队「${team.name}」的负责人与成员',
                tooltip: expanded ? '收起' : '展开',
                onPressed: () => controller.toggleTeam(team.id),
              ),
              PaperIcon(
                PaperGlyph.tasks,
                size: AppIconSize.action,
                color: colors.inkMuted,
                semanticLabel: '团队',
              ),
              const SizedBox(width: AppSpace.iconText),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    OrganizationEllipsisText(team.name, style: text.nav),
                    OrganizationEllipsisText(
                      '负责人：${leaderLabel(team.leader)} · 成员 ${team.memberCount} 名',
                      style: text.dense.copyWith(color: colors.inkMuted),
                    ),
                  ],
                ),
              ),
              if (selected) ...[
                const SizedBox(width: AppSpace.xxs),
                const PaperIcon(
                  PaperGlyph.check,
                  semanticLabel: '当前选中的团队',
                  size: AppIconSize.action,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _OrganizationInfoRow extends StatelessWidget {
  const _OrganizationInfoRow({
    required this.depth,
    required this.icon,
    required this.text,
  });

  final int depth;
  final PaperGlyph icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.colors(context);
    final styles = AppTheme.text(context);
    return Padding(
      padding: EdgeInsets.only(
        left: AppSpace.md * depth + AppSpace.sm,
        right: AppSpace.xs,
        bottom: AppSpace.xxs,
      ),
      child: Row(
        children: [
          PaperIcon(icon, size: AppIconSize.action, color: colors.inkMuted),
          const SizedBox(width: AppSpace.iconText),
          Expanded(
            child: OrganizationEllipsisText(
              text,
              style: styles.dense.copyWith(color: colors.inkMuted),
            ),
          ),
        ],
      ),
    );
  }
}
