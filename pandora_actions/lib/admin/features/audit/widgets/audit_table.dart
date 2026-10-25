import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/time/business_time.dart';
import '../../../../core/ui/paper_ui.dart';
import '../audit_models.dart';
import '../audit_texts.dart';

/// 系统日志列表：宽屏为列布局，窄屏为字段不隐藏的堆叠卡片。
///
/// 只渲染 [AuditEntry] 的允许字段；不展开原始请求/响应，也没有编辑、删除、
/// 清空或导出入口。
class AuditTable extends StatelessWidget {
  const AuditTable({
    super.key,
    required this.items,
    required this.businessTime,
  });

  final List<AuditEntry> items;
  final BusinessTime businessTime;

  static const double _wideBreakpoint = 820;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        if (constraints.maxWidth >= _wideBreakpoint) {
          return _wideTable(context);
        }
        return _stackedList(context);
      },
    );
  }

  Widget _wideTable(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    return PaperCard(
      padding: EdgeInsets.zero,
      clip: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Container(
            color: colors.paper,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpace.md,
              vertical: AppSpace.sm,
            ),
            child: const Row(
              children: <Widget>[
                SizedBox(
                  width: _timeWidth,
                  child: _HeaderText(AuditTexts.timeColumn),
                ),
                SizedBox(
                  width: _actorWidth,
                  child: _HeaderText(AuditTexts.actorColumn),
                ),
                SizedBox(
                  width: _actionWidth,
                  child: _HeaderText(AuditTexts.actionColumn),
                ),
                Expanded(child: _HeaderText(AuditTexts.targetColumn)),
              ],
            ),
          ),
          Divider(height: 1, color: colors.hairline),
          for (int index = 0; index < items.length; index++) ...<Widget>[
            _WideAuditRow(
              key: ValueKey<String>('audit-row-${items[index].id}'),
              entry: items[index],
              businessTime: businessTime,
            ),
            if (index != items.length - 1)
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

  Widget _stackedList(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (int index = 0; index < items.length; index++) ...<Widget>[
          _StackedAuditRow(
            key: ValueKey<String>('audit-row-${items[index].id}'),
            entry: items[index],
            businessTime: businessTime,
          ),
          if (index != items.length - 1) const SizedBox(height: AppSpace.sm),
        ],
      ],
    );
  }

  static const double _timeWidth = 150;
  static const double _actorWidth = 180;
  static const double _actionWidth = 150;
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
  });

  final AuditEntry entry;
  final BusinessTime businessTime;

  @override
  Widget build(BuildContext context) {
    final AppTextStyles styles = AppTheme.text(context);
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.md,
        vertical: AppSpace.sm,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: AuditTable._timeWidth,
            child: Text(
              AppDate.dateTime(businessTime.parseInstant(entry.occurredAt)),
              style: styles.dense,
            ),
          ),
          SizedBox(
            width: AuditTable._actorWidth,
            child: _ActorBlock(entry: entry),
          ),
          SizedBox(
            width: AuditTable._actionWidth,
            child: Align(
              alignment: Alignment.topLeft,
              child: _ActionTag(label: entry.actionLabel),
            ),
          ),
          Expanded(
            child: _TargetBlock(entry: entry, styles: styles),
          ),
        ],
      ),
    );
  }
}

class _StackedAuditRow extends StatelessWidget {
  const _StackedAuditRow({
    super.key,
    required this.entry,
    required this.businessTime,
  });

  final AuditEntry entry;
  final BusinessTime businessTime;

  @override
  Widget build(BuildContext context) {
    final AppTextStyles styles = AppTheme.text(context);
    final AppColors colors = AppTheme.colors(context);
    return PaperCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Text(
                  AppDate.dateTime(businessTime.parseInstant(entry.occurredAt)),
                  style: styles.dense.copyWith(color: colors.inkMuted),
                ),
              ),
              const SizedBox(width: AppSpace.xs),
              _ActionTag(label: entry.actionLabel),
            ],
          ),
          const SizedBox(height: AppSpace.xs),
          _ActorBlock(entry: entry),
          const SizedBox(height: AppSpace.xs),
          _TargetBlock(entry: entry, styles: styles),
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          entry.actorDisplayName,
          style: styles.body.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 2),
        Text(
          entry.actorPositionLabel,
          style: styles.dense.copyWith(color: colors.inkMuted),
        ),
      ],
    );
  }
}

class _TargetBlock extends StatelessWidget {
  const _TargetBlock({required this.entry, required this.styles});

  final AuditEntry entry;
  final AppTextStyles styles;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final String? related = entry.relatedLabel;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          '${AuditTexts.targetPrefix}${entry.targetLabel}',
          style: styles.body,
        ),
        if (related != null) ...<Widget>[
          const SizedBox(height: 2),
          Text(
            '${AuditTexts.relatedPrefix}$related',
            style: styles.dense.copyWith(color: colors.inkMuted),
          ),
        ],
      ],
    );
  }
}

class _ActionTag extends StatelessWidget {
  const _ActionTag({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final AppTextStyles styles = AppTheme.text(context);
    final AppColors colors = AppTheme.colors(context);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.sm,
        vertical: AppSpace.xxs + 2,
      ),
      decoration: BoxDecoration(
        color: colors.butter.withValues(alpha: 0.55),
        borderRadius: AppRadius.chipBorder,
        border: Border.all(color: colors.hairline, width: AppStroke.hair),
      ),
      child: Text(
        label,
        style: styles.dense.copyWith(
          color: colors.ink,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
