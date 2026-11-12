import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/time/business_time.dart';
import '../../../core/ui/paper_ui.dart';
import 'daily_plan_models.dart';
import 'daily_plans_controller.dart';

/// 打开每日事项表单；新建和编辑包含内容及起止日期时间。
Future<bool?> showDailyPlanEditor(
  BuildContext context, {
  required DailyPlansController controller,
  required BusinessTime businessTime,
  DailyPlan? plan,
  DateTime? initialDate,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (BuildContext context) => DailyPlanEditorSheet(
      controller: controller,
      businessTime: businessTime,
      plan: plan,
      initialDate: initialDate,
    ),
  );
}

class DailyPlanEditorSheet extends StatefulWidget {
  const DailyPlanEditorSheet({
    super.key,
    required this.controller,
    required this.businessTime,
    this.plan,
    this.initialDate,
  });

  final DailyPlansController controller;
  final BusinessTime businessTime;
  final DailyPlan? plan;
  final DateTime? initialDate;

  @override
  State<DailyPlanEditorSheet> createState() => _DailyPlanEditorSheetState();
}

class _DailyPlanEditorSheetState extends State<DailyPlanEditorSheet> {
  late final TextEditingController _content = TextEditingController(
    text: widget.plan?.content ?? '',
  );
  late DateTime _businessDate = widget.plan == null
      ? (widget.initialDate ?? widget.controller.today)
      : widget.businessTime.toWall(widget.plan!.startInstant);
  late DateTime _endWall = widget.plan == null
      ? _businessDate
      : widget.businessTime.toWall(widget.plan!.endInstant);
  String? _contentError;
  String? _failureMessage;
  bool _submitting = false;

  bool get _editing => widget.plan != null;

  @override
  void dispose() {
    _content.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_submitting) return;
    final String text = _content.text.trim();
    if (text.isEmpty) {
      setState(() {
        _contentError = '请填写事项内容。';
        _failureMessage = null;
      });
      return;
    }
    if (text.length > 200) {
      setState(() {
        _contentError = '事项内容不能超过 200 个字符。';
        _failureMessage = null;
      });
      return;
    }
    if (_endWall.isBefore(_businessDate)) {
      setState(() => _failureMessage = "结束时间不得早于开始时间。");
      return;
    }
    setState(() {
      _submitting = true;
      _contentError = null;
      _failureMessage = null;
    });
    try {
      final DailyPlanDraft draft = DailyPlanDraft(
        content: text,
        businessDate: _businessDate,
        endWall: _endWall,
      );
      final DailyPlan? plan = widget.plan;
      if (plan == null) {
        await widget.controller.create(draft);
      } else {
        await widget.controller.updatePlan(plan: plan, draft: draft);
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on DailyPlansFailure catch (failure) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _failureMessage = failure.userMessage;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _failureMessage = '保存失败，请重试。';
      });
    }
  }

  Future<void> _delete() async {
    final DailyPlan? plan = widget.plan;
    if (plan == null || _submitting) return;
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('删除这条每日事项？'),
        content: const Text('删除后不可恢复。'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _submitting = true;
      _failureMessage = null;
    });
    try {
      await widget.controller.deletePlan(plan);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on DailyPlansFailure catch (failure) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _failureMessage = failure.userMessage;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _failureMessage = '删除失败，请重试。';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    final double bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return Container(
      key: DailyPlansKeys.editor,
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
        border: Border.all(color: colors.hairline, width: AppStroke.hair),
      ),
      padding: EdgeInsets.fromLTRB(
        AppSpace.fieldPage,
        AppSpace.sm,
        AppSpace.fieldPage,
        AppSpace.fieldPage + bottomInset,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: colors.hairline,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: AppSpace.sm),
            Text(_editing ? '编辑每日事项' : '新建每日事项', style: text.section),
            const SizedBox(height: AppSpace.sm),
            if (_failureMessage != null) ...<Widget>[
              Text(
                _failureMessage!,
                style: text.dense.copyWith(color: colors.danger),
              ),
              const SizedBox(height: AppSpace.xs),
            ],
            PaperTextField(
              key: DailyPlansKeys.editorContent,
              label: '内容',
              controller: _content,
              enabled: !_submitting,
              minLines: 3,
              maxLines: 8,
              errorText: _contentError,
              onChanged: (_) {
                if (_contentError != null) {
                  setState(() => _contentError = null);
                }
              },
            ),
            const SizedBox(height: AppSpace.formRow),
            PaperDateTimeField(
              key: DailyPlansKeys.editorDate,
              label: '开始日期与时间',
              dateTime: _businessDate,
              enabled: !_submitting,
              onChanged: (value) => setState(() {
                _businessDate = value;
                if (_endWall.isBefore(value)) _endWall = value;
              }),
            ),
            const SizedBox(height: AppSpace.formRow),
            PaperDateTimeField(
              key: const Key('daily-plan-end-time'),
              label: '结束日期与时间',
              dateTime: _endWall,
              enabled: !_submitting,
              onChanged: (value) => setState(() => _endWall = value),
            ),
            const SizedBox(height: AppSpace.md),
            Row(
              children: <Widget>[
                if (_editing)
                  PaperButton(
                    key: DailyPlansKeys.editorDelete,
                    label: '删除',
                    variant: PaperButtonVariant.secondary,
                    height: 44,
                    onPressed: _submitting ? null : _delete,
                  ),
                const Spacer(),
                PaperButton(
                  key: DailyPlansKeys.editorSave,
                  label: _submitting ? '保存中…' : '保存',
                  height: 44,
                  onPressed: _submitting ? null : _save,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
