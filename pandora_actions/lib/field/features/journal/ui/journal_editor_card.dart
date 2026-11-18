import 'package:flutter/material.dart';

import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import '../domain/journal_draft.dart';
import '../state/journal_editor_controller.dart';
import 'journal_compact_action_button.dart';
import 'journal_status_banner.dart';

/// 按日日志正文卡：右上角文字保存、正文完整展开，底部留两行空白。
/// 保存沿用控制器的变动、日期窗口及提交状态限制。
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

    return CheerfulPanel(
      style: CheerfulPanelStyle.journalBody,
      child: PaperCard(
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
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: [
                  Expanded(child: Text('正文', style: text.dense)),
                  _buildSaveControl(context, controller),
                ],
              ),
              const SizedBox(height: AppSpace.xs),
              Theme(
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
                child: Semantics(
                  textField: true,
                  label: '正文',
                  child: TextField(
                    key: const Key('journal-body-field'),
                    controller: _body,
                    scrollController: _bodyScroll,
                    expands: false,
                    maxLines: null,
                    minLines: 1,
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
              SizedBox(
                height:
                    MediaQuery.textScalerOf(context)
                        .scale(text.body.fontSize!) *
                    (text.body.height ?? 1.4) *
                    2,
              ),
              if (bodyError != null) ...<Widget>[
                const SizedBox(height: AppSpace.xs),
                Text(
                  bodyError,
                  style: text.dense.copyWith(color: colors.danger),
                ),
              ],
              _buildFeedback(context),
            ],
          ),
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

  Widget _buildSaveControl(
    BuildContext context,
    JournalEditorController controller,
  ) {
    final bool enabled = controller.canSubmit;
    final bool busy = controller.isSubmitting;
    return Semantics(
      button: true,
      enabled: enabled,
      label: busy ? '正在保存日志' : '保存日志',
      onTap: enabled ? () => (widget.onSave ?? controller.submit)() : null,
      child: ExcludeSemantics(
        child: JournalCompactActionButton(
          key: const Key('journal-save-button'),
          label: busy ? '保存中…' : '保存',
          tooltip: busy
              ? '正在保存日志'
              : enabled
              ? '保存日志'
              : controller.hasDayRolledOver
              ? '已跨日，当前不可保存'
              : '没有需要保存的改动',
          onPressed: enabled
              ? () => (widget.onSave ?? controller.submit)()
              : null,
        ),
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
