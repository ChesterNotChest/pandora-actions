import 'package:flutter/material.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import '../goal_models.dart';

/// 从进行中目标中**显式选取**公司十大目标的对话框。
///
/// - 只列出候选（进行中目标），不内嵌其它业务实体；
/// - 最多十条：达到上限后不再接受新的勾选并给出文字说明，
///   已选中的条目仍可取消；
/// - 确认后把整批名单交给 [onConfirm]（写入草稿，保存才持久化）；
///   确认被拒绝时保留当前勾选并显示原因。
class GoalPickerDialog extends StatefulWidget {
  const GoalPickerDialog({
    super.key,
    required this.candidates,
    required this.initialSelection,
    required this.maxCount,
    required this.onConfirm,
    this.title = '选择公司十大目标',
  });

  final List<AdminGoal> candidates;
  final List<String> initialSelection;
  final int maxCount;

  /// 对话框标题。
  final String title;

  /// 返回 `null` 表示接受；返回文字表示拒绝原因。
  final Future<String?> Function(List<String> goalIds) onConfirm;

  static Future<bool?> show(
    BuildContext context, {
    required List<AdminGoal> candidates,
    required List<String> initialSelection,
    required int maxCount,
    required Future<String?> Function(List<String> goalIds) onConfirm,
    String title = '选择公司十大目标',
  }) {
    return showDialog<bool>(
      context: context,
      builder: (BuildContext context) => GoalPickerDialog(
        candidates: candidates,
        initialSelection: initialSelection,
        maxCount: maxCount,
        onConfirm: onConfirm,
        title: title,
      ),
    );
  }

  @override
  State<GoalPickerDialog> createState() => _GoalPickerDialogState();
}

class _GoalPickerDialogState extends State<GoalPickerDialog> {
  late List<String> _selected;
  String? _limitMessage;
  String? _submitError;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _selected = <String>[
      for (final id in widget.initialSelection)
        if (widget.candidates.any((AdminGoal goal) => goal.id == id)) id,
    ];
  }

  void _toggle(String goalId, bool checked) {
    if (checked) {
      if (_selected.contains(goalId)) {
        return;
      }
      if (_selected.length >= widget.maxCount) {
        setState(() {
          _limitMessage = '公司十大目标最多 ${widget.maxCount} 条，请先取消一条再选择';
        });
        return;
      }
      setState(() {
        _selected.add(goalId);
        _limitMessage = null;
      });
      return;
    }
    setState(() {
      _selected.remove(goalId);
      _limitMessage = null;
    });
  }

  Future<void> _submit() async {
    setState(() {
      _submitting = true;
      _submitError = null;
    });
    final String? failure = await widget.onConfirm(
      List<String>.unmodifiable(_selected),
    );
    if (!mounted) {
      return;
    }
    if (failure == null) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _submitError = failure;
      _submitting = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.colors(context);
    final text = AppTheme.text(context);
    final bool atLimit = _selected.length >= widget.maxCount;

    return AlertDialog(
      backgroundColor: colors.surface,
      title: Text(widget.title, style: text.section),
      content: SizedBox(
        width: 460,
        height: 360,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              '已选 ${_selected.length}/${widget.maxCount}（只列出进行中的目标）',
              style: text.dense.copyWith(color: colors.inkMuted),
            ),
            if (_limitMessage != null)
              Padding(
                padding: const EdgeInsets.only(top: AppSpace.xxs),
                child: Text(
                  _limitMessage!,
                  style: text.dense.copyWith(color: colors.danger),
                ),
              )
            else if (atLimit)
              Padding(
                padding: const EdgeInsets.only(top: AppSpace.xxs),
                child: Text(
                  '已达 ${widget.maxCount} 条上限，需先取消一条才能再选。',
                  style: text.dense.copyWith(color: colors.inkMuted),
                ),
              ),
            const SizedBox(height: AppSpace.xs),
            Expanded(
              child: widget.candidates.isEmpty
                  ? Center(
                      child: Text(
                        '当前没有进行中的目标可选',
                        style: text.dense.copyWith(color: colors.inkMuted),
                      ),
                    )
                  : ListView.builder(
                      itemCount: widget.candidates.length,
                      itemBuilder: (BuildContext context, int index) {
                        final AdminGoal goal = widget.candidates[index];
                        final bool selected = _selected.contains(goal.id);
                        return PaperCheckboxField(
                          value: selected,
                          label: goal.text,
                          enabled: !_submitting,
                          onChanged: (bool? value) =>
                              _toggle(goal.id, value ?? false),
                        );
                      },
                    ),
            ),
            if (_submitError != null)
              Padding(
                padding: const EdgeInsets.only(top: AppSpace.xs),
                child: Text(
                  _submitError!,
                  style: text.dense.copyWith(color: colors.danger),
                ),
              ),
          ],
        ),
      ),
      actions: <Widget>[
        PaperButton(
          label: '取消',
          variant: PaperButtonVariant.secondary,
          height: 40,
          onPressed: _submitting
              ? null
              : () => Navigator.of(context).pop(false),
        ),
        PaperButton(label: '确认选择', height: 40, onPressed: _submit),
      ],
    );
  }
}
