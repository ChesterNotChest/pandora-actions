import '../../../core/theme/app_theme.dart';

import 'package:flutter/material.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';

import 'tag_labels.dart';
import '../../navigation/field_page_dependencies.dart';
import 'annotation_repository.dart';
import 'tag_drag_item.dart';

/// 附属操作从当前会话的数据源取端口，与目标正文/草稿各自维护状态。
class CommentSection extends StatefulWidget {
  const CommentSection({
    super.key,
    required this.type,
    required this.targetId,
    this.repository,
    this.refreshToken,
    this.focusCommentId,
  });
  final AnnotationTarget type;
  final int targetId;
  final AnnotationRepository? repository;
  final Object? refreshToken;
  final int? focusCommentId;
  @override
  State<CommentSection> createState() => _CommentSectionState();
}

class _CommentSectionState extends State<CommentSection> {
  final TextEditingController _input = TextEditingController();
  AnnotationRepository? _repository;
  final List<TargetComment> _items = [];
  final _focusKey = GlobalKey();
  bool _focusPositioned = false;
  TargetComment? _posted;
  String? _error;
  bool _loading = false, _writing = false, _last = false;
  int _page = 0, _generation = 0, _resourceEpoch = 0;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final repo =
        widget.repository ??
        FieldPageDependencies.of(context).dataSources?.annotationRepository;
    if (!identical(repo, _repository)) {
      _resourceEpoch++;
      _repository = repo;
      _load(reset: true);
    }
  }

  @override
  void didUpdateWidget(CommentSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.targetId != widget.targetId ||
        oldWidget.type != widget.type) {
      _resourceEpoch++;
      _focusPositioned = false;
      _input.clear();
      _posted = null;
      _writing = false;
      _load(reset: true);
    } else if (!identical(oldWidget.refreshToken, widget.refreshToken)) {
      _load(reset: true);
    }
  }

  Future<void> _load({bool reset = false}) async {
    final repo = _repository;
    if (repo == null || (_loading && !reset)) return;
    final generation = ++_generation;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = reset ? 0 : _page + 1;
      final result = await repo.comments(widget.type, widget.targetId, page);
      if (!mounted || generation != _generation) return;
      setState(() {
        if (reset) _items.clear();
        final ids = _items.map((c) => c.id).toSet();
        _items.addAll(result.items.where((c) => ids.add(c.id)));
        if (_items.any((c) => c.id == _posted?.id)) _posted = null;
        _page = page;
        _last = result.last;
      });
      if (widget.focusCommentId != null && !_focusPositioned) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || generation != _generation) return;
          final target = _focusKey.currentContext;
          if (target != null) _focusPositioned = true;
          Scrollable.ensureVisible(
            target ?? context,
            alignment: .1,
            duration: const Duration(milliseconds: 250),
          );
        });
      }
    } catch (error) {
      if (mounted && generation == _generation) {
        setState(() => _error = annotationFailure(error));
      }
    } finally {
      if (mounted && generation == _generation) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _publish() async {
    final repo = _repository;
    final body = _input.text.trim();
    if (repo == null || _writing || body.isEmpty || body.length > 1000000) {
      return;
    }
    final generation = _resourceEpoch;
    setState(() {
      _writing = true;
      _error = null;
    });
    try {
      final saved = await repo.publish(widget.type, widget.targetId, body);
      if (!mounted || generation != _resourceEpoch) return;
      setState(() {
        _posted = saved;
        _input.clear();
      });
      await _load(reset: true);
    } catch (error) {
      if (!mounted || generation != _resourceEpoch) return;
      setState(
        () => _error =
            error is AppFailure &&
                (error.kind == FailureKind.network ||
                    error.kind == FailureKind.timeout)
            ? '发送结果未确认，请先刷新评论核对。'
            : annotationFailure(error),
      );
    } finally {
      if (mounted) setState(() => _writing = false);
    }
  }

  Widget _comment(TargetComment c) => Container(
    key: c.id == widget.focusCommentId ? _focusKey : null,
    padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
    decoration: c.id == widget.focusCommentId
        ? BoxDecoration(
            color: Theme.of(context).colorScheme.primaryContainer
                .withValues(alpha: .35),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Theme.of(context).colorScheme.outline),
          )
        : null,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (c.id == widget.focusCommentId)
          const Padding(
            padding: EdgeInsets.only(bottom: 6),
            child: Text('通知对应评论'),
          ),
        Text(
          '${c.author} · ${MaterialLocalizations.of(context).formatShortDate(c.createdAt.toLocal())}',
        ),
        SelectableText(c.body),
      ],
    ),
  );
  Widget _focusNavigation() {
    if (widget.focusCommentId == null ||
        _items.any((c) => c.id == widget.focusCommentId) ||
        _loading) {
      return const SizedBox.shrink();
    }
    return _last
        ? const Text('通知对应的评论当前不可用。')
        : TextButton(
            onPressed: _writing ? null : _load,
            child: const Text('继续定位通知评论'),
          );
  }

  @override
  Widget build(BuildContext context) {
    if (_repository == null) return const SizedBox.shrink();
    if (widget.type == AnnotationTarget.journal) {
      return _buildJournalComments(context);
    }
    return PaperCard(
      padding: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('评论'),
            if (_posted != null) ...[const Text('已发表'), _comment(_posted!)],
            for (final c in _items) _comment(c),
            if (_items.isEmpty &&
                !_loading &&
                _error == null &&
                _posted == null)
              const Text('暂无评论'),
            _focusNavigation(),
            if (_error != null) Text(_error!),
            Row(
              children: [
                TextButton(
                  onPressed: _loading || _writing
                      ? null
                      : () => _load(reset: true),
                  child: const Text('刷新评论'),
                ),
                if (!_last && _items.isNotEmpty)
                  TextButton(
                    onPressed: _loading || _writing ? null : _load,
                    child: const Text('更多评论'),
                  ),
              ],
            ),
            TextField(
              controller: _input,
              enabled: !_writing,
              minLines: 1,
              maxLines: 5,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: '写评论',
                counterText: '${_input.text.length}/1000000',
                errorText: _input.text.length > 1000000
                    ? '评论最多 1000000 字符'
                    : null,
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed:
                    _writing ||
                        _input.text.trim().isEmpty ||
                        _input.text.trim().length > 1000000
                    ? null
                    : _publish,
                child: Text(_writing ? '提交中…' : '发表评论'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildJournalComments(BuildContext context) {
    final comments = _items;
    return PaperCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(child: Text('评论区')),
              PaperIconButton(
                glyph: PaperGlyph.refreshHint,
                semanticLabel: '刷新评论',
                label: '刷新',
                tooltip: '刷新评论',
                onPressed: _loading || _writing
                    ? null
                    : () => _load(reset: true),
              ),
            ],
          ),
          if (_posted != null) ...[
            const Text('已发表'),
            _comment(_posted!),
            if (comments.isNotEmpty)
              Divider(
                height: 17,
                thickness: .5,
                color: CheerfulSkin.enabled(context)
                    ? AppTheme.colors(context).hairline
                    : const Color(0xFFD0D0D0),
              ),
          ],
          for (var index = 0; index < comments.length; index++) ...[
            if (index > 0)
              Divider(
                height: 17,
                thickness: .5,
                color: CheerfulSkin.enabled(context)
                    ? AppTheme.colors(context).hairline
                    : const Color(0xFFD0D0D0),
              ),
            _comment(comments[index]),
          ],
          if (comments.isEmpty &&
              _posted == null &&
              !_loading &&
              _error == null)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text('暂无评论'),
            ),
          _focusNavigation(),
          if (_error != null) Text(_error!),
          if (!_last && _items.isNotEmpty)
            TextButton(
              onPressed: _loading || _writing ? null : _load,
              child: const Text('更多评论'),
            ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.fromLTRB(12, 12, 8, 0),
            decoration: BoxDecoration(
              border: Border.all(color: Theme.of(context).colorScheme.outline),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  key: const Key('journal-comment-input'),
                  controller: _input,
                  enabled: !_writing,
                  minLines: 2,
                  maxLines: 5,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    hintText: '写评论',
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    disabledBorder: InputBorder.none,
                    filled: false,
                    isDense: true,
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
                if (_input.text.length > 1000000) const Text('评论最多 1000000 字符'),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(
                      '${_input.text.length}/1000000',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(width: 12),
                    TextButton(
                      onPressed:
                          _writing ||
                              _input.text.trim().isEmpty ||
                              _input.text.trim().length > 1000000
                          ? null
                          : _publish,
                      child: Text(_writing ? '提交中…' : '发表'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _generation++;
    _input.dispose();
    super.dispose();
  }
}

class TargetTagSection extends StatefulWidget {
  const TargetTagSection({
    super.key,
    required this.type,
    required this.targetId,
    this.repository,
    this.refreshToken,
    this.onChanged,
    this.allowEditing = true,
    this.embedded = false,
  });
  final AnnotationTarget type;
  final int targetId;
  final AnnotationRepository? repository;
  final Object? refreshToken;
  final VoidCallback? onChanged;

  /// 宿主是否允许按业务日期/归属展示普通标签增删入口。
  ///
  /// 服务端返回的编辑资格仍是最终判据；本标记只能再收紧，不能放宽：日志全文
  /// 对历史或他人的日志传 false，即使旧服务端误报 editable=true 也不出现入口。
  final bool allowEditing;

  /// 嵌入宿主卡片时只返回标签内容，不再套一层 [PaperCard]。
  ///
  /// 标签自身的加载、编辑资格、保存与错误恢复逻辑保持不变；默认 `false`
  /// 维持所有既有调用点的独立卡片外观。
  final bool embedded;
  @override
  State<TargetTagSection> createState() => _TargetTagSectionState();
}

class _TargetTagSectionState extends State<TargetTagSection> {
  AnnotationRepository? _repository;
  List<TagLabel> _selected = [];
  bool _editable = false, _busy = false;
  String? _error;
  int _generation = 0;

  Future<void> _reorder(List<TagLabel> order) async {
    final repository = _repository;
    if (!_editable || _busy || repository is! TargetTagOrderRepository) return;
    final generation = _generation;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final tags = await (repository as TargetTagOrderRepository).reorder(
        widget.type,
        widget.targetId,
        order.map((tag) => tag.id).toList(),
      );
      if (!mounted || generation != _generation) return;
      setState(() => _selected = tags);
      widget.onChanged?.call();
    } catch (error) {
      if (mounted && generation == _generation) {
        setState(() => _error = annotationFailure(error));
      }
    } finally {
      if (mounted && generation == _generation) setState(() => _busy = false);
    }
  }

  Widget _dragItem(TagLabel tag, Widget child) => TagDragItem(
    tag: tag,
    selected: _selected,
    onReordered: _editable && !_busy && _repository is TargetTagOrderRepository
        ? _reorder
        : null,
    child: child,
  );
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final repo =
        widget.repository ??
        FieldPageDependencies.of(context).dataSources?.annotationRepository;
    if (!identical(repo, _repository)) {
      _repository = repo;
      _load();
    }
  }

  @override
  void didUpdateWidget(TargetTagSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.targetId != widget.targetId ||
        oldWidget.type != widget.type ||
        oldWidget.allowEditing != widget.allowEditing ||
        !identical(oldWidget.refreshToken, widget.refreshToken)) {
      _load();
    }
  }

  Future<void> _load() async {
    if (_repository == null) return;
    final generation = ++_generation;
    setState(() {
      _busy = true;
      _editable = false;
      _selected = [];
      _error = null;
    });
    try {
      final selected = await _repository!.selected(
        widget.type,
        widget.targetId,
      );
      if (!mounted || generation != _generation) return;
      setState(() => _selected = selected);
      final editable = await _repository!.editable(
        widget.type,
        widget.targetId,
      );
      if (mounted && generation == _generation) {
        setState(() {
          _selected = selected;
          _editable = editable && widget.allowEditing;
        });
      }
    } catch (error) {
      if (mounted && generation == _generation) {
        setState(() {
          _error = annotationFailure(error);
          if (error is AppFailure &&
              (error.kind == FailureKind.unauthorized ||
                  error.kind == FailureKind.forbidden ||
                  error.kind == FailureKind.notFound)) {
            _selected = [];
          }
        });
      }
    } finally {
      if (mounted && generation == _generation) setState(() => _busy = false);
    }
  }

  Future<void> _choose() async {
    final tag = await Navigator.of(context).push<TagLabel>(
      MaterialPageRoute(
        builder: (_) => TagPickerPage(
          repository: _repository!,
          selectedIds: _selected.map((t) => t.id).toSet(),
        ),
      ),
    );
    if (tag != null && mounted) await _mark(tag, true);
  }

  Future<void> _mark(TagLabel tag, bool add) async {
    if (_busy) return;
    final generation = _generation;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final selected = await _repository!.mark(
        widget.type,
        widget.targetId,
        tag.id,
        add,
      );
      if (mounted && generation == _generation) {
        setState(() => _selected = selected);
        widget.onChanged?.call();
      }
    } catch (error) {
      if (mounted && generation == _generation) {
        setState(() => _error = annotationFailure(error));
      }
    } finally {
      if (mounted && generation == _generation) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_repository == null) return const SizedBox.shrink();
    final Widget content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(child: Text('标签')),
            if (_editable && widget.type == AnnotationTarget.journal)
              PaperIconButton(
                glyph: PaperGlyph.plus,
                semanticLabel: '添加标签',
                label: '添加',
                tooltip: '添加标签',
                onPressed: _busy ? null : _choose,
              ),
          ],
        ),
        if (!_busy && _error == null && _selected.isEmpty) const Text('暂无标签'),
        if (widget.type == AnnotationTarget.journal)
          LayoutBuilder(
            builder: (context, constraints) {
              final width = (constraints.maxWidth - 8) / 2;
              return Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final tag in _selected)
                    _dragItem(tag, _journalTagChip(tag, width)),
                ],
              );
            },
          )
        else
          Wrap(
            spacing: 8,
            children: [
              for (final tag in _selected)
                _dragItem(
                  tag,
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Flexible(child: TagLabels(tags: [tag])),
                      if (_editable)
                        PaperIconButton(
                          glyph: PaperGlyph.remove,
                          semanticLabel: '移除标签 ${tag.content}',
                          label: '移除',
                          tooltip: '移除标签 ${tag.content}',
                          size: 18,
                          hitSize: 40,
                          enabled: !_busy,
                          onPressed: () => _mark(tag, false),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        if (_error != null) Text(_error!),
        if (_editable && widget.type != AnnotationTarget.journal)
          TextButton(
            onPressed: _busy ? null : _choose,
            child: const Text('选择标签'),
          ),
        if (_error != null)
          TextButton(
            onPressed: _busy ? null : _load,
            child: const Text('重新读取标签'),
          ),
      ],
    );
    if (widget.embedded) return content;
    return PaperCard(
      padding: EdgeInsets.zero,
      child: Padding(padding: const EdgeInsets.all(16), child: content),
    );
  }

  Widget _journalTagChip(TagLabel tag, double width) {
    final color = tagColor(tag.hex);
    return Container(
      key: ValueKey('journal-tag-${tag.id}'),
      width: width,
      constraints: const BoxConstraints(minHeight: 44),
      padding: EdgeInsets.only(left: 12, right: _editable ? 2 : 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .12),
        border: Border.all(color: color.withValues(alpha: .5)),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        children: [
          Icon(Icons.circle, size: 10, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Tooltip(
              message: tag.content,
              triggerMode: _editable && _repository is TargetTagOrderRepository
                  ? TooltipTriggerMode.manual
                  : null,
              child: Text(
                tag.content,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
          if (_editable)
            PaperIconButton(
              glyph: PaperGlyph.remove,
              semanticLabel: '移除标签 ${tag.content}',
              label: '移除',
              tooltip: '移除标签 ${tag.content}',
              size: 18,
              hitSize: 40,
              enabled: !_busy,
              onPressed: () => _mark(tag, false),
            ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _generation++;
    super.dispose();
  }
}

Color tagColor(String hex) => Color(
  int.tryParse('FF${hex.replaceFirst('#', '')}', radix: 16) ?? 0xFF999999,
);

class TagPickerPage extends StatefulWidget {
  const TagPickerPage({
    super.key,
    required this.repository,
    required this.selectedIds,
  });
  final AnnotationRepository repository;
  final Set<int> selectedIds;
  @override
  State<TagPickerPage> createState() => _TagPickerPageState();
}

class _TagPickerPageState extends State<TagPickerPage> {
  final List<TagLabel> _items = [];
  int _page = -1;
  bool _busy = false, _last = false;
  String? _error;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (_busy || _last) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await widget.repository.tags(_page + 1);
      if (mounted) {
        setState(() {
          _items.addAll(result.items);
          _page++;
          _last = result.last;
        });
      }
    } catch (error) {
      if (mounted) setState(() => _error = annotationFailure(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => FieldPageFrame(
    artMotif: CheerfulMotif.journal,
    header: PageHeader(
      contextLabel: '选择标签',
      showBack: true,
      onBack: () => Navigator.of(context).pop(),
      showActionLabels: true,
    ),
    child: Material(
      type: MaterialType.transparency,
      child: ListView(
        children: [
          for (final tag in _items)
            ListTile(
              title: Text(tag.content),
              leading: CircleAvatar(backgroundColor: tagColor(tag.hex)),
              enabled: !widget.selectedIds.contains(tag.id),
              onTap: () => Navigator.pop(context, tag),
            ),
          if (_items.isEmpty && !_busy && _error == null)
            const ListTile(title: Text('暂无标签')),
          if (_error != null) ListTile(title: Text(_error!)),
          if (!_last)
            TextButton(
              onPressed: _busy ? null : _load,
              child: const Text('加载标签'),
            ),
        ],
      ),
    ),
  );
}
