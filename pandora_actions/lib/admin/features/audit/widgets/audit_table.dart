import 'package:flutter/material.dart';
import 'package:pandora_actions/core/ui/editorial_icon.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/time/business_time.dart';
import '../../../../core/ui/paper_ui.dart';
import '../audit_models.dart';
import '../audit_texts.dart';
import 'audit_detail_panel.dart';

/// 列表与只读详情共用当前查询结果。空间不足时保留原表的滚动位置。
class AuditTable extends StatefulWidget {
  const AuditTable({
    super.key,
    required this.items,
    required this.businessTime,
    required this.rowHeight,
  });

  final List<AuditEntry> items;
  final BusinessTime businessTime;
  final double rowHeight;

  @override
  State<AuditTable> createState() => _AuditTableState();
}

class _AuditTableState extends State<AuditTable> {
  String? _selectedId;

  @override
  void didUpdateWidget(covariant AuditTable oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 翻页和应用筛选会替换结果集，即使新结果也含原记录仍需取消选择。
    if (!identical(oldWidget.items, widget.items)) {
      _selectedId = null;
    }
  }

  void _toggle(String id) {
    setState(() => _selectedId = _selectedId == id ? null : id);
  }

  @override
  Widget build(BuildContext context) {
    final scale = _textScaleOf(context);
    final entry = widget.items
        .where((item) => item.id == _selectedId)
        .firstOrNull;
    final colors = AppTheme.colors(context);
    return LayoutBuilder(
      builder: (context, space) {
        final split = entry != null && space.maxWidth >= 1200 * scale;
        final onlyDetail = entry != null && !split;
        final paneWidth = split ? space.maxWidth * .31 : space.maxWidth;
        final available = split
            ? space.maxWidth - paneWidth - 1
            : space.maxWidth;
        final tableWidth = available.clamp(
          (split ? 845 : 982) * scale,
          double.infinity,
        );
        return Stack(
          children: [
            Positioned.fill(
              right: space.maxWidth - available,
              child: Offstage(
                offstage: onlyDetail,
                child: ExcludeFocus(
                  excluding: onlyDetail,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: SizedBox(
                      width: tableWidth,
                      child: _wideTable(context, scale, compact: split),
                    ),
                  ),
                ),
              ),
            ),
            if (split)
              Positioned(
                top: 0,
                bottom: 0,
                right: paneWidth,
                width: 1,
                child: ColoredBox(color: colors.hairline),
              ),
            if (entry != null)
              Positioned(
                top: 0,
                bottom: 0,
                right: 0,
                width: paneWidth,
                child: Column(
                  children: [
                    Row(
                      children: [
                        const SizedBox(width: AppSpace.md),
                        if (colors.isAdminLight) ...[
                          EditorialIcon(
                            EditorialGlyph.document,
                            color: colors.blueIcon,
                            size: 18,
                          ),
                          const SizedBox(width: AppSpace.xs),
                        ],
                        Expanded(
                          child: Text(
                            '操作详情',
                            style: AppTheme.text(context).body
                                .copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                        PaperIconButton(
                          glyph: PaperGlyph.close,
                          semanticLabel: '关闭详情',
                          tooltip: '关闭详情',
                          size: 18,
                          onPressed: () => _toggle(entry.id),
                        ),
                      ],
                    ),
                    Divider(height: 1, color: colors.hairline),
                    Expanded(
                      child: SingleChildScrollView(
                        key: ValueKey('audit-detail-scroll-${entry.id}'),
                        primary: false,
                        child: AuditDetailPanel(
                          entry: entry,
                          businessTime: widget.businessTime,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }

  static double _textScaleOf(BuildContext context) {
    final TextScaler scaler = MediaQuery.textScalerOf(context);
    return (scaler.scale(AppDims.denseSize) / AppDims.denseSize).clamp(
      1.0,
      2.0,
    );
  }

  Widget _wideTable(
    BuildContext context,
    double textScale, {
    required bool compact,
  }) {
    final AppColors colors = AppTheme.colors(context);
    final ({
      double time,
      double actor,
      double action,
      double result,
      double detail,
    })
    columns = (
      time: (compact ? 158 : _timeWidth) * textScale,
      actor: (compact ? 145 : _actorWidth) * textScale,
      action: (compact ? 140 : _actionWidth) * textScale,
      result: (compact ? 76 : _resultWidth) * textScale,
      detail: (compact ? 60 : _detailWidth) * textScale,
    );
    return PaperCard(
      hairline: false,
      padding: EdgeInsets.zero,
      clip: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Container(
            height: 44 * textScale,
            color: colors.surface,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpace.md,
              vertical: AppSpace.sm,
            ),
            child: Row(
              children: <Widget>[
                SizedBox(
                  width: columns.time,
                  child: const _HeaderText(AuditTexts.timeColumn),
                ),
                SizedBox(
                  width: columns.actor,
                  child: const _HeaderText(AuditTexts.actorColumn),
                ),
                SizedBox(
                  width: columns.action,
                  child: const _HeaderText(AuditTexts.actionColumn),
                ),
                SizedBox(
                  width: columns.result,
                  child: const _HeaderText(AuditTexts.resultColumn),
                ),
                const Expanded(child: _HeaderText(AuditTexts.targetColumn)),
                SizedBox(
                  width: columns.detail,
                  child: const Center(child: _HeaderText('详情')),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: colors.hairline),
          for (int index = 0; index < widget.items.length; index++) ...<Widget>[
            SizedBox(
              height: widget.rowHeight,
              child: ClipRect(
                child: _WideAuditRow(
                  key: ValueKey<String>('audit-row-${widget.items[index].id}'),
                  entry: widget.items[index],
                  businessTime: widget.businessTime,
                  expanded: _selectedId == widget.items[index].id,
                  onToggle: () => _toggle(widget.items[index].id),
                  columns: columns,
                ),
              ),
            ),
            if (index != widget.items.length - 1)
              Divider(
                height: 1,
                indent: AppSpace.md,
                endIndent: AppSpace.md,
                color: colors.hairline,
              ),
          ],
        ],
      ),
    );
  }

  static const double _timeWidth = 180;
  static const double _actorWidth = 200;
  static const double _actionWidth = 150;
  static const double _resultWidth = 80;
  static const double _detailWidth = 76;
}

class _HeaderText extends StatelessWidget {
  const _HeaderText(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final AppTextStyles styles = AppTheme.text(context);
    return Text(
      text,
      style: styles.dense.copyWith(
        color: AppTheme.colors(context).inkMuted,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}

class _WideAuditRow extends StatelessWidget {
  const _WideAuditRow({
    super.key,
    required this.entry,
    required this.businessTime,
    required this.expanded,
    required this.onToggle,
    required this.columns,
  });

  final AuditEntry entry;
  final BusinessTime businessTime;
  final bool expanded;
  final VoidCallback onToggle;
  final ({
    double time,
    double actor,
    double action,
    double result,
    double detail,
  })
  columns;

  @override
  Widget build(BuildContext context) {
    final AppTextStyles styles = AppTheme.text(context);
    final colors = AppTheme.colors(context);
    return Container(
      foregroundDecoration: expanded
          ? BoxDecoration(
              border: Border(
                left: BorderSide(color: colors.blueIcon, width: 3),
              ),
            )
          : null,
      color: expanded ? colors.sky : null,
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          SizedBox(
            width: columns.time,
            child: Text(
              AppDate.dateTime(businessTime.parseInstant(entry.occurredAt)),
              style: styles.dense,
            ),
          ),
          SizedBox(
            width: columns.actor,
            child: _ActorBlock(entry: entry),
          ),
          SizedBox(
            width: columns.action,
            child: Align(
              heightFactor: 1,
              alignment: Alignment.topLeft,
              child: _ActionTag(entry: entry),
            ),
          ),
          SizedBox(
            width: columns.result,
            child: Align(
              heightFactor: 1,
              alignment: Alignment.topLeft,
              child: _ResultTag(success: entry.success),
            ),
          ),
          Expanded(
            child: _TargetBlock(
              entry: entry,
              styles: styles,
              targetWidth:
                  128 *
                  MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0),
            ),
          ),
          SizedBox(
            width: columns.detail,
            child: Align(
              heightFactor: 1,
              alignment: Alignment.topRight,
              child: _DetailToggle(
                id: entry.id,
                expanded: expanded,
                onToggle: onToggle,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ActorBlock extends StatelessWidget {
  const _ActorBlock({required this.entry});

  final AuditEntry entry;

  @override
  Widget build(BuildContext context) {
    final AppTextStyles styles = AppTheme.text(context);
    final AppColors colors = AppTheme.colors(context);
    return Text(
      '${entry.actorDisplayName}（${entry.actorPositionLabel}）',
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: styles.dense.copyWith(
        color: colors.ink,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}

class _TargetBlock extends StatelessWidget {
  const _TargetBlock({
    required this.entry,
    required this.styles,
    this.targetWidth,
  });

  final AuditEntry entry;
  final AppTextStyles styles;
  final double? targetWidth;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final String? related = entry.relatedLabel;
    final target = Text(
      '${AuditTexts.targetPrefix}${entry.targetLabel}',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: styles.dense,
    );
    final trigger = _TriggerTag(
      key: ValueKey<String>('audit-trigger-row-${entry.id}'),
      id: entry.id,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (targetWidth != null)
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(
                width: targetWidth,
                child: Tooltip(
                  message: '${AuditTexts.targetPrefix}${entry.targetLabel}',
                  child: target,
                ),
              ),
              if (entry.isTrigger) ...[
                const SizedBox(width: 10),
                Flexible(child: trigger),
              ],
            ],
          )
        else
          Wrap(
            spacing: 10,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [target, if (entry.isTrigger) trigger],
          ),
        if (related != null)
          Text(
            '${AuditTexts.relatedPrefix}$related',
            style: styles.dense.copyWith(color: colors.inkMuted),
          ),
      ],
    );
  }
}

class _ActionTag extends StatelessWidget {
  const _ActionTag({required this.entry});

  final AuditEntry entry;

  @override
  Widget build(BuildContext context) {
    final AppTextStyles styles = AppTheme.text(context);
    final AppColors colors = AppTheme.colors(context);
    if (colors.isAdminLight) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            EditorialIcon(
              switch (_actionIcon(entry.actionCode)) {
                Icons.person_outline => EditorialGlyph.person,
                Icons.account_tree_outlined => EditorialGlyph.organization,
                Icons.groups_outlined => EditorialGlyph.people,
                Icons.flag_outlined => EditorialGlyph.target,
                Icons.task_alt => EditorialGlyph.check,
                _ => EditorialGlyph.document,
              },
              color: colors.blueIcon,
              size: 14,
            ),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                entry.actionLabel,
                style: styles.dense.copyWith(color: colors.ink),
              ),
            ),
          ],
        ),
      );
    }
    final Color tint = _actionTint(entry.actionCode, colors);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: 2),
      decoration: BoxDecoration(
        color: Color.alphaBlend(tint.withValues(alpha: 0.55), colors.surface),
        borderRadius: colors.panelRadius(AppRadius.chipBorder),
        border: Border.all(color: colors.hairline, width: AppStroke.hair),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(_actionIcon(entry.actionCode), size: 16, color: colors.ink),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              entry.actionLabel,
              style: styles.dense.copyWith(
                color: colors.ink,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ResultTag extends StatelessWidget {
  const _ResultTag({required this.success});

  final bool success;

  @override
  Widget build(BuildContext context) {
    final AppTextStyles styles = AppTheme.text(context);
    final AppColors colors = AppTheme.colors(context);
    final Color tint = success ? colors.mint : colors.coral;
    return Container(
      key: ValueKey<String>('audit-result-${success ? 'success' : 'failure'}'),
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: 2),
      decoration: BoxDecoration(
        color: Color.alphaBlend(tint.withValues(alpha: 0.65), colors.surface),
        borderRadius: colors.panelRadius(AppRadius.chipBorder),
        border: Border.all(color: colors.hairline, width: AppStroke.hair),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (colors.isAdminLight)
            EditorialIcon(
              success ? EditorialGlyph.check : EditorialGlyph.close,
              size: 14,
              color: success ? colors.greenIcon : colors.redIcon,
            )
          else
            Icon(
              success ? Icons.check_circle_outline : Icons.error_outline,
              size: 14,
              color: colors.ink,
            ),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              success ? AuditTexts.successLabel : AuditTexts.failureLabel,
              style: styles.dense.copyWith(
                color: colors.ink,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TriggerTag extends StatelessWidget {
  const _TriggerTag({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context) {
    final AppTextStyles styles = AppTheme.text(context);
    final AppColors colors = AppTheme.colors(context);
    return Container(
      key: ValueKey<String>('audit-trigger-chip-$id'),
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: 2),
      decoration: BoxDecoration(
        color: Color.alphaBlend(
          colors.butter.withValues(alpha: 0.55),
          colors.surface,
        ),
        borderRadius: colors.panelRadius(AppRadius.chipBorder),
        border: Border.all(color: colors.hairline, width: AppStroke.hair),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (colors.isAdminLight)
            EditorialIcon(
              EditorialGlyph.spark,
              size: 14,
              color: colors.ochreIcon,
            )
          else
            Icon(Icons.bolt_outlined, size: 14, color: colors.ink),
          const SizedBox(width: 3),
          Flexible(
            child: Text(
              AuditTexts.triggerLabel,
              style: styles.dense.copyWith(
                color: colors.ink,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailToggle extends StatelessWidget {
  const _DetailToggle({
    required this.id,
    required this.expanded,
    required this.onToggle,
  });

  final String id;
  final bool expanded;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.colors(context);
    return OutlinedButton(
      key: ValueKey<String>('audit-detail-toggle-$id'),
      style: OutlinedButton.styleFrom(
        foregroundColor: colors.blueIcon,
        shape: colors.isAdminLight ? const RoundedRectangleBorder() : null,
        side: colors.isAdminLight ? BorderSide(color: colors.rule) : null,
        minimumSize: const Size(52, 28),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: VisualDensity.standard,
        textStyle: AppTheme.text(context).dense,
      ),
      onPressed: onToggle,
      child: Text(
        expanded ? AuditTexts.detailCollapse : AuditTexts.detailToggle,
      ),
    );
  }
}

IconData _actionIcon(String code) {
  final AuditAction? action = AuditAction.tryParse(code);
  if (action == null) return Icons.history;
  return switch (action) {
    AuditAction.userRestore ||
    AuditAction.customerCreate ||
    AuditAction.customerLiaisonCreate ||
    AuditAction.customerLiaisonReview ||
    AuditAction.customerUpdate ||
    AuditAction.customerImport ||
    AuditAction.membershipCreate ||
    AuditAction.membershipUpdate ||
    AuditAction.customerMembershipAdd ||
    AuditAction.customerMembershipRemove ||
    AuditAction.customerUserSet ||
    AuditAction.customerUserRemove ||
    AuditAction.customerTaskBind ||
    AuditAction.customerTaskUnbind ||
    AuditAction.taskResponsibleSuccession ||
    AuditAction.profileUpdate ||
    AuditAction.ownPasswordChange ||
    AuditAction.userCreate ||
    AuditAction.userUpdate ||
    AuditAction.userDisable ||
    AuditAction.userPasswordReset => Icons.person_outline,
    AuditAction.legacyAffiliationExport ||
    AuditAction.departmentCreate ||
    AuditAction.departmentUpdate ||
    AuditAction.departmentDisable ||
    AuditAction.departmentMemberAdd ||
    AuditAction.departmentMemberRemove => Icons.account_tree_outlined,
    AuditAction.teamCreate ||
    AuditAction.teamUpdate ||
    AuditAction.teamDisable ||
    AuditAction.teamMemberAdd ||
    AuditAction.teamMemberRemove => Icons.groups_outlined,
    AuditAction.goalCreate ||
    AuditAction.goalUpdate ||
    AuditAction.goalArchive ||
    AuditAction.goalDisable ||
    AuditAction.goalHomeUpdate => Icons.flag_outlined,
    AuditAction.employeeContractCreate ||
    AuditAction.employeeContractDisable ||
    AuditAction.employeeContractUpload => Icons.description_outlined,
    AuditAction.taskCreate ||
    AuditAction.taskUpdate ||
    AuditAction.taskReview ||
    AuditAction.taskResubmit ||
    AuditAction.taskRestore ||
    AuditAction.taskTerminate ||
    AuditAction.taskHandoverRequest ||
    AuditAction.taskHandoverReview ||
    AuditAction.taskAssigneesReplace => Icons.task_alt,
    AuditAction.personalTopTasksUpdate => Icons.format_list_numbered,
    AuditAction.journalCreate ||
    AuditAction.journalUpdate ||
    AuditAction.journalBackfill => Icons.menu_book_outlined,
    AuditAction.tagCreate ||
    AuditAction.tagUpdate ||
    AuditAction.tagDisable ||
    AuditAction.tagTargetAdd ||
    AuditAction.tagTargetRemove => Icons.label_outline,
    AuditAction.commentCreate ||
    AuditAction.commentDelete => Icons.chat_bubble_outline,
  };
}

Color _actionTint(String code, AppColors colors) {
  final AuditAction? action = AuditAction.tryParse(code);
  if (action == null) return colors.butter;
  return switch (action) {
    AuditAction.userRestore ||
    AuditAction.customerCreate ||
    AuditAction.customerLiaisonCreate ||
    AuditAction.customerLiaisonReview ||
    AuditAction.customerUpdate ||
    AuditAction.customerImport ||
    AuditAction.membershipCreate ||
    AuditAction.membershipUpdate ||
    AuditAction.customerMembershipAdd ||
    AuditAction.customerMembershipRemove ||
    AuditAction.customerUserSet ||
    AuditAction.customerUserRemove ||
    AuditAction.customerTaskBind ||
    AuditAction.customerTaskUnbind ||
    AuditAction.taskResponsibleSuccession ||
    AuditAction.profileUpdate ||
    AuditAction.ownPasswordChange ||
    AuditAction.userCreate ||
    AuditAction.userUpdate ||
    AuditAction.userDisable ||
    AuditAction.userPasswordReset => colors.sky,
    AuditAction.legacyAffiliationExport ||
    AuditAction.departmentCreate ||
    AuditAction.departmentUpdate ||
    AuditAction.departmentDisable ||
    AuditAction.departmentMemberAdd ||
    AuditAction.departmentMemberRemove ||
    AuditAction.teamCreate ||
    AuditAction.teamUpdate ||
    AuditAction.teamDisable ||
    AuditAction.teamMemberAdd ||
    AuditAction.teamMemberRemove => colors.mint,
    AuditAction.goalCreate ||
    AuditAction.goalUpdate ||
    AuditAction.goalArchive ||
    AuditAction.goalDisable ||
    AuditAction.goalHomeUpdate => colors.butter,
    AuditAction.employeeContractCreate ||
    AuditAction.employeeContractDisable ||
    AuditAction.employeeContractUpload => colors.sky,
    AuditAction.taskCreate ||
    AuditAction.taskUpdate ||
    AuditAction.taskReview ||
    AuditAction.taskResubmit ||
    AuditAction.taskRestore ||
    AuditAction.taskTerminate ||
    AuditAction.taskHandoverRequest ||
    AuditAction.taskHandoverReview ||
    AuditAction.taskAssigneesReplace ||
    AuditAction.personalTopTasksUpdate => colors.lilac,
    AuditAction.journalCreate ||
    AuditAction.journalUpdate ||
    AuditAction.journalBackfill => colors.mint,
    AuditAction.tagCreate ||
    AuditAction.tagUpdate ||
    AuditAction.tagDisable ||
    AuditAction.tagTargetAdd ||
    AuditAction.tagTargetRemove ||
    AuditAction.commentCreate ||
    AuditAction.commentDelete => colors.coral,
  };
}
