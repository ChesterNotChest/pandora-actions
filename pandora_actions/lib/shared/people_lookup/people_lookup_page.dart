import 'dart:async';

import 'package:flutter/material.dart';
import 'package:pandora_actions/core/auth/auth_session_controller.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/shared/avatar/avatar_repository.dart';
import 'package:pandora_actions/shared/avatar/user_avatar.dart';

import 'people_lookup_repository.dart';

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

class PeopleLookupPage extends StatefulWidget {
  const PeopleLookupPage({
    super.key,
    required this.repository,
    this.scope = PeopleLookupScope.directory,
    this.avatarRepository,
    this.onPersonTap,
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
  _PeopleFrame get _frame => _frames.last;

  @override
  void initState() {
    super.initState();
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
    _debounce?.cancel();
    _generation++;
    setState(() {
      _frames.removeLast();
      _search.text = _frame.keyword;
    });
    unawaited(_load());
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
        key: const Key('people-lookup-page'),
        header: PageHeader(
          contextLabel: _frame.location.label,
          showBack: true,
          onBack: _back,
        ),
        onRefresh: _refresh,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(AppSpace.fieldPage),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    _frames.map((frame) => frame.location.label).join(' / '),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: colors.inkMuted),
                  ),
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
                          : IconButton(
                              tooltip: '清空搜索',
                              onPressed: () {
                                _search.clear();
                                _searchChanged('');
                              },
                              icon: const PaperIcon(PaperGlyph.close),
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
                      color: row.person?.canViewBusiness == false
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
                                colorFilter: row.person!.canViewBusiness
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
                          style: row.person?.canViewBusiness == false
                              ? TextStyle(
                                  color:
                                      Theme.of(context).brightness ==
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
                                style: row.person?.canViewBusiness == false
                                    ? const TextStyle(color: Color(0xFF808080))
                                    : null,
                              ),
                        trailing: row.destination == null
                            ? null
                            : const PaperIcon(PaperGlyph.chevronRight),
                        onTap: row.destination != null
                            ? () => _go(row.destination!)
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
