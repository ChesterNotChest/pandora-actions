import 'package:flutter/material.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';

import 'tag_labels.dart';
import '../../navigation/field_page_dependencies.dart';
import 'annotation_repository.dart';

/// 附属操作从当前会话的数据源取端口，与目标正文/草稿各自维护状态。
class CommentSection extends StatefulWidget {
  const CommentSection({
    super.key,
    required this.type,
    required this.targetId,
    this.repository,
    this.refreshToken,
  });
  final AnnotationTarget type;
  final int targetId;
  final AnnotationRepository? repository;
  final Object? refreshToken;
  @override
  State<CommentSection> createState() => _CommentSectionState();
}

class _CommentSectionState extends State<CommentSection> {
  final TextEditingController _input = TextEditingController();
  AnnotationRepository? _repository;
  final List<TargetComment> _items = [];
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

  Future<void> _delete(TargetComment comment) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('删除这条评论？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted || _writing) return;
    setState(() => _writing = true);
    try {
      await _repository!.deleteComment(comment.id);
      if (!mounted) return;
      setState(() {
        _items.removeWhere((c) => c.id == comment.id);
        if (_posted?.id == comment.id) _posted = null;
      });
      await _load(reset: true);
    } catch (error) {
      if (mounted) setState(() => _error = annotationFailure(error));
    } finally {
      if (mounted) setState(() => _writing = false);
    }
  }

  Widget _comment(TargetComment c) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${c.author} · ${MaterialLocalizations.of(context).formatShortDate(c.createdAt.toLocal())}',
        ),
        SelectableText(c.body),
        if (c.canDelete)
          TextButton(
            onPressed: _writing ? null : () => _delete(c),
            child: const Text('删除评论'),
          ),
      ],
    ),
  );
  @override
  Widget build(BuildContext context) {
    if (_repository == null) return const SizedBox.shrink();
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
            if (_loading) const LinearProgressIndicator(),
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
  @override
  State<TargetTagSection> createState() => _TargetTagSectionState();
}

class _TargetTagSectionState extends State<TargetTagSection> {
  AnnotationRepository? _repository;
  List<TagLabel> _selected = [];
  bool _editable = false, _busy = false;
  String? _error;
  int _generation = 0;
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
    return PaperCard(
      padding: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('标签'),
            if (!_busy && _error == null && _selected.isEmpty)
              const Text('暂无标签'),
            Wrap(
              spacing: 8,
              children: [
                for (final tag in _selected)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Flexible(child: TagLabels(tags: [tag])),
                      if (_editable)
                        IconButton(
                          tooltip: '移除标签 ${tag.content}',
                          onPressed: _busy ? null : () => _mark(tag, false),
                          icon: const Icon(Icons.close, size: 18),
                        ),
                    ],
                  ),
              ],
            ),
            if (_busy) const LinearProgressIndicator(),
            if (_error != null) Text(_error!),
            if (_editable)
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
        ),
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
    header: PageHeader(
      contextLabel: '选择标签',
      showBack: true,
      onBack: () => Navigator.of(context).pop(),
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
          if (_busy) const LinearProgressIndicator(),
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
