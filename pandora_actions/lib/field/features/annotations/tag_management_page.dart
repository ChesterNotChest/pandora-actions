import 'package:flutter/material.dart';
import 'package:pandora_actions/core/auth/auth_session_controller.dart';
import 'package:pandora_actions/core/auth/session_gate.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import '../../navigation/field_page_dependencies.dart';
import 'annotation_repository.dart';
import 'annotation_sections.dart';
import 'tag_palette.dart';
import 'tag_colors.dart';

bool isTagFounder(String? position) =>
    position == 'FOUNDER' || position == '创始人';

/// 打开标签管理页。
///
/// 根 Navigator 的原生路由位于 FieldApp 的 [FieldPageDependenciesScope]
/// 之外。这里在 push 前捕获当前依赖并显式包住路由，否则页面读不到会话职位，
/// 创始人也会被误判成「不能管理标签」。
///
/// 原生路由还绕过了外壳的会话门与生命周期：退出或换账号时必须立即隐藏旧页，
/// 并关闭这条根路由，不能让上一个账号的标签管理页在新会话下复活。
Future<void> openTagManagement(BuildContext context) {
  final FieldPageDependencies dependencies = FieldPageDependencies.of(context);
  final AuthSessionController? session = dependencies.sessionController;
  return Navigator.of(context, rootNavigator: true).push<void>(
    MaterialPageRoute(
      builder: (_) {
        final Widget page = FieldPageDependenciesScope(
          dependencies: dependencies,
          child: const TagManagementPage(),
        );
        return session == null
            ? page
            : _TagSessionBoundRoute(
                controller: session,
                child: SessionGate(controller: session, child: page),
              );
      },
    ),
  );
}

/// 根路由的会话边界：退出、会话失效或换账号时关闭当前 route。
///
/// 与员工端其他根路由的边界同义；标签 feature 不跨目录引用 home 的实现。
class _TagSessionBoundRoute extends StatefulWidget {
  const _TagSessionBoundRoute({required this.controller, required this.child});

  final AuthSessionController controller;
  final Widget child;

  @override
  State<_TagSessionBoundRoute> createState() => _TagSessionBoundRouteState();
}

class _TagSessionBoundRouteState extends State<_TagSessionBoundRoute> {
  String? _initialUserId;
  bool _scheduled = false;
  bool _closing = false;

  String? get _userId => widget.controller.state.session?.user.id;

  @override
  void initState() {
    super.initState();
    _initialUserId = _userId;
    widget.controller.addListener(_onSessionChanged);
  }

  void _onSessionChanged() {
    if (!mounted || _scheduled) return;
    final String? current = _userId;
    if (current != null && current == _initialUserId) return;
    // 先在同一次通知里撤掉旧内容，再在下一帧关闭 route。即使退出后立刻
    // 换账号登录，旧账号的标签页也不会在新会话下短暂复活。
    setState(() => _closing = true);
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final NavigatorState navigator = Navigator.of(
        context,
        rootNavigator: true,
      );
      if (navigator.canPop()) {
        navigator.popUntil((route) => route.isFirst);
      }
    });
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onSessionChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _closing ? const SizedBox.shrink() : widget.child;
}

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
      // 保存中由 _TagEditor 的 PopScope 同时阻断系统返回；遮罩也不能关闭。
      barrierDismissible: false,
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
    var deleted = false;
    try {
      await _repository!.deleteTag(tag.id);
      deleted = true;
    } catch (error) {
      if (mounted) setState(() => _error = annotationFailure(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    if (!deleted || !mounted) return;
    // 删除会让后续页整体前移；只移除本地条目会把原下一页的首条挤出当前
    // 分页窗口，且游标仍指向旧 offset。重载第 0 页并重置游标，避免漏标签。
    setState(() {
      _items.removeWhere((t) => t.id == tag.id);
      _page = -1;
      _last = false;
    });
    await _load(reset: true);
  }

  @override
  Widget build(BuildContext context) => FieldPageFrame(
    artMotif: CheerfulMotif.journal,
    header: PageHeader(
      contextLabel: '标签管理',
      showBack: true,
      onBack: () => Navigator.of(context).pop(),
      showActionLabels: true,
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
                    trailing: PaperIconButton(
                      glyph: PaperGlyph.remove,
                      semanticLabel: '删除标签',
                      label: '移除',
                      tooltip: '删除标签',
                      enabled: !_busy,
                      onPressed: () => _delete(tag),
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
  late String? _hex = widget.tag?.hex.toUpperCase();
  bool _busy = false;
  String? _error;

  Future<void> _save() async {
    if (_busy || _hex == null) return;
    if (_name.text.trim().isEmpty || _name.text.trim().length > 1000000) {
      setState(() => _error = '名称须为 1 至 1000000 字符。');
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
        _hex!,
      );
      if (mounted) Navigator.pop(context, saved);
    } catch (error) {
      if (mounted) setState(() => _error = annotationFailure(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.colors(context);
    final selectedColor = _hex == null ? null : TagColors.parse(_hex!);
    final selectedName = tagPalette
        .where((color) => color.hex == _hex)
        .firstOrNull
        ?.name;
    return PopScope(
      canPop: !_busy,
      child: AlertDialog(
        title: Text(widget.tag == null ? '新建标签' : '编辑标签'),
        content: SizedBox(
          width: 320,
          child: SingleChildScrollView(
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
                const SizedBox(height: AppSpace.md),
                const Text('选择颜色'),
                const SizedBox(height: AppSpace.sm),
                GridView.builder(
                  key: const Key('tag-fixed-palette'),
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 4,
                    crossAxisSpacing: 4,
                    mainAxisSpacing: 6,
                    mainAxisExtent:
                        52 + MediaQuery.textScalerOf(context).scale(12) * 1.4,
                  ),
                  itemCount: tagPalette.length,
                  itemBuilder: (context, index) {
                    final color = tagPalette[index];
                    final selected = color.hex == _hex;
                    return Semantics(
                      button: true,
                      selected: selected,
                      label: '${color.name}${selected ? '，已选择' : ''}',
                      child: Tooltip(
                        message: color.name,
                        child: InkWell(
                          key: ValueKey('tag-color-${color.hex}'),
                          onTap: _busy
                              ? null
                              : () => setState(() => _hex = color.hex),
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(10),
                              color: selected
                                  ? colors.sky.withValues(alpha: .35)
                                  : null,
                              border: Border.all(
                                color: selected ? colors.ink : colors.hairline,
                                width: selected ? 2 : 1,
                              ),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Container(
                                  width: 28,
                                  height: 28,
                                  decoration: BoxDecoration(
                                    color: TagColors.parse(color.hex),
                                    shape: BoxShape.circle,
                                  ),
                                  child: selected
                                      ? const Center(
                                          child: CheerfulMaterialIcon(
                                            Icons.check,
                                            size: 18,
                                            color: Colors.white,
                                          ),
                                        )
                                      : null,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  color.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: AppSpace.md),
                Container(
                  key: const Key('tag-color-preview'),
                  padding: const EdgeInsets.all(AppSpace.sm),
                  decoration: BoxDecoration(
                    color:
                        selectedColor?.withValues(alpha: .16) ?? colors.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: colors.hairline),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _name.text.trim().isEmpty ? '标签预览' : _name.text.trim(),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        _hex == null
                            ? '请选择一种颜色'
                            : selectedName ?? '当前颜色（选择色块后替换）',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: AppSpace.sm),
                  Text(_error!, style: TextStyle(color: colors.danger)),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _busy ? null : () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: _busy || _hex == null || _name.text.trim().isEmpty
                ? null
                : _save,
            child: Text(
              _busy
                  ? '保存中…'
                  : widget.tag == null
                  ? '创建'
                  : '保存',
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }
}
