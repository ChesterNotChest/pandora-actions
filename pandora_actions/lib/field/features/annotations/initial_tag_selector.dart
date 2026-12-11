import 'package:flutter/material.dart';

import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import 'annotation_repository.dart';
import 'tag_drag_item.dart';
import 'annotation_sections.dart';

/// 共享的「从已有标签目录多选」控件。
///
/// 只负责读取标签、呈现选择与移除、提交中禁用和读取失败重试；已选状态与保存
/// 仍由父级持有。日志创建与任务创建因此使用同一套标签目录与交互，但都 SHALL NOT
/// 在这里创建、改名、改色或删除标签定义。
class InitialTagSelector extends StatefulWidget {
  const InitialTagSelector({
    super.key,
    required this.repository,
    required this.selected,
    required this.onChanged,
    required this.keyPrefix,
    this.enabled = true,
    this.errorText,
    this.emptyHint = '未选择标签',
    this.unavailableHint = '标签目录暂不可用。',
    this.dialogTitle = '选择标签',
  });

  final AnnotationRepository? repository;
  final List<TagLabel> selected;
  final ValueChanged<List<TagLabel>> onChanged;

  /// 生成测试 key 的前缀，例如 `journal-initial` 生成
  /// `journal-initial-tag-selected-<id>`、`journal-initial-tags-choose`。
  final String keyPrefix;
  final bool enabled;
  final String? errorText;
  final String emptyHint;
  final String unavailableHint;
  final String dialogTitle;

  @override
  State<InitialTagSelector> createState() => _InitialTagSelectorState();
}

class _InitialTagSelectorState extends State<InitialTagSelector> {
  List<TagLabel> _available = const <TagLabel>[];
  bool _loading = false;
  String? _error;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _loadTags();
  }

  @override
  void didUpdateWidget(covariant InitialTagSelector oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.repository, widget.repository)) _loadTags();
  }

  Future<void> _loadTags() async {
    final AnnotationRepository? repository = widget.repository;
    final int generation = ++_generation;
    if (repository == null) {
      if (mounted) {
        setState(() {
          _available = const <TagLabel>[];
          _loading = false;
          _error = null;
        });
      }
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    final List<TagLabel> collected = <TagLabel>[];
    try {
      // 一直读到服务端明确标记 last，不能因固定页数上限静默漏掉后续标签。
      // 空页却仍声称有后续页属于分页契约异常：抛出失败并保留既有错误/重试入口，
      // 既不无限请求，也不把不完整目录伪装成完整目录。
      for (int page = 0; ; page++) {
        final AnnotationPage<TagLabel> result = await repository.tags(page);
        if (result.items.isEmpty && !result.last) {
          throw AppFailure.malformedResponse(
            message: '标签目录分页异常，请重试。',
            developerDetail: '标签目录第 $page 页为空但 last=false。',
          );
        }
        collected.addAll(result.items);
        if (result.last) break;
      }
      if (!mounted || generation != _generation) return;
      final Set<int> seen = <int>{};
      setState(() {
        _available = List<TagLabel>.unmodifiable(
          collected.where((TagLabel tag) => seen.add(tag.id)),
        );
      });
    } catch (error) {
      if (!mounted || generation != _generation) return;
      setState(() => _error = annotationFailure(error));
    } finally {
      if (mounted && generation == _generation) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _choose() async {
    if (!widget.enabled || _loading || _error != null) return;
    final List<TagLabel>? selected = await showDialog<List<TagLabel>>(
      context: context,
      builder: (_) => InitialTagPickerDialog(
        available: _available,
        initial: widget.selected,
        title: widget.dialogTitle,
        keyPrefix: widget.keyPrefix,
      ),
    );
    if (selected == null || !mounted) return;
    widget.onChanged(selected);
  }

  void _remove(int tagId) {
    if (!widget.enabled) return;
    widget.onChanged(
      widget.selected
          .where((TagLabel tag) => tag.id != tagId)
          .toList(growable: false),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (widget.repository == null)
          Text(widget.unavailableHint, style: TextStyle(color: colors.inkMuted))
        else if (_loading)
          const SizedBox(height: 24)
        else if (_error != null) ...<Widget>[
          Text(_error!, style: TextStyle(color: colors.danger)),
          TextButton(
            key: Key('${widget.keyPrefix}-tags-retry'),
            onPressed: widget.enabled ? _loadTags : null,
            child: const Text('重试读取标签'),
          ),
        ] else ...<Widget>[
          if (widget.selected.isEmpty)
            Text(widget.emptyHint, style: TextStyle(color: colors.inkMuted)),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: <Widget>[
              for (final TagLabel tag in widget.selected)
                TagDragItem(
                  tag: tag,
                  selected: widget.selected,
                  onReordered: widget.enabled ? widget.onChanged : null,
                  child: InputChip(
                    key: ValueKey('${widget.keyPrefix}-tag-selected-${tag.id}'),
                    label: Text(tag.content),
                    avatar: CircleAvatar(
                      backgroundColor: tagColor(tag.hex),
                      radius: 8,
                    ),
                    onDeleted: widget.enabled ? () => _remove(tag.id) : null,
                  ),
                ),
            ],
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              key: Key('${widget.keyPrefix}-tags-choose'),
              onPressed: widget.enabled ? _choose : null,
              icon: const PaperIcon(PaperGlyph.list),
              label: const Text('选择已有标签'),
            ),
          ),
        ],
        if (widget.errorText != null) ...<Widget>[
          const SizedBox(height: AppSpace.xxs),
          Text(
            widget.errorText!,
            key: Key('${widget.keyPrefix}-tags-error'),
            style: TextStyle(color: colors.danger),
          ),
        ],
      ],
    );
  }
}

class InitialTagPickerDialog extends StatefulWidget {
  const InitialTagPickerDialog({
    super.key,
    required this.available,
    required this.initial,
    this.title = '选择标签',
    this.keyPrefix = 'initial',
  });

  final List<TagLabel> available;
  final List<TagLabel> initial;
  final String title;
  final String keyPrefix;

  @override
  State<InitialTagPickerDialog> createState() => _InitialTagPickerDialogState();
}

class _InitialTagPickerDialogState extends State<InitialTagPickerDialog> {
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
    title: Text(widget.title),
    content: SizedBox(
      width: 360,
      child: widget.available.isEmpty
          ? const Text('暂无可用标签')
          : ListView(
              shrinkWrap: true,
              children: <Widget>[
                for (final TagLabel tag in widget.available)
                  CheckboxListTile(
                    key: ValueKey('${widget.keyPrefix}-tag-choice-${tag.id}'),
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
        key: Key('${widget.keyPrefix}-tags-confirm'),
        onPressed: () => Navigator.of(context).pop(_selected),
        child: const Text('确认选择'),
      ),
    ],
  );
}
