import 'package:flutter/material.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import '../../navigation/field_page_dependencies.dart';
import 'annotation_repository.dart';
import 'annotation_sections.dart';

bool isTagFounder(String? position) =>
    position == 'FOUNDER' || position == '创始人';

class TagManagementPage extends StatefulWidget {
  const TagManagementPage({super.key, this.repository});
  final AnnotationRepository? repository;
  @override
  State<TagManagementPage> createState() => _TagManagementPageState();
}

class _TagManagementPageState extends State<TagManagementPage> {
  AnnotationRepository? _repository;
  final List<TagLabel> _items = [];
  bool _busy = false, _last = false, _allowed = false;
  int _page = -1, _generation = 0;
  String? _error;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final deps = FieldPageDependencies.of(context);
    final allowed = isTagFounder(deps.user?.positionName);
    final repo = widget.repository ?? deps.dataSources?.annotationRepository;
    if (allowed != _allowed || !identical(repo, _repository)) {
      _allowed = allowed;
      _repository = repo;
      _generation++;
      _items.clear();
      _page = -1;
      _last = false;
      _busy = false;
      if (allowed) _load();
    }
  }

  Future<void> _load({bool reset = false}) async {
    if (!_allowed || _repository == null || _busy || (_last && !reset)) return;
    final generation = _generation;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final next = reset ? 0 : _page + 1;
      final result = await _repository!.tags(next);
      if (mounted && generation == _generation) {
        setState(() {
          if (reset) {
            _items.clear();
          }
          _items.addAll(result.items);
          _page = next;
          _last = result.last;
        });
      }
    } catch (error) {
      if (mounted && generation == _generation) {
        setState(() => _error = annotationFailure(error));
      }
    } finally {
      if (mounted && generation == _generation) setState(() => _busy = false);
    }
  }

  Future<void> _edit([TagLabel? tag]) async {
    final saved = await showDialog<TagLabel>(
      context: context,
      builder: (context) => _TagEditor(repository: _repository!, tag: tag),
    );
    if (saved != null && mounted && _allowed) {
      setState(() {
        final index = _items.indexWhere((t) => t.id == saved.id);
        if (index >= 0) _items[index] = saved;
      });
      await _load(reset: true);
    }
  }

  Future<void> _delete(TagLabel tag) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('删除标签“${tag.content}”？'),
        content: const Text('将解除所有任务与日志的此标签标记，保留任务与日志内容。'),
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
    if (confirmed != true || !mounted || !_allowed || _busy) return;
    setState(() => _busy = true);
    try {
      await _repository!.deleteTag(tag.id);
      if (mounted) setState(() => _items.removeWhere((t) => t.id == tag.id));
    } catch (error) {
      if (mounted) setState(() => _error = annotationFailure(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => FieldPageFrame(
    header: PageHeader(
      contextLabel: '标签管理',
      showBack: true,
      onBack: () => Navigator.of(context).pop(),
    ),
    onRefresh: () => _load(reset: true),
    child: !_allowed
        ? const Center(child: Text('当前账号不能管理标签。'))
        : _repository == null
        ? const Center(child: Text('标签服务暂不可用。'))
        : Material(
            type: MaterialType.transparency,
            child: ListView(
              children: [
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: _busy ? null : () => _edit(),
                    child: const Text('新建标签'),
                  ),
                ),
                if (_busy) const LinearProgressIndicator(),
                if (_error != null)
                  ListTile(
                    title: Text(_error!),
                    trailing: TextButton(
                      onPressed: _busy ? null : () => _load(reset: true),
                      child: const Text('重试'),
                    ),
                  ),
                if (_items.isEmpty && !_busy && _error == null)
                  const ListTile(title: Text('暂无标签')),
                for (final tag in _items)
                  ListTile(
                    leading: CircleAvatar(backgroundColor: tagColor(tag.hex)),
                    title: Text(tag.content),
                    subtitle: Text(tag.hex),
                    onTap: _busy ? null : () => _edit(tag),
                    trailing: IconButton(
                      tooltip: '删除标签',
                      onPressed: _busy ? null : () => _delete(tag),
                      icon: const PaperIcon(PaperGlyph.remove),
                    ),
                  ),
                if (!_last && _items.isNotEmpty)
                  TextButton(
                    onPressed: _busy ? null : _load,
                    child: const Text('更多标签'),
                  ),
              ],
            ),
          ),
  );
  @override
  void dispose() {
    _generation++;
    super.dispose();
  }
}

class _TagEditor extends StatefulWidget {
  const _TagEditor({required this.repository, this.tag});
  final AnnotationRepository repository;
  final TagLabel? tag;
  @override
  State<_TagEditor> createState() => _TagEditorState();
}

class _TagEditorState extends State<_TagEditor> {
  late final TextEditingController _name = TextEditingController(
    text: widget.tag?.content ?? '',
  );
  late final TextEditingController _hex = TextEditingController(
    text: widget.tag?.hex ?? '#80A8D0',
  );
  bool _busy = false;
  String? _error;
  Future<void> _save() async {
    if (_busy) return;
    if (_name.text.trim().isEmpty ||
        _name.text.trim().length > 1000000 ||
        !RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(_hex.text)) {
      setState(() => _error = '名称须为 1 至 1000000 字符，颜色采用 #RRGGBB。');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final saved = await widget.repository.saveTag(
        widget.tag?.id,
        _name.text.trim(),
        _hex.text.toUpperCase(),
      );
      if (mounted) Navigator.pop(context, saved);
    } catch (error) {
      if (mounted) setState(() => _error = annotationFailure(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _channel(int index, double value) {
    final color = tagColor(_hex.text);
    final channels = [
      (color.r * 255).round(),
      (color.g * 255).round(),
      (color.b * 255).round(),
    ];
    channels[index] = value.round();
    _hex.text =
        '#${channels.map((c) => c.toRadixString(16).padLeft(2, '0')).join().toUpperCase()}';
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final color = tagColor(_hex.text);
    final channels = [
      (color.r * 255).round(),
      (color.g * 255).round(),
      (color.b * 255).round(),
    ];
    return AlertDialog(
      title: Text(widget.tag == null ? '新建标签' : '编辑标签'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _name,
              enabled: !_busy,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: '标签名称',
                counterText: '${_name.text.length}/1000000',
              ),
            ),
            TextField(
              controller: _hex,
              enabled: !_busy,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(labelText: '颜色 HEX'),
            ),
            Semantics(
              label: '标签颜色预览 ${_hex.text}',
              child: SizedBox(height: 32, child: ColoredBox(color: color)),
            ),
            for (int i = 0; i < 3; i++)
              Row(
                children: [
                  Text(['红', '绿', '蓝'][i]),
                  Expanded(
                    child: Slider(
                      value: channels[i].toDouble(),
                      min: 0,
                      max: 255,
                      divisions: 255,
                      label: '${channels[i]}',
                      semanticFormatterCallback: (v) =>
                          '${['红', '绿', '蓝'][i]} ${v.round()}',
                      onChanged: _busy ? null : (v) => _channel(i, v),
                    ),
                  ),
                ],
              ),
            if (_error != null) Text(_error!),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: const Text('取消'),
        ),
        TextButton(
          onPressed: _busy ? null : _save,
          child: Text(_busy ? '保存中…' : '保存'),
        ),
      ],
    );
  }

  @override
  void dispose() {
    _name.dispose();
    _hex.dispose();
    super.dispose();
  }
}
