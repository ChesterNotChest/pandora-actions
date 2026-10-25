import 'dart:async';

import 'package:flutter/material.dart';

import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import '../domain/journal_draft.dart';
import '../state/journal_editor_controller.dart';
import 'journal_compact_action_button.dart';
import 'journal_status_banner.dart';

/// 当天日志编辑卡：单一正文 + 取消变更 + 右下角保存勾。
///
/// v3 已确认版式：
/// - 卡片由页面给出高度（可用正文高度的约六成），引用 Tag 在卡片外，不会挤掉
///   正文和保存动作。
/// - 正文获得卡片内全部剩余高度，可直接点按空白书写；长正文在输入框内滚动。
/// - 保存动作不再占用底部大按钮：只在正文编辑区右下角放一个视觉小勾，触控
///   命中仍为 48dp；按钮位于正文下方预留的动作行，不覆盖文字、光标或键盘。
/// - 保存只在 [JournalEditorController.isDirty] 时启用；提交中显示进度并禁止
///   重复提交。没有改动时按钮禁用。
/// - 「取消变更」复用同一动作行左侧的紧凑次要胶囊，只把正文和引用恢复为当前
///   编辑业务日最近读取/保存的基线；无改动或保存中禁用，不新增常驻说明。
class JournalEditorCard extends StatefulWidget {
  const JournalEditorCard({
    super.key,
    required this.controller,
    this.onLoadToday,
    this.onSave,
  });

  /// 日志编辑控制器（草稿的唯一来源）。
  final JournalEditorController controller;

  /// 跨业务日界后“载入今天”（页面负责先确认）。
  final VoidCallback? onLoadToday;

  /// 页面接管保存动作（历史补写需先弹出确认框）；省略时直接提交。
  final Future<void> Function()? onSave;

  @override
  State<JournalEditorCard> createState() => _JournalEditorCardState();
}

class _JournalEditorCardState extends State<JournalEditorCard> {
  final ScrollController _bodyScroll = ScrollController();
  late final TextEditingController _body = TextEditingController(
    text: widget.controller.draft.body,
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
    _body.dispose();
    _bodyScroll.dispose();
    super.dispose();
  }

  /// 只在外部改动了草稿（读取当天日志、整篇重写、跨日载入）时同步输入框。
  void _syncFromController() {
    if (!mounted) return;
    final String draftBody = widget.controller.draft.body;
    if (_body.text == draftBody) return;
    _body.value = TextEditingValue(
      text: draftBody,
      selection: TextSelection.collapsed(offset: draftBody.length),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    final JournalEditorController controller = widget.controller;
    final String? bodyError = controller.fieldErrors[JournalField.body];

    return PaperCard(
      key: const Key('journal-editor-card'),
      hairline: false,
      padding: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.md,
          AppSpace.md,
          AppSpace.md,
          AppSpace.md,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text('正文', style: text.dense),
            const SizedBox(height: AppSpace.xs),
            Expanded(
              child: Theme(
                // 正文是卡片本身的一部分：局部去掉输入框轮廓与填充，
                // 不修改共享输入框主题；边框/描边由卡片提供。
                data: Theme.of(context).copyWith(
                  inputDecorationTheme: const InputDecorationTheme(
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    disabledBorder: InputBorder.none,
                    errorBorder: InputBorder.none,
                    focusedErrorBorder: InputBorder.none,
                    filled: false,
                    isDense: true,
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
                child: IndependentScrollRegion(
                  controller: _bodyScroll,
                  child: Semantics(
                    textField: true,
                    label: '正文',
                    child: TextField(
                      key: const Key('journal-body-field'),
                      controller: _body,
                      scrollController: _bodyScroll,
                      expands: true,
                      maxLines: null,
                      minLines: null,
                      textAlignVertical: TextAlignVertical.top,
                      keyboardType: TextInputType.multiline,
                      textInputAction: TextInputAction.newline,
                      style: text.body,
                      cursorColor: colors.ink,
                      decoration: const InputDecoration.collapsed(
                        hintText: '记录今天的工作、进展和计划',
                      ),
                      onChanged: controller.updateBody,
                    ),
                  ),
                ),
              ),
            ),
            if (bodyError != null) ...<Widget>[
              const SizedBox(height: AppSpace.xs),
              Text(bodyError, style: text.dense.copyWith(color: colors.danger)),
            ],
            _buildFeedback(context),
            const SizedBox(height: AppSpace.xxs),
            Row(
              children: <Widget>[
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: _buildCancelControl(context, controller),
                  ),
                ),
                _buildSaveControl(context, controller),
              ],
            ),
          ],
        ),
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
          message: controller.isBackfill
              ? '该日期已超出补写范围（仅限昨天、前天），输入内容已保留。'
              : '已跨过当天零点：当前编辑的仍是 '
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
    final bool dayRolloverStatus =
        controller.hasDayRolledOver &&
        controller.lastSubmitStatus == JournalSubmitStatus.dayRolledOver;
    final String? status = controller.statusMessage;
    if (status != null && !dayRolloverStatus) {
      banners.add(
        JournalStatusBanner(
          message: status,
          tone: _toneForSubmitStatus(controller.lastSubmitStatus),
        ),
      );
    }
    final String? report = controller.reportMessage;
    if (report != null) {
      banners.add(
        JournalStatusBanner(
          message: report,
          tone: controller.reportGenerating
              ? JournalBannerTone.info
              : JournalBannerTone.warning,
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

  /// 取消变更：同一动作行左侧的次要动作，恢复最近读取/保存基线。
  ///
  /// 仅在 [JournalEditorController.canCancelChanges] 为真时可点；确认对话明说
  /// 会放弃未保存的正文与引用修改，取消确认不改草稿。
  Widget _buildCancelControl(
    BuildContext context,
    JournalEditorController controller,
  ) {
    final bool enabled = controller.canCancelChanges;
    final String hint = controller.isSubmitting
        ? '正在保存，暂时不能取消变更'
        : controller.hasDayRolledOver
        ? '放弃上一业务日尚未保存的编辑'
        : '恢复为最近读取或保存的正文和引用';
    return JournalCompactActionButton(
      key: const Key('journal-cancel-changes-button'),
      pillKey: const Key('journal-cancel-changes-pill'),
      label: '取消变更',
      semanticHint: hint,
      tooltip: enabled ? hint : null,
      onPressed: enabled
          ? () {
              unawaited(_confirmCancelChanges(context));
            }
          : null,
    );
  }

  Future<void> _confirmCancelChanges(BuildContext context) async {
    final bool confirmed = await showPaperConfirmDialog(
      context,
      title: '取消变更？',
      message: '将放弃未保存的正文和引用修改，恢复为最近读取或保存的内容。',
      confirmLabel: '放弃修改',
      danger: true,
    );
    if (!confirmed || !mounted) return;
    widget.controller.cancelChanges();
  }

  Widget _buildSaveControl(
    BuildContext context,
    JournalEditorController controller,
  ) {
    final AppColors colors = AppTheme.colors(context);
    final bool enabled = controller.canSubmit;
    final bool busy = controller.isSubmitting;
    final String hint = busy
        ? '正在保存日志'
        : enabled
        ? '保存日志'
        : controller.hasDayRolledOver
        ? '已跨日，当前不可保存'
        : '没有需要保存的改动';

    final Color circleFill = enabled || busy ? colors.ink : colors.surface;
    final Color circleBorder = enabled || busy
        ? colors.ink
        : colors.inkMuted.withValues(alpha: 0.6);
    final Color checkColor = enabled || busy ? colors.paper : colors.inkMuted;

    return SizedBox(
      key: const Key('journal-save-button'),
      width: AppIconSize.headerHit,
      height: AppIconSize.headerHit,
      child: Stack(
        alignment: Alignment.center,
        children: <Widget>[
          // 可见的 36dp 圆圈；外层 48dp 仍是完整命中区。
          AnimatedContainer(
            key: const Key('journal-save-circle'),
            duration: const Duration(milliseconds: 90),
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: circleFill,
              shape: BoxShape.circle,
              border: Border.all(color: circleBorder, width: AppStroke.hair),
            ),
          ),
          if (busy)
            Semantics(
              liveRegion: true,
              label: '正在保存日志',
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: AppStroke.strong,
                  color: colors.paper,
                ),
              ),
            )
          else
            PaperIconButton(
              glyph: PaperGlyph.check,
              semanticLabel: '保存日志',
              tooltip: hint,
              color: checkColor,
              onPressed: enabled
                  ? () {
                      final Future<void> Function()? save = widget.onSave;
                      if (save != null) {
                        save();
                      } else {
                        controller.submit();
                      }
                    }
                  : null,
              size: 20,
              hitSize: AppIconSize.headerHit,
            ),
        ],
      ),
    );
  }

  JournalBannerTone _toneForSubmitStatus(JournalSubmitStatus? status) {
    switch (status) {
      case JournalSubmitStatus.saved:
        return JournalBannerTone.success;
      case JournalSubmitStatus.reportGenerating:
        return JournalBannerTone.info;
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
}
