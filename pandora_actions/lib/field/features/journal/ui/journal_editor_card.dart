import 'dart:async';

import 'package:flutter/material.dart';

import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import '../domain/journal_draft.dart';
import '../state/journal_editor_controller.dart';
import 'journal_reference_section.dart';
import 'journal_status_banner.dart';

/// 当天日志编辑卡片：当天工作 + 后续计划 + 引用任务 + 保存 / 整篇重写。
///
/// 卡片只接收一个**下限高度**（页面给可用内容高度的 70%）：
/// - 内容较少时用 `spaceBetween` 把操作区留在卡片底部，填满这张纸；
/// - 两段原文、引用或系统字号让内容超过下限时，卡片随内容长高，由页面整页
///   纵向滚动。卡片内部不再套第二个固定高度滚动区，避免引用区被操作区
///   挡住或被硬裁切。
/// - 外框不再是重轮廓；两段输入区保留标准 `1` 像素输入框边框，避免
///   「大黑框套两个黑框」的重复边框。
class JournalEditorCard extends StatefulWidget {
  const JournalEditorCard({
    super.key,
    required this.controller,
    this.onPickReferences,
    this.onOpenTaskDetail,
    this.onLoadToday,
  });

  /// 当天日志编辑控制器（草稿的唯一来源）。
  final JournalEditorController controller;

  /// 打开引用任务选择流程。
  final VoidCallback? onPickReferences;

  /// 打开引用任务的完整详情页。
  final ValueChanged<String>? onOpenTaskDetail;

  /// 跨业务日界后「载入今天」（页面负责先确认）。
  final VoidCallback? onLoadToday;

  @override
  State<JournalEditorCard> createState() => _JournalEditorCardState();
}

class _JournalEditorCardState extends State<JournalEditorCard> {
  late final TextEditingController _worked = TextEditingController(
    text: widget.controller.draft.workedText,
  );
  late final TextEditingController _plan = TextEditingController(
    text: widget.controller.draft.planText,
  );

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_syncFromController);
  }

  @override
  void didUpdateWidget(covariant JournalEditorCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_syncFromController);
      widget.controller.addListener(_syncFromController);
      _syncFromController();
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_syncFromController);
    _worked.dispose();
    _plan.dispose();
    super.dispose();
  }

  /// 把控制器里的草稿同步到输入框。
  ///
  /// 只在「外部改动了草稿」（读取当天日志、整篇重写、跨日载入）时发生：
  /// 用户输入会先写回控制器，与输入框内容一致，这里不会动光标。
  void _syncFromController() {
    if (!mounted) return;
    final JournalDraft draft = widget.controller.draft;
    if (_worked.text != draft.workedText) {
      _worked.value = TextEditingValue(
        text: draft.workedText,
        selection: TextSelection.collapsed(offset: draft.workedText.length),
      );
    }
    if (_plan.text != draft.planText) {
      _plan.value = TextEditingValue(
        text: draft.planText,
        selection: TextSelection.collapsed(offset: draft.planText.length),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    final JournalEditorController controller = widget.controller;
    final Map<JournalField, String> errors = controller.fieldErrors;

    return PaperCard(
      key: const Key('journal-editor-card'),
      // 重点层级交给主操作与输入框；卡片本身只做内容表面，不与输入框重复描边。
      hairline: false,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpace.md,
              AppSpace.md,
              AppSpace.md,
              AppSpace.sm,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                PaperTextField(
                  label: JournalField.worked.label,
                  hintText: '今天完成了哪些工作',
                  controller: _worked,
                  // 默认按 3 行呈现，输入变长后再长到 5 行；不让空输入框
                  // 一开始就硬占最大行高，把引用区和首屏入口挤走。
                  minLines: 3,
                  maxLines: 5,
                  errorText: errors[JournalField.worked],
                  onChanged: controller.updateWorkedText,
                ),
                const SizedBox(height: AppSpace.formRow),
                PaperTextField(
                  label: JournalField.plan.label,
                  hintText: '接下来计划做什么',
                  controller: _plan,
                  minLines: 2,
                  maxLines: 4,
                  errorText: errors[JournalField.plan],
                  onChanged: controller.updatePlanText,
                ),
                const SizedBox(height: AppSpace.md),
                JournalReferenceSection(
                  references: controller.draft.references,
                  onRemove: controller.removeReference,
                  onOpenTask: widget.onOpenTaskDetail,
                  onPick: widget.onPickReferences,
                ),
              ],
            ),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              // 只用一条轻分隔把「填写区」和「提交区」分开；不是第二层卡片边框。
              border: Border(
                top: BorderSide(color: colors.hairline, width: AppStroke.hair),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.md,
                AppSpace.sm,
                AppSpace.md,
                AppSpace.md,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      controller.hasExistingEntry
                          ? '今天已有日志：保存会更新当天同一条，不会新建第二条。'
                          : '今天还没有日志：保存后创建当天这一条。',
                      style: text.dense,
                    ),
                  ),
                  _buildFeedback(context),
                  const SizedBox(height: AppSpace.xs),
                  _buildActions(context, controller),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFeedback(BuildContext context) {
    final JournalEditorController controller = widget.controller;
    final List<Widget> banners = <Widget>[];

    if (controller.hasDayRolledOver) {
      banners.add(
        JournalStatusBanner(
          tone: JournalBannerTone.danger,
          message:
              '已跨过当天零点（东八区）：本页打开的是 '
              '${AppDate.day(controller.openBusinessDate)}，现在已是 '
              '${AppDate.day(controller.currentBusinessDate)}。'
              '这次保存会被拒绝，请载入今天后重新填写。',
        ),
      );
      if (widget.onLoadToday != null) {
        banners.add(
          Align(
            alignment: Alignment.centerLeft,
            child: PaperButton(
              label: '载入今天',
              variant: PaperButtonVariant.secondary,
              height: 40,
              // 弹确认框不是「提交」：动作返回 void，按钮不进入提交中，
              // 否则对话框开着时按钮会一直转圈（动画永不停，测试也永远等不到静止）。
              onPressed: () {
                widget.onLoadToday!();
              },
            ),
          ),
        );
      }
    }
    if (controller.isSubmitting) {
      banners.add(
        const JournalStatusBanner(
          message: '正在保存日志…',
          tone: JournalBannerTone.info,
          glyph: PaperGlyph.save,
        ),
      );
    }
    final String? status = controller.statusMessage;
    if (status != null) {
      banners.add(
        JournalStatusBanner(
          message: status,
          tone: _toneForSubmitStatus(controller.lastSubmitStatus),
        ),
      );
    }
    final String? report = controller.reportMessage;
    if (report != null) {
      // 报告失败与保存结果是两件事：分开呈现，且不改变保存成功的结论。
      banners.add(
        JournalStatusBanner(
          message: report,
          tone: JournalBannerTone.warning,
          glyph: PaperGlyph.ai,
        ),
      );
    }
    if (banners.isEmpty) return const SizedBox.shrink();

    final List<Widget> spaced = <Widget>[];
    for (int i = 0; i < banners.length; i++) {
      if (i > 0) spaced.add(const SizedBox(height: AppSpace.xs));
      spaced.add(banners[i]);
    }
    return Padding(
      padding: const EdgeInsets.only(top: AppSpace.xs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: spaced,
      ),
    );
  }

  Widget _buildActions(
    BuildContext context,
    JournalEditorController controller,
  ) {
    final Widget save = PaperButton(
      key: const Key('journal-save-button'),
      label: controller.submitLabel,
      icon: PaperGlyph.save,
      expand: true,
      onPressed: controller.canSubmit
          ? () async {
              await controller.submit();
            }
          : null,
    );
    final Widget rewrite = PaperButton(
      key: const Key('journal-rewrite-button'),
      label: '整篇重写',
      variant: PaperButtonVariant.secondary,
      icon: PaperGlyph.edit,
      expand: true,
      // 确认框由用户决定是否继续，不是「提交中」：动作返回 void，
      // 按钮不进入提交中（否则对话框开着时转圈动画永不停）。
      onPressed: controller.canRewrite
          ? () {
              unawaited(_confirmRewrite(context));
            }
          : null,
    );

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        // 并排只在**两个动作都能完整显示**时使用：4 个中文字 + 24 图标 +
        // 8 图标距 + 两侧 16 内边距。宽度不足或字号更大时改为上下排列，
        // 不通过截断文字或缩小命中高度来省空间。
        final double scaledLabelWidth = MediaQuery.textScalerOf(context)
            .scale(AppDims.navSize);
        final bool sideBySide =
            constraints.maxWidth >= 288 &&
            scaledLabelWidth <= AppDims.navSize * 1.3 + 0.01;
        if (sideBySide) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              Expanded(child: save),
              const SizedBox(width: AppSpace.xs),
              Expanded(child: rewrite),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            save,
            const SizedBox(height: AppSpace.xs),
            rewrite,
          ],
        );
      },
    );
  }

  JournalBannerTone _toneForSubmitStatus(JournalSubmitStatus? status) {
    switch (status) {
      case JournalSubmitStatus.saved:
        return JournalBannerTone.success;
      case JournalSubmitStatus.reportFailed:
        return JournalBannerTone.warning;
      case JournalSubmitStatus.validationFailed:
      case JournalSubmitStatus.dayRolledOver:
      case JournalSubmitStatus.permissionDenied:
      case JournalSubmitStatus.unavailable:
      case JournalSubmitStatus.failed:
        return JournalBannerTone.danger;
      default:
        return JournalBannerTone.info;
    }
  }

  Future<void> _confirmRewrite(BuildContext context) async {
    final bool confirmed = await showPaperConfirmDialog(
      context,
      title: '整篇重写当天日志',
      message:
          '将清空当天日志的两个部分（当天工作、后续计划），引用任务保留；'
          '保存后会覆盖当天同一条日志，不会新建第二条。',
      confirmLabel: '确认重写',
      danger: true,
    );
    if (!confirmed) return;
    if (!mounted) return;
    widget.controller.beginRewrite();
  }
}
