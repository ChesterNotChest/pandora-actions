import 'package:flutter/material.dart';

import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import '../../annotations/annotation_repository.dart';
import '../../annotations/annotation_sections.dart';
import '../domain/journal_draft.dart';
import '../state/journal_editor_controller.dart';

/// 创建日志时的初始标签选择。
///
/// 只在 [JournalEditorController.canChooseInitialTags] 为真时出现：标签只随本次
/// 创建请求原子提交，不先保存日志再调用普通标记接口；不提供创建/改名/改色/删除
/// 标签定义的入口。更新已有日志或历史补写已保存后，本区不再渲染。
class JournalInitialTagsSection extends StatefulWidget {
  const JournalInitialTagsSection({
    super.key,
    required this.controller,
    this.repository,
  });

  final JournalEditorController controller;
  final AnnotationRepository? repository;

  @override
  State<JournalInitialTagsSection> createState() =>
      _JournalInitialTagsSectionState();
}

class _JournalInitialTagsSectionState extends State<JournalInitialTagsSection> {
  List<TagLabel> _available = const <TagLabel>[];
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadTags();
  }

  @override
  void didUpdateWidget(covariant JournalInitialTagsSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.repository, widget.repository)) _loadTags();
  }

  Future<void> _loadTags() async {
    final AnnotationRepository? repository = widget.repository;
    if (repository == null) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    final List<TagLabel> collected = <TagLabel>[];
    try {
      for (int page = 0; page < 10; page++) {
        final AnnotationPage<TagLabel> result = await repository.tags(page);
        collected.addAll(result.items);
        if (result.last) break;
      }
      if (!mounted) return;
      // 同一标签 id 只保留一次；顺序以服务端目录顺序为准。
      final Set<int> seen = <int>{};
      setState(() {
        _available = List<TagLabel>.unmodifiable(
          collected.where((TagLabel tag) => seen.add(tag.id)),
        );
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = annotationFailure(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _choose() async {
    if (_loading || _error != null) return;
    final List<TagLabel>? selected = await showDialog<List<TagLabel>>(
      context: context,
      builder: (_) => _InitialTagPickerDialog(
        available: _available,
        initial: widget.controller.initialTags,
      ),
    );
    if (selected == null || !mounted) return;
    widget.controller.setInitialTags(selected);
  }

  @override
  Widget build(BuildContext context) {
    final JournalEditorController controller = widget.controller;
    if (!controller.canChooseInitialTags) return const SizedBox.shrink();
    final AppColors colors = AppTheme.colors(context);
    final String? fieldError = controller.fieldErrors[JournalField.initialTags];
    return PaperCard(
      key: const Key('journal-initial-tags'),
      padding: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            const Text('初始标签'),
            const SizedBox(height: AppSpace.xs),
            if (widget.repository == null)
              Text('标签目录暂不可用，仍可保存日志。', style: TextStyle(color: colors.inkMuted))
            else if (_loading)
              const LinearProgressIndicator()
            else if (_error != null) ...<Widget>[
              Text(_error!, style: TextStyle(color: colors.danger)),
              TextButton(
                key: const Key('journal-initial-tags-retry'),
                onPressed: _loadTags,
                child: const Text('重试读取标签'),
              ),
            ] else ...<Widget>[
              if (controller.initialTags.isEmpty)
                Text('未选择初始标签', style: TextStyle(color: colors.inkMuted)),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: <Widget>[
                  for (final TagLabel tag in controller.initialTags)
                    InputChip(
                      key: ValueKey('journal-initial-tag-selected-${tag.id}'),
                      label: Text(tag.content),
                      avatar: CircleAvatar(
                        backgroundColor: tagColor(tag.hex),
                        radius: 8,
                      ),
                      onDeleted: controller.isSubmitting
                          ? null
                          : () => controller.removeInitialTag(tag.id),
                    ),
                ],
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  key: const Key('journal-initial-tags-choose'),
                  onPressed: controller.isSubmitting ? null : _choose,
                  icon: const PaperIcon(PaperGlyph.list),
                  label: const Text('选择已有标签'),
                ),
              ),
            ],
            if (fieldError != null) ...<Widget>[
              const SizedBox(height: AppSpace.xxs),
              Text(fieldError, style: TextStyle(color: colors.danger)),
            ],
          ],
        ),
      ),
    );
  }
}

class _InitialTagPickerDialog extends StatefulWidget {
  const _InitialTagPickerDialog({
    required this.available,
    required this.initial,
  });

  final List<TagLabel> available;
  final List<TagLabel> initial;

  @override
  State<_InitialTagPickerDialog> createState() =>
      _InitialTagPickerDialogState();
}

class _InitialTagPickerDialogState extends State<_InitialTagPickerDialog> {
  late List<TagLabel> _selected = List<TagLabel>.of(widget.initial);

  bool _isSelected(TagLabel tag) =>
      _selected.any((TagLabel selected) => selected.id == tag.id);

  void _toggle(TagLabel tag) {
    setState(() {
      if (_isSelected(tag)) {
        _selected = _selected
            .where((TagLabel selected) => selected.id != tag.id)
            .toList(growable: false);
      } else {
        _selected = <TagLabel>[..._selected, tag];
      }
    });
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('选择初始标签'),
    content: SizedBox(
      width: 360,
      child: widget.available.isEmpty
          ? const Text('暂无可用标签')
          : ListView(
              shrinkWrap: true,
              children: <Widget>[
                for (final TagLabel tag in widget.available)
                  CheckboxListTile(
                    key: ValueKey('journal-initial-tag-choice-${tag.id}'),
                    value: _isSelected(tag),
                    onChanged: (_) => _toggle(tag),
                    title: Text(tag.content),
                    secondary: CircleAvatar(
                      backgroundColor: tagColor(tag.hex),
                      radius: 10,
                    ),
                    controlAffinity: ListTileControlAffinity.leading,
                  ),
              ],
            ),
    ),
    actions: <Widget>[
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('取消'),
      ),
      TextButton(
        key: const Key('journal-initial-tags-confirm'),
        onPressed: () => Navigator.of(context).pop(_selected),
        child: const Text('确认选择'),
      ),
    ],
  );
}
