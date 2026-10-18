import 'package:flutter/material.dart';

import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import '../domain/journal_task_ref.dart';
import 'journal_layout.dart';

/// 当天日志里的「已引用任务」区域。
///
/// 规格「可以关联任务」：日志支持通过**引用**把已有任务加入当天日志，且任务仍与
/// 原任务保持关联（引用不复制任务、不由 AI 自动建立）。
/// 放不下的任务名单行自动滚动、堆叠超出时可在区内纵向拖动查看
/// （`frontend--design-language`：单行文本与堆叠条目各自的查看手势）。
class JournalReferenceSection extends StatelessWidget {
  const JournalReferenceSection({
    super.key,
    required this.references,
    required this.onRemove,
    this.onOpenTask,
    this.onPick,
  });

  /// 当前已引用任务。
  final List<JournalTaskRef> references;

  /// 移除一条引用（只解除日志里的引用，不删除任务本身）。
  final ValueChanged<String> onRemove;

  /// 打开任务的完整详情页。
  final ValueChanged<String>? onOpenTask;

  /// 打开引用任务选择流程。
  final VoidCallback? onPick;

  @override
  Widget build(BuildContext context) {
    final AppTextStyles text = AppTheme.text(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // 标题与按钮用 Wrap 而非固定 Row：放大字号时按钮换到下一行，
        // 不挤压标题，也不把按钮文字裁成省略号。
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.xs),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpace.xs,
            runSpacing: AppSpace.xs,
            children: <Widget>[
              Semantics(
                header: true,
                child: Text('已引用任务', style: text.section),
              ),
              PaperButton(
                label: '引用任务',
                variant: PaperButtonVariant.secondary,
                icon: PaperGlyph.tasks,
                height: 40,
                // 打开选择面板不是「提交」：动作返回 void，按钮不进入提交中，
                // 否则面板开着时按钮一直转圈（动画永不停，测试也等不到静止）。
                onPressed: onPick == null
                    ? null
                    : () {
                        onPick!();
                      },
              ),
            ],
          ),
        ),
        if (references.isEmpty)
          Text('尚未引用任务。引用后任务仍与本人有效关联。', style: text.dense)
        else
          OverflowStack(
            // 1–2 条按真实行高自然展开；3 条起才给上限，超出后区内纵向拖动。
            maxHeight: references.length < JournalLayout.referenceStackCapAt
                ? null
                : JournalLayout.referenceStackMaxHeight,
            padding: EdgeInsets.zero,
            semanticLabel: '已引用任务',
            children: references
                .map(
                  (JournalTaskRef reference) => _JournalReferenceRow(
                    key: ValueKey<String>(
                      'journal-reference-${reference.taskId}',
                    ),
                    reference: reference,
                    onRemove: () => onRemove(reference.taskId),
                    onOpenTask: onOpenTask == null
                        ? null
                        : () => onOpenTask!(reference.taskId),
                  ),
                )
                .toList(growable: false),
          ),
      ],
    );
  }
}

class _JournalReferenceRow extends StatelessWidget {
  const _JournalReferenceRow({
    super.key,
    required this.reference,
    required this.onRemove,
    this.onOpenTask,
  });

  final JournalTaskRef reference;
  final VoidCallback onRemove;
  final VoidCallback? onOpenTask;

  @override
  Widget build(BuildContext context) {
    final AppTextStyles text = AppTheme.text(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs),
      child: Row(
        children: <Widget>[
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onOpenTask,
              child: Semantics(
                button: onOpenTask != null,
                label: '引用任务：${reference.title}',
                child: OverflowText(
                  reference.title,
                  style: text.body,
                  semanticsLabel: '引用任务 ${reference.title}',
                ),
              ),
            ),
          ),
          const SizedBox(width: AppSpace.xs),
          if (reference.status != null)
            TaskStatusChip(status: reference.status!)
          else
            Text(reference.statusLabel, style: text.dense),
          PaperIconButton(
            key: ValueKey<String>(
              'journal-reference-remove-${reference.taskId}',
            ),
            glyph: PaperGlyph.close,
            semanticLabel: '移除引用：${reference.title}',
            tooltip: '移除引用',
            onPressed: onRemove,
            size: 20,
            hitSize: 40,
          ),
        ],
      ),
    );
  }
}
