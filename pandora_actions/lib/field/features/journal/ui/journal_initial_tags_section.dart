import 'package:flutter/material.dart';

import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import '../../annotations/annotation_repository.dart';
import '../../annotations/initial_tag_selector.dart';
import '../domain/journal_draft.dart';
import '../state/journal_editor_controller.dart';

/// 创建日志时的初始标签选择。
///
/// 只在 [JournalEditorController.canChooseInitialTags] 为真时出现：标签只随本次
/// 创建请求原子提交，不先保存日志再调用普通标记接口；不提供创建/改名/改色/删除
/// 标签定义的入口。更新已有日志或历史补写已保存后，本区不再渲染。
class JournalInitialTagsSection extends StatelessWidget {
  const JournalInitialTagsSection({
    super.key,
    required this.controller,
    this.repository,
  });

  final JournalEditorController controller;
  final AnnotationRepository? repository;

  @override
  Widget build(BuildContext context) {
    if (!controller.canChooseInitialTags) return const SizedBox.shrink();
    final String? fieldError = controller.fieldErrors[JournalField.initialTags];
    return CheerfulPanel(
      style: CheerfulPanelStyle.journalTags,
      child: PaperCard(
        key: const Key('journal-initial-tags'),
        padding: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const Text('初始标签'),
              const SizedBox(height: AppSpace.xs),
              InitialTagSelector(
                repository: repository,
                selected: controller.initialTags,
                onChanged: controller.setInitialTags,
                keyPrefix: 'journal-initial',
                enabled: !controller.isSubmitting,
                errorText: fieldError,
                emptyHint: '未选择初始标签',
                unavailableHint: '标签目录暂不可用，仍可保存日志。',
                dialogTitle: '选择初始标签',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
