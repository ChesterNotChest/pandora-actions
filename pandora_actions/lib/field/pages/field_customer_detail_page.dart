import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/errors/app_failure.dart';
import '../../core/theme/app_theme.dart';
import '../../core/time/business_time.dart';
import '../../core/ui/cheerful_art.dart';
import '../../core/ui/cheerful_sketch_border.dart';
import '../../core/ui/field_page_frame.dart';
import '../../core/ui/page_header.dart';
import '../../core/ui/paper_button.dart';
import '../../core/ui/paper_card.dart';
import '../../core/ui/paper_date_time_field.dart';
import '../../core/ui/paper_fields.dart';
import '../../core/ui/paper_icon.dart';
import '../features/customer/customer_detail_controller.dart';
import '../features/customer/customer_models.dart';
import '../features/customer/widgets/customer_form_fields.dart';

class FieldCustomerDetailPage extends StatefulWidget {
  const FieldCustomerDetailPage({
    super.key,
    required this.controller,
    required this.onBack,
    this.buildManagement,
    this.liaisonId,
  });

  final CustomerDetailController controller;
  final VoidCallback onBack;
  final int? liaisonId;
  final Widget Function(CustomerDetailController)? buildManagement;

  @override
  State<FieldCustomerDetailPage> createState() =>
      _FieldCustomerDetailPageState();
}

class _FieldCustomerDetailPageState extends State<FieldCustomerDetailPage> {
  final _form = GlobalKey<FormState>();
  final _scrollController = ScrollController();
  CustomerInput? _input;

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final view = controller.view;
        final editing = controller.draft != null;
        if (controller.accessLost) _input = null;
        return FieldPageFrame(
          artMotif: CheerfulMotif.journal,
          header: PageHeader(
            showBack: true,
            onBack: widget.onBack,
            contextLabel: '客户详情',
            actions: [
              if (editing) ...[
                HeaderAction(
                  glyph: PaperGlyph.close,
                  semanticLabel: '取消',
                  tooltip: '取消编辑',
                  label: '取消',
                  onPressed: controller.saving ? null : controller.cancelEdit,
                ),
                HeaderAction(
                  glyph: PaperGlyph.save,
                  semanticLabel: '保存',
                  tooltip: '保存资料',
                  label: '保存',
                  onPressed: controller.saving
                      ? null
                      : () async {
                          if (_form.currentState?.validate() != true) return;
                          await controller.save(_input ?? controller.draft!);
                        },
                ),
              ] else if (controller.canManage)
                HeaderAction(
                  glyph: PaperGlyph.edit,
                  semanticLabel: '资料编辑',
                  tooltip: '资料编辑',
                  label: '资料编辑',
                  onPressed: () {
                    _input = null;
                    controller.beginEdit();
                  },
                ),
            ],
          ),
          child: controller.loading
              ? const Center(child: CircularProgressIndicator())
              : view == null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(controller.accessLost ? '客户访问权限已失效' : '客户读取失败'),
                      PaperButton(label: '返回', onPressed: widget.onBack),
                    ],
                  ),
                )
              : ListView(
                  controller: _scrollController,
                  padding: const EdgeInsets.all(16),
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (editing)
                          CustomerFormFields(
                            key: ValueKey(view.id),
                            initial: controller.draft!,
                            formKey: _form,
                            enabled: !controller.saving,
                            onChanged: (value) => _input = value,
                          )
                        else
                          CheerfulPanel(
                            style: CheerfulPanelStyle.taskPeople,
                            child: PaperCard(child: _CustomerFacts(view)),
                          ),
                        if (editing && controller.error != null)
                          const Text('保存失败，请检查资料后重试'),
                        if (!editing && controller.canManage)
                          if (widget.buildManagement case final build?)
                            build(controller),
                      ],
                    ),
                    Visibility(
                      visible: !editing,
                      maintainState: true,
                      child: _LiaisonSection(
                        key: ValueKey(
                          'liaison-section-${view.id}-${widget.liaisonId}',
                        ),
                        customer: controller,
                        focusLiaisonId: widget.liaisonId,
                        scrollController: _scrollController,
                      ),
                    ),
                  ],
                ),
        );
      },
    );
  }
}

String _liaisonDateText(DateTime instant) {
  final local = instant.toLocal();
  String two(int value) => value.toString().padLeft(2, '0');
  return '${local.year}-${two(local.month)}-${two(local.day)}';
}

String _liaisonTime(DateTime instant) {
  final local = instant.toLocal();
  String two(int value) => value.toString().padLeft(2, '0');
  return '${_liaisonDateText(local)} '
      '${two(local.hour)}:${two(local.minute)}';
}

class _CustomerFacts extends StatelessWidget {
  const _CustomerFacts(this.view);

  final CustomerView view;

  @override
  Widget build(BuildContext context) {
    final fields = <Widget>[
      ListTile(title: const Text('名称'), subtitle: Text(view.name)),
      ListTile(
        title: const Text('客户类型'),
        subtitle: Text(view.type == CustomerType.enterprise ? '企业' : '普通'),
      ),
      if (view.contact case final group?) ...[
        ListTile(
          title: const Text('联系人'),
          subtitle: Text(group.value?.contactName ?? '未填写'),
        ),
        ListTile(
          title: const Text('电话'),
          subtitle: Text(group.value?.contactPhone ?? '未填写'),
        ),
      ],
      if (view.address case final group?)
        ListTile(title: const Text('地址'), subtitle: Text(group.value ?? '未填写')),
      if (view.notes case final group?)
        ListTile(title: const Text('备注'), subtitle: Text(group.value ?? '未填写')),
      if (view.membershipExpiresOn case final group?)
        ListTile(
          title: const Text('会员到期日'),
          subtitle: Text(
            CustomerFieldLimits.dateText(group.value) == ''
                ? '未填写'
                : CustomerFieldLimits.dateText(group.value),
          ),
        ),
      if (view.benefitsReturnedAmount case final group?)
        ListTile(
          title: const Text('权益已返金额'),
          subtitle: Text(group.value ?? '未填写'),
        ),
      if (view.activityParticipationCount case final group?)
        ListTile(title: const Text('活动参与次数'), subtitle: Text('${group.value}')),
      if (view.noWinCount case final group?)
        ListTile(title: const Text('未中奖次数'), subtitle: Text('${group.value}')),
    ];
    final divider = Divider(
      height: 1,
      thickness: 1,
      indent: 16,
      endIndent: 16,
      color: AppTheme.colors(context).inkMuted.withValues(alpha: 0.22),
    );
    return Column(
      children: [
        for (var index = 0; index < fields.length; index++) ...[
          if (index > 0) divider,
          fields[index],
        ],
      ],
    );
  }
}

class _LiaisonSection extends StatefulWidget {
  const _LiaisonSection({
    super.key,
    required this.customer,
    this.focusLiaisonId,
    this.scrollController,
  });

  final CustomerDetailController customer;
  final int? focusLiaisonId;
  final ScrollController? scrollController;

  @override
  State<_LiaisonSection> createState() => _LiaisonSectionState();
}

class _Anchor {
  const _Anchor(this.id, this.top);

  final int id;
  final double top;
}

class _LiaisonSectionState extends State<_LiaisonSection> {
  static const int _pageSize = 20;
  static const Duration _highlightDuration = Duration(milliseconds: 2500);

  final List<CustomerLiaison> _items = <CustomerLiaison>[];
  final Set<int> _expanded = <int>{};
  final Map<int, GlobalKey> _rowKeys = <int, GlobalKey>{};
  GlobalKey? _targetHeaderKey;
  Timer? _highlightTimer;
  int _total = 0;
  int _firstPage = 0;
  int _lastPage = -1;
  int _generation = 0;
  bool _disposed = false;
  bool _initialLoading = false;
  bool _initialLoaded = false;
  bool _loadingNewer = false;
  bool _loadingOlder = false;
  bool _targetMode = false;
  bool _targetUnavailable = false;
  int? _targetId;
  int? _highlightId;
  int _locateAttempts = 0;
  Object? _initialError;
  Object? _newerError;
  Object? _olderError;

  bool get _hasMoreOlder =>
      _initialLoaded && _lastPage >= 0 && (_lastPage + 1) * _pageSize < _total;
  bool get _canLoadNewer => _initialLoaded && _firstPage > 0;
  bool get _anyBusy => _initialLoading || _loadingNewer || _loadingOlder;

  bool _active(int customerId, int generation, int local) =>
      mounted &&
      !_disposed &&
      local == _generation &&
      widget.customer.customerId == customerId &&
      widget.customer.generation == generation &&
      !widget.customer.accessLost;

  @override
  void initState() {
    super.initState();
    _startForWidget();
  }

  @override
  void didUpdateWidget(_LiaisonSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.customer, widget.customer) ||
        oldWidget.focusLiaisonId != widget.focusLiaisonId) {
      _startForWidget();
    }
  }

  void _startForWidget() {
    final customerId = widget.customer.customerId;
    if (customerId == null) return;
    final focus = widget.focusLiaisonId;
    if (focus == null) {
      unawaited(_loadInitial(customerId, widget.customer.generation));
    } else {
      _beginTarget(focus, customerId, widget.customer.generation);
    }
  }

  void _resetListState({bool keepTarget = false}) {
    _highlightTimer?.cancel();
    _highlightTimer = null;
    _highlightId = null;
    if (!keepTarget) {
      _targetMode = false;
      _targetId = null;
      _targetHeaderKey = null;
      _locateAttempts = 0;
    }
    _items.clear();
    _expanded.clear();
    _rowKeys.clear();
    _total = 0;
    _firstPage = 0;
    _lastPage = -1;
    _initialLoading = false;
    _initialLoaded = false;
    _loadingNewer = false;
    _loadingOlder = false;
    _targetUnavailable = false;
    _initialError = null;
    _newerError = null;
    _olderError = null;
  }

  Future<void> _loadInitial(int customerId, int customerGeneration) async {
    final local = ++_generation;
    setState(() {
      _resetListState();
      _initialLoading = true;
    });
    try {
      final page = await widget.customer.repository.listCustomerLiaisons(
        customerId,
        page: 0,
        size: _pageSize,
      );
      if (!_active(customerId, customerGeneration, local)) return;
      setState(() {
        _items
          ..clear()
          ..addAll(_dedup(page.items));
        _total = page.total;
        _firstPage = page.page;
        _lastPage = page.page;
        _initialLoading = false;
        _initialLoaded = true;
      });
    } catch (failure) {
      if (!_active(customerId, customerGeneration, local)) return;
      if (widget.customer.isAccessDenied(failure)) {
        widget.customer.handleFailure(failure);
        return;
      }
      setState(() {
        _initialLoading = false;
        _initialLoaded = true;
        _initialError = failure;
      });
    }
  }

  void _beginTarget(int liaisonId, int customerId, int customerGeneration) {
    final local = ++_generation;
    _targetHeaderKey = GlobalKey();
    setState(() {
      _resetListState(keepTarget: true);
      _targetMode = true;
      _targetId = liaisonId;
      _locateAttempts = 0;
      _initialLoading = true;
    });
    unawaited(
      _locateAndLoadTarget(liaisonId, customerId, customerGeneration, local),
    );
  }

  Future<void> _locateAndLoadTarget(
    int liaisonId,
    int customerId,
    int customerGeneration,
    int local,
  ) async {
    try {
      final location = await widget.customer.repository.locateCustomerLiaison(
        customerId,
        liaisonId,
        positionSize: _pageSize,
      );
      if (!_active(customerId, customerGeneration, local)) return;
      if (!location.hasPosition || location.liaison.id != liaisonId) {
        _markTargetUnavailable(customerId, customerGeneration, local);
        return;
      }
      final requestPage = location.positionPage!;
      final page = await widget.customer.repository.listCustomerLiaisons(
        customerId,
        page: requestPage,
        size: _pageSize,
      );
      if (!_active(customerId, customerGeneration, local)) return;
      if (!page.items.any((item) => item.id == liaisonId)) {
        if (_locateAttempts < 1) {
          _locateAttempts++;
          await _locateAndLoadTarget(
            liaisonId,
            customerId,
            customerGeneration,
            local,
          );
          return;
        }
        _markTargetUnavailable(customerId, customerGeneration, local);
        return;
      }
      final positioned = location.positionIndex;
      if (positioned != null && positioned < 0) {
        _markTargetUnavailable(customerId, customerGeneration, local);
        return;
      }
      setState(() {
        _items
          ..clear()
          ..addAll(_dedup(page.items));
        _total = page.total;
        _firstPage = page.page;
        _lastPage = page.page;
        _initialLoading = false;
        _initialLoaded = true;
        _targetUnavailable = false;
        _initialError = null;
        _expanded.add(liaisonId);
        _highlightId = liaisonId;
      });
      _startHighlightTimer(liaisonId, customerId, customerGeneration, local);
      _scheduleCenterTarget(liaisonId, customerId, customerGeneration, local);
    } catch (failure) {
      if (!_active(customerId, customerGeneration, local)) return;
      if (widget.customer.isAccessDenied(failure)) {
        widget.customer.handleFailure(failure);
        return;
      }
      final kind = failure is AppFailure ? failure.kind : null;
      if (kind == FailureKind.notFound || kind == FailureKind.validation) {
        _markTargetUnavailable(customerId, customerGeneration, local);
      } else {
        setState(() {
          _initialLoading = false;
          _initialLoaded = true;
          _initialError = failure;
        });
      }
    }
  }

  void _markTargetUnavailable(
    int customerId,
    int customerGeneration,
    int local,
  ) {
    if (!_active(customerId, customerGeneration, local)) return;
    _highlightTimer?.cancel();
    _highlightTimer = null;
    setState(() {
      _items.clear();
      _expanded.clear();
      _total = 0;
      _firstPage = 0;
      _lastPage = -1;
      _initialLoading = false;
      _initialLoaded = true;
      _targetUnavailable = true;
      _initialError = null;
      _highlightId = null;
    });
  }

  void _startHighlightTimer(
    int targetId,
    int customerId,
    int customerGeneration,
    int local,
  ) {
    _highlightTimer?.cancel();
    _highlightTimer = Timer(_highlightDuration, () {
      if (!_active(customerId, customerGeneration, local)) return;
      if (_highlightId != targetId) return;
      setState(() => _highlightId = null);
    });
  }

  void _scheduleCenterTarget(
    int targetId,
    int customerId,
    int customerGeneration,
    int local,
  ) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_active(customerId, customerGeneration, local)) return;
      final context = _targetHeaderKey?.currentContext;
      if (context == null) return;
      Scrollable.ensureVisible(
        context,
        alignment: 0.5,
        duration: Duration.zero,
      );
    });
  }

  Future<void> _loadNewer() async {
    final customerId = widget.customer.customerId;
    if (customerId == null || _loadingNewer || !_canLoadNewer) return;
    final customerGeneration = widget.customer.generation;
    final local = _generation;
    final requestPage = _firstPage - 1;
    final anchor = _visibleAnchor();
    setState(() {
      _loadingNewer = true;
      _newerError = null;
    });
    try {
      final page = await widget.customer.repository.listCustomerLiaisons(
        customerId,
        page: requestPage,
        size: _pageSize,
      );
      if (!_active(customerId, customerGeneration, local)) return;
      final existing = _items.map((item) => item.id).toSet();
      final incoming = _dedup(
        page.items.where((item) => !existing.contains(item.id)).toList(),
      );
      final old = List<CustomerLiaison>.of(_items);
      setState(() {
        _items
          ..clear()
          ..addAll([...incoming, ...old]);
        _firstPage = page.page;
        _total = page.total;
        _loadingNewer = false;
      });
      if (anchor != null) {
        _restoreAnchor(anchor, customerId, customerGeneration, local);
      }
    } catch (failure) {
      if (!_active(customerId, customerGeneration, local)) return;
      if (widget.customer.isAccessDenied(failure)) {
        widget.customer.handleFailure(failure);
        return;
      }
      setState(() {
        _loadingNewer = false;
        _newerError = failure;
      });
    }
  }

  Future<void> _loadOlder() async {
    final customerId = widget.customer.customerId;
    if (customerId == null || _loadingOlder || !_hasMoreOlder) return;
    final customerGeneration = widget.customer.generation;
    final local = _generation;
    final requestPage = _lastPage + 1;
    setState(() {
      _loadingOlder = true;
      _olderError = null;
    });
    try {
      final page = await widget.customer.repository.listCustomerLiaisons(
        customerId,
        page: requestPage,
        size: _pageSize,
      );
      if (!_active(customerId, customerGeneration, local)) return;
      final existing = _items.map((item) => item.id).toSet();
      final incoming = _dedup(
        page.items.where((item) => !existing.contains(item.id)).toList(),
      );
      final old = List<CustomerLiaison>.of(_items);
      setState(() {
        _items
          ..clear()
          ..addAll([...old, ...incoming]);
        _lastPage = page.page;
        _total = page.total;
        _loadingOlder = false;
      });
    } catch (failure) {
      if (!_active(customerId, customerGeneration, local)) return;
      if (widget.customer.isAccessDenied(failure)) {
        widget.customer.handleFailure(failure);
        return;
      }
      setState(() {
        _loadingOlder = false;
        _olderError = failure;
      });
    }
  }

  _Anchor? _visibleAnchor() {
    final viewport = MediaQuery.maybeOf(context)?.size.height ?? 800.0;
    for (final item in _items) {
      final context = _rowKeys[item.id]?.currentContext;
      if (context == null) continue;
      final render = context.findRenderObject();
      if (render is! RenderBox || !render.hasSize) continue;
      final top = render.localToGlobal(Offset.zero).dy;
      if (top + render.size.height > 0 && top < viewport) {
        return _Anchor(item.id, top);
      }
    }
    return null;
  }

  void _restoreAnchor(
    _Anchor anchor,
    int customerId,
    int customerGeneration,
    int local,
  ) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_active(customerId, customerGeneration, local)) return;
      final context = _rowKeys[anchor.id]?.currentContext;
      if (context == null) return;
      final render = context.findRenderObject();
      if (render is! RenderBox || !render.hasSize) return;
      final delta = render.localToGlobal(Offset.zero).dy - anchor.top;
      final controller = widget.scrollController;
      if (delta.abs() > 0.01 && controller != null && controller.hasClients) {
        final position = controller.position;
        controller.jumpTo(
          (position.pixels + delta).clamp(
            position.minScrollExtent,
            position.maxScrollExtent,
          ),
        );
      }
    });
  }

  List<CustomerLiaison> _dedup(List<CustomerLiaison> source) {
    final seen = <int>{};
    return [
      for (final item in source)
        if (seen.add(item.id)) item,
    ];
  }

  GlobalKey _keyFor(int id) => _rowKeys.putIfAbsent(id, GlobalKey.new);

  Future<void> _returnToLatest() async {
    final customerId = widget.customer.customerId;
    if (customerId == null) return;
    await _loadInitial(customerId, widget.customer.generation);
  }

  Future<void> _retryInitialOrTarget() async {
    final customerId = widget.customer.customerId;
    if (customerId == null) return;
    if (_targetMode && _targetId != null) {
      _beginTarget(_targetId!, customerId, widget.customer.generation);
      return;
    }
    await _loadInitial(customerId, widget.customer.generation);
  }

  Future<void> _create() async {
    final customerId = widget.customer.customerId;
    final generation = widget.customer.generation;
    if (customerId == null || widget.customer.accessLost) return;
    final created = await showDialog<bool>(
      context: context,
      builder: (_) => _LiaisonCreateDialog(
        customer: widget.customer,
        customerId: customerId,
      ),
    );
    if (!mounted ||
        created != true ||
        widget.customer.customerId != customerId ||
        widget.customer.generation != generation) {
      return;
    }
    await _loadInitial(customerId, generation);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const SizedBox(height: 12),
      Row(
        children: [
          Expanded(
            child: Text('对接记录', style: Theme.of(context).textTheme.titleMedium),
          ),
          PaperButton(
            key: const ValueKey('liaison-create-entry'),
            label: '新增',
            variant: PaperButtonVariant.secondary,
            cartoon: true,
            height: 32,
            onPressed: _anyBusy ? null : () => unawaited(_create()),
          ),
        ],
      ),
      const SizedBox(height: 8),
      if (_initialLoading)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 8),
          child: LinearProgressIndicator(minHeight: 2),
        ),
      if (_targetUnavailable) ...[
        const Text('无法定位该对接记录'),
        TextButton(
          key: const ValueKey('liaison-return-latest'),
          onPressed: () => unawaited(_returnToLatest()),
          child: const Text('返回最新页'),
        ),
      ],
      if (_initialError != null) ...[
        Text(_targetMode ? '对接记录定位失败' : '对接记录加载失败'),
        TextButton(
          key: const ValueKey('liaison-initial-retry'),
          onPressed: _anyBusy ? null : () => unawaited(_retryInitialOrTarget()),
          child: const Text('重试'),
        ),
      ],
      if (_canLoadNewer) ...[
        TextButton(
          key: const ValueKey('liaison-load-newer'),
          onPressed: _anyBusy || _loadingNewer
              ? null
              : () => unawaited(_loadNewer()),
          child: Text(_loadingNewer ? '加载中...' : '加载更新'),
        ),
      ],
      if (_newerError != null) ...[
        const Text('加载更新失败，请重试'),
        TextButton(
          key: const ValueKey('liaison-newer-retry'),
          onPressed: _anyBusy ? null : () => unawaited(_loadNewer()),
          child: const Text('重试加载更新'),
        ),
      ],
      for (var index = 0; index < _items.length; index++) _timelineRow(index),
      if (_items.isEmpty &&
          !_initialLoading &&
          _initialError == null &&
          !_targetUnavailable &&
          _initialLoaded)
        const Text('暂无对接记录'),
      if (_loadingOlder)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 8),
          child: LinearProgressIndicator(minHeight: 2),
        ),
      if (_olderError != null) ...[
        const Text('对接记录加载失败'),
        TextButton(
          key: const ValueKey('liaison-older-retry'),
          onPressed: _anyBusy ? null : () => unawaited(_loadOlder()),
          child: const Text('重试'),
        ),
      ],
      if (_olderError == null && !_anyBusy && _hasMoreOlder)
        TextButton(
          key: const ValueKey('liaison-load-older'),
          onPressed: () => unawaited(_loadOlder()),
          child: Text('加载更多（共 $_total 条）'),
        ),
    ],
  );

  Widget _timelineRow(int index) {
    final items = _items;
    final item = items[index];
    final date = _liaisonDateText(item.liaisonAt);
    final isFirstOfLocalDay =
        index == 0 || date != _liaisonDateText(items[index - 1].liaisonAt);
    final canReview =
        widget.customer.canManage &&
        item.status == CustomerLiaisonStatus.pending;
    final row = _LiaisonTimelineRow(
      key: ValueKey('liaison-timeline-${item.id}'),
      item: item,
      dateLabel: isFirstOfLocalDay ? date : null,
      expanded: _expanded.contains(item.id),
      highlighted: _highlightId == item.id,
      headerKey: item.id == _targetId ? _targetHeaderKey : null,
      onTap: () => setState(() {
        if (!_expanded.remove(item.id)) _expanded.add(item.id);
      }),
      onAccept: canReview
          ? () => unawaited(_review(item, decision: 'ACCEPT'))
          : null,
      onReject: canReview
          ? () => unawaited(_review(item, decision: 'REJECT'))
          : null,
    );
    return KeyedSubtree(key: _keyFor(item.id), child: row);
  }

  Future<void> _review(CustomerLiaison item, {required String decision}) async {
    final customerId = widget.customer.customerId;
    final generation = widget.customer.generation;
    final local = _generation;
    if (customerId == null || widget.customer.accessLost) return;
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => _LiaisonReviewDialog(
        decision: decision,
        customerName: widget.customer.view?.name ?? '客户',
      ),
    );
    if (reason == null ||
        !mounted ||
        widget.customer.customerId != customerId ||
        widget.customer.generation != generation ||
        local != _generation) {
      return;
    }
    try {
      final updated = await widget.customer.repository.reviewCustomerLiaison(
        customerId,
        item.id,
        decision: decision,
        reviewComment: reason.trim().isEmpty ? null : reason.trim(),
      );
      if (!_active(customerId, generation, local)) return;
      final index = _items.indexWhere((entry) => entry.id == updated.id);
      if (index < 0) return;
      final old = List<CustomerLiaison>.of(_items);
      old[index] = updated;
      setState(() {
        _items
          ..clear()
          ..addAll(old);
      });
    } catch (failure) {
      if (!mounted) return;
      if (widget.customer.isAccessDenied(failure)) {
        widget.customer.handleFailure(failure);
        return;
      }
      final message =
          failure is AppFailure && failure.kind == FailureKind.conflict
          ? '该对接记录已被处理，请刷新后重试'
          : '审核失败，请重试';
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    _highlightTimer?.cancel();
    super.dispose();
  }
}

class _LiaisonTimelineRow extends StatelessWidget {
  const _LiaisonTimelineRow({
    super.key,
    required this.item,
    required this.dateLabel,
    required this.expanded,
    required this.onTap,
    this.onAccept,
    this.onReject,
    this.highlighted = false,
    this.headerKey,
  });

  final CustomerLiaison item;

  /// 只有设备本地日期组的最上方一条记录才把日期文字作为节点。
  final String? dateLabel;
  final bool expanded;
  final bool highlighted;
  final GlobalKey? headerKey;
  final VoidCallback onTap;
  final VoidCallback? onAccept;
  final VoidCallback? onReject;

  static const double _railWidth = 64;
  static const double _railGap = 4;
  static const double _axisX = 32;
  static const double _axisWidth = 1;
  static const double _dateTop = 12;
  static const double _dateBandHeight = 18;
  static const double _gapTop = 10;
  static const double _gapBottom = 32;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.outlineVariant;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: _railWidth,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                if (dateLabel == null)
                  Positioned(
                    left: _axisX - _axisWidth / 2,
                    top: 0,
                    bottom: 0,
                    width: _axisWidth,
                    child: ColoredBox(
                      key: ValueKey('liaison-axis-full-${item.id}'),
                      color: color,
                    ),
                  )
                else ...[
                  Positioned(
                    left: _axisX - _axisWidth / 2,
                    top: 0,
                    width: _axisWidth,
                    height: _gapTop,
                    child: ColoredBox(
                      key: ValueKey('liaison-axis-above-${item.id}'),
                      color: color,
                    ),
                  ),
                  Positioned(
                    left: _axisX - _axisWidth / 2,
                    top: _gapBottom,
                    bottom: 0,
                    width: _axisWidth,
                    child: ColoredBox(
                      key: ValueKey('liaison-axis-below-${item.id}'),
                      color: color,
                    ),
                  ),
                ],
                if (dateLabel case final date?)
                  Positioned(
                    left: 0,
                    right: 0,
                    top: _dateTop,
                    child: SizedBox(
                      key: ValueKey('liaison-date-node-$date'),
                      height: _dateBandHeight,
                      child: Center(
                        child: Text(
                          date,
                          key: ValueKey('liaison-date-label-$date'),
                          maxLines: 1,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: color,
                            fontSize: 9.5,
                            letterSpacing: 0,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: _railGap),
          Expanded(
            child: _LiaisonRow(
              item: item,
              expanded: expanded,
              highlighted: highlighted,
              headerKey: headerKey,
              onTap: onTap,
              onAccept: onAccept,
              onReject: onReject,
            ),
          ),
        ],
      ),
    );
  }
}

class _LiaisonRow extends StatelessWidget {
  const _LiaisonRow({
    required this.item,
    required this.expanded,
    required this.onTap,
    this.onAccept,
    this.onReject,
    this.highlighted = false,
    this.headerKey,
  });

  final CustomerLiaison item;
  final bool expanded;
  final bool highlighted;
  final GlobalKey? headerKey;
  final VoidCallback onTap;
  final VoidCallback? onAccept;
  final VoidCallback? onReject;

  static const double _gapOffset = 21;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final themeShape = theme.cardTheme.shape;
    final liaisonShape = themeShape is CheerfulCardShape
        ? themeShape.copyWith(gapOffset: _gapOffset)
        : null;
    final card = Card(
      key: ValueKey('liaison-card-${item.id}'),
      shape: liaisonShape,
      color: highlighted
          ? theme.colorScheme.primaryContainer.withValues(alpha: 0.45)
          : null,
      margin: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        key: ValueKey('liaison-row-${item.id}'),
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                key: headerKey,
                spacing: 8,
                runSpacing: 2,
                crossAxisAlignment: WrapCrossAlignment.start,
                children: [
                  Text(
                    _liaisonTime(item.liaisonAt),
                    key: ValueKey('liaison-time-${item.id}'),
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  Text(
                    item.authorName,
                    key: ValueKey('liaison-author-${item.id}'),
                    softWrap: true,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  Text(
                    item.status.label,
                    key: ValueKey('liaison-status-${item.id}'),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: switch (item.status) {
                        CustomerLiaisonStatus.pending =>
                          theme.colorScheme.tertiary,
                        CustomerLiaisonStatus.approved =>
                          theme.colorScheme.primary,
                        CustomerLiaisonStatus.rejected =>
                          theme.colorScheme.error,
                      },
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                item.content,
                key: ValueKey('liaison-content-${item.id}'),
                maxLines: expanded ? null : 2,
                overflow: expanded
                    ? TextOverflow.visible
                    : TextOverflow.ellipsis,
              ),
              if (onAccept != null && onReject != null) ...[
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  children: [
                    TextButton(
                      key: ValueKey('liaison-accept-${item.id}'),
                      onPressed: onAccept,
                      child: const Text('接受'),
                    ),
                    TextButton(
                      key: ValueKey('liaison-reject-${item.id}'),
                      onPressed: onReject,
                      child: const Text('驳回'),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
    return highlighted
        ? KeyedSubtree(
            key: ValueKey('liaison-highlight-${item.id}'),
            child: card,
          )
        : card;
  }
}

class _LiaisonReviewDialog extends StatefulWidget {
  const _LiaisonReviewDialog({
    required this.decision,
    required this.customerName,
  });

  final String decision;
  final String customerName;

  @override
  State<_LiaisonReviewDialog> createState() => _LiaisonReviewDialogState();
}

class _LiaisonReviewDialogState extends State<_LiaisonReviewDialog> {
  final _comment = TextEditingController();
  bool get _accept => widget.decision == 'ACCEPT';

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(_accept ? '接受对接记录' : '驳回对接记录'),
    scrollable: true,
    content: TextField(
      key: const ValueKey('liaison-review-comment'),
      controller: _comment,
      minLines: 2,
      maxLines: 4,
      maxLength: 2000,
      decoration: const InputDecoration(labelText: '审核理由（可选）', hintText: '可留空'),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(null),
        child: const Text('取消'),
      ),
      FilledButton(
        key: const ValueKey('liaison-review-confirm'),
        onPressed: () => Navigator.of(context).pop(_comment.text),
        child: Text(_accept ? '确认接受' : '确认驳回'),
      ),
    ],
  );
}

class _LiaisonCreateDialog extends StatefulWidget {
  const _LiaisonCreateDialog({
    required this.customer,
    required this.customerId,
  });

  final CustomerDetailController customer;
  final int customerId;

  @override
  State<_LiaisonCreateDialog> createState() => _LiaisonCreateDialogState();
}

class _LiaisonCreateDialogState extends State<_LiaisonCreateDialog> {
  final _form = GlobalKey<FormState>();
  final _content = TextEditingController();
  late final BusinessTime _time;
  late final int _generation;
  late DateTime _liaisonAt;
  bool _saving = false;
  String? _failedMessage;

  /// 能查看该客户的人均可新增；失权、切客户、换账号（generation 变化）后失效。
  bool get _eligible =>
      widget.customer.generation == _generation &&
      widget.customer.customerId == widget.customerId &&
      !widget.customer.accessLost;

  @override
  void initState() {
    super.initState();
    _time = BusinessTime.fromEnvironment();
    _generation = widget.customer.generation;
    _liaisonAt = _time.nowWall();
  }

  @override
  void dispose() {
    _content.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !_eligible) return;
    if (_form.currentState?.validate() != true) return;
    setState(() {
      _saving = true;
      _failedMessage = null;
    });
    try {
      await widget.customer.repository.createCustomerLiaison(
        widget.customerId,
        liaisonAt: _time.toInstant(_liaisonAt),
        content: _content.text.trim(),
      );
      if (!mounted) return;
      // scope 未变才回报成功并触发刷新；否则只关闭失效弹窗，不污染时间轴。
      if (_eligible) {
        Navigator.of(context).pop(true);
      } else {
        Navigator.of(context).pop(false);
      }
    } catch (failure) {
      if (!mounted || !_eligible) return;
      if (widget.customer.isAccessDenied(failure)) {
        Navigator.of(context).pop(false);
        widget.customer.handleFailure(failure);
        return;
      }
      setState(() {
        _saving = false;
        _failedMessage = '新增对接失败，请重试';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.customer,
      builder: (context, _) => AlertDialog(
        title: const Text('新增对接'),
        scrollable: true,
        content: !_eligible
            ? const Text('客户对接权限已失效')
            : Form(
                key: _form,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    PaperDateTimeField(
                      key: const ValueKey('liaison-create-at'),
                      dateTime: _liaisonAt,
                      label: '对接时间',
                      enabled: !_saving,
                      onChanged: (value) => setState(() => _liaisonAt = value),
                    ),
                    const SizedBox(height: 12),
                    PaperTextField(
                      key: const ValueKey('liaison-create-content'),
                      controller: _content,
                      label: '对接正文',
                      enabled: !_saving,
                      minLines: 3,
                      maxLines: 6,
                      counterText:
                          '${_content.text.runes.length}/${CustomerFieldLimits.liaisonContent}',
                      validator: (value) =>
                          CustomerFieldLimits.liaisonContentError(value ?? ''),
                      onChanged: (_) => setState(() {}),
                    ),
                    if (_failedMessage != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          _failedMessage!,
                          style: const TextStyle(color: Colors.red),
                        ),
                      ),
                  ],
                ),
              ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          if (_eligible)
            TextButton(
              key: const ValueKey('liaison-create-save'),
              onPressed: _saving ? null : _save,
              child: const Text('保存'),
            ),
        ],
      ),
    );
  }
}
