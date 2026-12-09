import 'dart:async';

import 'package:flutter/material.dart';
import 'package:pandora_actions/core/auth/auth_session_controller.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/runtime/runtime_scope.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/core/avatar/avatar_repository.dart';
import 'package:pandora_actions/core/avatar/user_avatar.dart';

import 'package:pandora_actions/core/people_lookup/people_lookup_repository.dart';

/// 共享根路由只接受只读端口和业务范围，不依赖某个功能页面。
Future<void> openPeopleLookup(
  BuildContext context, {
  required PeopleLookupRepository repository,
  PeopleLookupScope scope = PeopleLookupScope.directory,
  AuthSessionController? sessionController,
  ValueChanged<LookupPerson>? onPersonTap,
}) {
  final AvatarRepository? avatars = AvatarRepositoryScope.maybeOf(context);
  return Navigator.of(context, rootNavigator: true).push<void>(
    MaterialPageRoute(
      builder: (_) => _PeopleSessionBoundary(
        controller: sessionController,
        repository: repository,
        child: PeopleLookupPage(
          repository: repository,
          scope: scope,
          avatarRepository: avatars,
          onPersonTap: onPersonTap,
        ),
      ),
    ),
  );
}

/// 返回 null 表示取消，空集合表示明确确认清空。
Future<List<LookupPerson>?> showPeoplePicker(
  BuildContext context, {
  required PeopleLookupRepository repository,
  required List<LookupPerson> selected,
  PeopleLookupScope scope = const PeopleLookupScope(
    key: 'selection',
    requireBusinessAccess: false,
  ),
  bool multiple = true,
  String title = '选择职工',
  AuthSessionController? sessionController,
}) {
  final avatars = AvatarRepositoryScope.maybeOf(context);
  return Navigator.of(context, rootNavigator: true).push<List<LookupPerson>>(
    MaterialPageRoute(
      builder: (_) => _PeopleSessionBoundary(
        controller: sessionController ?? RuntimeScope.maybeOf(context)?.session,
        repository: repository,
        child: PeopleLookupPage(
          repository: repository,
          scope: scope,
          avatarRepository: avatars,
          selectionMode: true,
          multiple: multiple,
          initialSelected: selected,
          selectionTitle: title,
          onSelectionConfirmed: (people) =>
              Navigator.of(context, rootNavigator: true).pop(people),
        ),
      ),
    ),
  );
}

class PeopleLookupPage extends StatefulWidget {
  const PeopleLookupPage({
    super.key,
    required this.repository,
    this.scope = PeopleLookupScope.directory,
    this.avatarRepository,
    this.onPersonTap,
    this.selectionMode = false,
    this.multiple = true,
    this.initialSelected = const [],
    this.selectionTitle = '选择职工',
    this.onSelectionConfirmed,
  });
  final PeopleLookupRepository repository;
  final PeopleLookupScope scope;

  /// 统一认证头像端口；省略时由路由上方 scope 提供，仍没有则回退文字。
  final AvatarRepository? avatarRepository;

  /// 可选的人员点击回调；只在人员行触发，只传最小 [LookupPerson]。
  ///
  /// 未提供时人员行保持只读：没有 onTap、选中态或占位提示，也不产生虚假的
  /// 可点击无障碍文案。回调不是授权范围，目标数据仍由服务端判定。
  final ValueChanged<LookupPerson>? onPersonTap;
  final bool selectionMode;
  final bool multiple;
  final List<LookupPerson> initialSelected;
  final String selectionTitle;
  final ValueChanged<List<LookupPerson>>? onSelectionConfirmed;
  @override
  State<PeopleLookupPage> createState() => _PeopleLookupPageState();
}

class _PeopleFrame {
  _PeopleFrame(this.location);
  final PeopleLookupLocation location;
  String keyword = '';
  double offset = 0;
}

class _PeopleLookupPageState extends State<PeopleLookupPage> {
  final _frames = [_PeopleFrame(const PeopleLookupLocation.root())];
  final _search = TextEditingController();
  final _scroll = ScrollController();
  List<PeopleLookupRow> _rows = [];
  Timer? _debounce;
  int _generation = 0;
  bool _loading = true;
  String? _error;
  final Map<String, LookupPerson> _selected = {};
  _PeopleFrame get _frame => _frames.last;

  @override
  void initState() {
    super.initState();
    for (final person in widget.initialSelected) {
      if (!widget.multiple && _selected.isNotEmpty) break;
      _selected[person.id] = person;
    }
    scheduleMicrotask(_load);
  }

  @override
  void didUpdateWidget(covariant PeopleLookupPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.repository, widget.repository) ||
        oldWidget.scope != widget.scope) {
      _debounce?.cancel();
      _generation++;
      _frames
        ..clear()
        ..add(_PeopleFrame(const PeopleLookupLocation.root()));
      _search.clear();
      _rows = [];
      _error = null;
      scheduleMicrotask(_load);
    }
  }

  Future<void> _load() async {
    if (!mounted) return;
    final generation = ++_generation;
    final frame = _frame;
    setState(() {
      _loading = true;
      _error = null;
      _rows = [];
    });
    try {
      final rows = await widget.repository.load(
        frame.location,
        keyword: frame.keyword,
        scope: widget.scope,
      );
      if (!mounted || generation != _generation || frame != _frame) return;
      final unique = <String, PeopleLookupRow>{};
      for (final row in rows) {
        if (row.person == null || widget.scope.allows(row.person!.id)) {
          unique[row.key] = row;
        }
      }
      setState(() => _rows = List.unmodifiable(unique.values));
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && generation == _generation && _scroll.hasClients) {
          _scroll.jumpTo(
            frame.offset.clamp(0, _scroll.position.maxScrollExtent).toDouble(),
          );
        }
      });
    } catch (error) {
      if (mounted && generation == _generation) {
        setState(
          () => _error = error is AppFailure
              ? error.userMessage
              : '人员信息读取失败，请重试。',
        );
      }
    } finally {
      if (mounted && generation == _generation) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _refresh() async {
    _debounce?.cancel();
    widget.repository.invalidate();
    await _load();
  }

  void _searchChanged(String value) {
    _debounce?.cancel();
    _generation++;
    setState(() {
      _frame.keyword = value;
      _frame.offset = 0;
      _rows = [];
      _error = null;
      _loading = true;
    });
    _debounce = Timer(
      const Duration(milliseconds: 300),
      () => unawaited(_load()),
    );
  }

  void _go(PeopleLookupLocation location) {
    FocusScope.of(context).unfocus();
    _debounce?.cancel();
    _generation++;
    if (_scroll.hasClients) _frame.offset = _scroll.offset;
    setState(() {
      _frames.add(_PeopleFrame(location));
      _search.clear();
    });
    unawaited(_load());
  }

  void _back() {
    FocusScope.of(context).unfocus();
    if (_frames.length == 1) {
      // 根帧才是真正离开查找页；用 maybePop 避免无栈可弹时断言失败。
      Navigator.of(context).maybePop();
      return;
    }
    _goToFrame(_frames.length - 2);
  }

  void _goToFrame(int index) {
    if (index < 0 || index >= _frames.length - 1) return;
    FocusScope.of(context).unfocus();
    _debounce?.cancel();
    _generation++;
    setState(() {
      _frames.removeRange(index + 1, _frames.length);
      _search.text = _frame.keyword;
    });
    unawaited(_load());
  }

  void _togglePerson(LookupPerson person) {
    if (!widget.scope.allows(person.id)) return;
    setState(() {
      if (_selected.containsKey(person.id)) {
        _selected.remove(person.id);
      } else {
        if (!widget.multiple) _selected.clear();
        _selected[person.id] = person;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.colors(context);
    return PopScope(
      canPop: _frames.length == 1,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: FieldPageFrame(
        artMotif: CheerfulMotif.coffee,
        key: const Key('people-lookup-page'),
        header: PageHeader(
          contextLabel: widget.selectionMode
              ? widget.selectionTitle
              : _frame.location.label,
          showBack: true,
          onBack: _back,
          showActionLabels: true,
        ),
        onRefresh: _refresh,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(AppSpace.fieldPage),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (
                          var index = 0;
                          index < _frames.length;
                          index++
                        ) ...[
                          if (index > 0) const Text(' / '),
                          _PeoplePathLink(
                            key: ValueKey('people-path-$index'),
                            label: _frames[index].location.label,
                            current: index == _frames.length - 1,
                            onTap: index == _frames.length - 1
                                ? null
                                : () => _goToFrame(index),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (widget.selectionMode) ...[
                    Text(
                      '已选 ${_selected.length} 人',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 112),
                      child: SingleChildScrollView(
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            for (final person in _selected.values)
                              InputChip(
                                key: ValueKey('people-selected-${person.id}'),
                                label: Text(person.name),
                                deleteButtonTooltipMessage: '移除 ${person.name}',
                                onDeleted: () =>
                                    setState(() => _selected.remove(person.id)),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpace.sm),
                  TextField(
                    key: const Key('people-lookup-search'),
                    controller: _search,
                    onChanged: _searchChanged,
                    decoration: InputDecoration(
                      labelText: '搜索姓名或账号',
                      hintText: _frames.length == 1 ? '查找可见范围内的人员' : '在当前范围内查找',
                      prefixIcon: const PaperIcon(PaperGlyph.search),
                      suffixIcon: _search.text.isEmpty
                          ? null
                          : PaperIconButton(
                              glyph: PaperGlyph.close,
                              semanticLabel: '清空搜索',
                              label: '清空',
                              tooltip: '清空搜索',
                              size: 20,
                              hitSize: 40,
                              onPressed: () {
                                _search.clear();
                                _searchChanged('');
                              },
                            ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                controller: _scroll,
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpace.fieldPage,
                ),
                children: [
                  if (_loading)
                    const Padding(
                      padding: EdgeInsets.all(AppSpace.md),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  if (_error != null) ...[
                    Text(_error!, style: TextStyle(color: colors.danger)),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: _load,
                        child: const Text('重试'),
                      ),
                    ),
                  ],
                  if (!_loading && _error == null && _rows.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(AppSpace.md),
                      child: Text(
                        _frame.keyword.trim().isEmpty
                            ? '当前范围暂无人员或组织。'
                            : '没有匹配的人员。',
                        style: TextStyle(color: colors.inkMuted),
                      ),
                    ),
                  for (final row in _rows) ...[
                    Material(
                      color:
                          !widget.selectionMode &&
                              (row.person?.canViewBusiness == false ||
                                  (row.person == null &&
                                      row.restrictedBusiness))
                          ? Theme.of(context).brightness == Brightness.dark
                                ? const Color(0xFF343434)
                                : const Color(0xFFF0F0F0)
                          : colors.paper,
                      child: ListTile(
                        key: ValueKey('people-lookup-${row.key}'),
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: AppSpace.xs,
                        ),
                        leading: row.person == null
                            ? const PaperIcon(PaperGlyph.list)
                            : ColorFiltered(
                                colorFilter:
                                    widget.selectionMode ||
                                        row.person!.canViewBusiness
                                    ? const ColorFilter.mode(
                                        Colors.transparent,
                                        BlendMode.srcOver,
                                      )
                                    : const ColorFilter.matrix(<double>[
                                        .2126,
                                        .7152,
                                        .0722,
                                        0,
                                        0,
                                        .2126,
                                        .7152,
                                        .0722,
                                        0,
                                        0,
                                        .2126,
                                        .7152,
                                        .0722,
                                        0,
                                        0,
                                        0,
                                        0,
                                        0,
                                        1,
                                        0,
                                      ]),
                                child: UserAvatar(
                                  key: ValueKey(
                                    'people-avatar-${row.person!.id}',
                                  ),
                                  userId: row.person!.id,
                                  name: row.label,
                                  radius: 18,
                                  repository: widget.avatarRepository,
                                  fallbackTextKey: ValueKey(
                                    'people-avatar-initial-${row.person!.id}',
                                  ),
                                ),
                              ),
                        title: Text(
                          row.label,
                          style:
                              !widget.selectionMode &&
                                  (row.person?.canViewBusiness == false ||
                                      (row.person == null &&
                                          row.restrictedBusiness))
                              ? TextStyle(
                                  color: CheerfulSkin.enabled(context)
                                      ? colors.inkMuted
                                      : Theme.of(context).brightness ==
                                            Brightness.dark
                                      ? const Color(0xFFB0B0B0)
                                      : const Color(0xFF757575),
                                )
                              : null,
                        ),
                        subtitle: row.subtitle.isEmpty
                            ? null
                            : Text(
                                row.subtitle,
                                style:
                                    !widget.selectionMode &&
                                        (row.person?.canViewBusiness == false ||
                                            (row.person == null &&
                                                row.restrictedBusiness))
                                    ? TextStyle(
                                        color: CheerfulSkin.enabled(context)
                                            ? colors.inkMuted
                                            : const Color(0xFF808080),
                                      )
                                    : null,
                              ),
                        selected:
                            widget.selectionMode &&
                            row.person != null &&
                            _selected.containsKey(row.person!.id),
                        trailing: row.destination != null
                            ? const PaperIcon(PaperGlyph.chevronRight)
                            : widget.selectionMode && row.person != null
                            ? Checkbox(
                                value: _selected.containsKey(row.person!.id),
                                onChanged: (_) => _togglePerson(row.person!),
                              )
                            : null,
                        onTap: row.destination != null
                            ? () => _go(row.destination!)
                            : widget.selectionMode && row.person != null
                            ? () => _togglePerson(row.person!)
                            : row.person != null &&
                                  row.person!.canViewBusiness &&
                                  widget.onPersonTap != null
                            ? () => widget.onPersonTap!(row.person!)
                            : null,
                      ),
                    ),
                    Divider(height: 1, color: colors.hairline),
                  ],
                  const SizedBox(height: AppSpace.md),
                ],
              ),
            ),
            if (widget.selectionMode)
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.all(AppSpace.fieldPage),
                  child: Row(
                    children: [
                      Expanded(
                        child: PaperButton(
                          label: '取消',
                          variant: PaperButtonVariant.secondary,
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ),
                      const SizedBox(width: AppSpace.sm),
                      Expanded(
                        child: PaperButton(
                          label: '确认',
                          onPressed: () => widget.onSelectionConfirmed?.call(
                            List.unmodifiable(_selected.values),
                          ),
                        ),
                      ),
                    ],
                  ),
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
    _debounce?.cancel();
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }
}

/// 层级路径是纯文字链接，不继承全局 `TextButton` 的按钮表面。
///
/// 祖先项保留指针/键盘激活和按钮语义；当前项以选中语义标出且不可点击。
class _PeoplePathLink extends StatefulWidget {
  const _PeoplePathLink({
    super.key,
    required this.label,
    required this.current,
    this.onTap,
  });

  final String label;
  final bool current;
  final VoidCallback? onTap;

  @override
  State<_PeoplePathLink> createState() => _PeoplePathLinkState();
}

class _PeoplePathLinkState extends State<_PeoplePathLink> {
  bool _focused = false;
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.colors(context);
    final interactive = !widget.current && widget.onTap != null;
    final textStyle = Theme.of(context).textTheme.bodyMedium?.copyWith(
      color: interactive ? colors.ink : colors.inkMuted,
      fontWeight: widget.current ? FontWeight.w600 : FontWeight.w500,
      decoration: interactive && (_focused || _hovered)
          ? TextDecoration.underline
          : null,
      decorationColor: colors.focus,
      decorationThickness: AppStroke.strong,
    );

    return Semantics(
      container: true,
      button: interactive,
      enabled: interactive,
      selected: widget.current,
      focused: _focused,
      label: widget.current ? '${widget.label}，当前层级' : '返回${widget.label}',
      excludeSemantics: true,
      onTap: interactive ? widget.onTap : null,
      child: FocusableActionDetector(
        enabled: interactive,
        mouseCursor: interactive ? SystemMouseCursors.click : MouseCursor.defer,
        onFocusChange: (value) {
          if (_focused != value) setState(() => _focused = value);
        },
        onShowHoverHighlight: (value) {
          if (_hovered != value) setState(() => _hovered = value);
        },
        actions: <Type, Action<Intent>>{
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              if (interactive) widget.onTap!();
              return null;
            },
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: interactive ? widget.onTap : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpace.xxs,
              vertical: AppSpace.xs,
            ),
            child: Text(widget.label, style: textStyle),
          ),
        ),
      ),
    );
  }
}

class _PeopleSessionBoundary extends StatefulWidget {
  const _PeopleSessionBoundary({
    required this.controller,
    required this.repository,
    required this.child,
  });
  final AuthSessionController? controller;
  final PeopleLookupRepository repository;
  final Widget child;
  @override
  State<_PeopleSessionBoundary> createState() => _PeopleSessionBoundaryState();
}

class _PeopleSessionBoundaryState extends State<_PeopleSessionBoundary> {
  String? _initialUserId;
  bool _closing = false;
  @override
  void initState() {
    super.initState();
    _initialUserId = widget.controller?.state.session?.user.id;
    widget.controller?.addListener(_changed);
    if (widget.controller != null && _initialUserId == null) {
      scheduleMicrotask(_changed);
    }
  }

  void _changed() {
    if (!mounted || _closing) return;
    final user = widget.controller?.state.session?.user.id;
    if (user != null && user == _initialUserId) return;
    widget.repository.invalidate();
    setState(() => _closing = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final navigator = Navigator.of(context);
      final route = ModalRoute.of(context);
      if (route != null && route.isActive) {
        navigator.popUntil(
          (candidate) => candidate == route || candidate.isFirst,
        );
        if (navigator.canPop()) navigator.pop();
      }
    });
  }

  @override
  Widget build(BuildContext context) =>
      _closing ? const SizedBox.shrink() : widget.child;
  @override
  void dispose() {
    widget.controller?.removeListener(_changed);
    super.dispose();
  }
}
