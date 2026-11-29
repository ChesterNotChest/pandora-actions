import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/ui/cheerful_art.dart';
import '../../../../core/ui/paper_card.dart';
import '../../../../core/ui/paper_icon.dart';
import '../../../navigation/field_routes.dart';
import '../customer_list_controller.dart';
import '../customer_models.dart';
import '../customer_repository.dart';
import '../customer_route_pages.dart';

class TaskCustomerSection extends StatefulWidget {
  const TaskCustomerSection({
    super.key,
    required this.repository,
    required this.taskId,
    required this.canEdit,
  });

  final CustomerRepository repository;
  final int taskId;
  final bool canEdit;

  @override
  State<TaskCustomerSection> createState() => _TaskCustomerSectionState();
}

class _TaskCustomerSectionState extends State<TaskCustomerSection> {
  late final _customers = CustomerPagedController<CustomerView>(
    (_, page, size) => widget.repository.listTaskCustomers(
      widget.taskId,
      page: page,
      size: size,
    ),
    isAccessDenied: isCustomerAccessDenied,
  );
  bool _busy = false;
  bool _failed = false;
  ValueNotifier<bool>? _candidateAccess;

  @override
  void initState() {
    super.initState();
    unawaited(_customers.loadNext());
  }

  @override
  void didUpdateWidget(covariant TaskCustomerSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    final access = _candidateAccess;
    if (access == null || !oldWidget.canEdit || widget.canEdit) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && identical(_candidateAccess, access)) {
        access.value = false;
      }
    });
  }

  Future<void> _refresh() async {
    _customers.reset();
    await _customers.loadNext();
  }

  Future<void> _bind() async {
    if (_busy || !widget.canEdit) return;
    final access = ValueNotifier(true);
    _candidateAccess = access;
    setState(() => _busy = true);
    try {
      final result = await showDialog<CustomerView>(
        context: context,
        builder: (_) => ValueListenableBuilder(
          valueListenable: access,
          builder: (context, allowed, _) => allowed
              ? _CandidateDialog(
                  repository: widget.repository,
                  taskId: widget.taskId,
                )
              : AlertDialog(
                  title: const Text('当前无法关联客户'),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('取消'),
                    ),
                  ],
                ),
        ),
      );
      if (!mounted || result == null || !access.value || !widget.canEdit) {
        return;
      }
      await _write(
        () => widget.repository.bindTaskCustomer(widget.taskId, result.id),
      );
    } finally {
      _candidateAccess = null;
      access.dispose();
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _unlink(int customerId) async {
    if (_busy || !widget.canEdit) return;
    setState(() => _busy = true);
    try {
      await _write(
        () => widget.repository.unbindTaskCustomer(widget.taskId, customerId),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _write(Future<void> Function() action) async {
    setState(() => _failed = false);
    try {
      await action();
      if (mounted) await _refresh();
    } catch (failure) {
      if (!mounted) return;
      setState(() => _failed = true);
      if (isCustomerAccessDenied(failure)) await _refresh();
    }
  }

  Future<void> _openCustomer(int id) async {
    await context.push(FieldRoutes.customerDetailPath(id));
    if (mounted) await _refresh();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _customers,
    builder: (context, _) => CheerfulPanel(
      style: CheerfulPanelStyle.taskPeople,
      child: PaperCard(
        padding: EdgeInsets.zero,
        child: Material(
          type: MaterialType.transparency,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ListTile(
                title: const Text('关联客户'),
                trailing: widget.canEdit
                    ? IconButton(
                        tooltip: '关联客户',
                        onPressed: _busy ? null : _bind,
                        icon: const PaperIcon(PaperGlyph.plus),
                      )
                    : null,
              ),
              for (final customer in _customers.items)
                ListTile(
                  key: ValueKey(customer.id),
                  title: Text(customer.name),
                  subtitle: Text(
                    customer.type == CustomerType.enterprise ? '企业' : '普通',
                  ),
                  onTap: () => _openCustomer(customer.id),
                  trailing: widget.canEdit
                      ? TextButton(
                          onPressed: _busy ? null : () => _unlink(customer.id),
                          child: const Text('解绑'),
                        )
                      : null,
                ),
              if (_failed) const Text('关联操作未完成，请重试'),
              if (_customers.busy) const LinearProgressIndicator(),
              if (_customers.error != null || _customers.hasMore)
                TextButton(
                  onPressed: _customers.busy ? null : _customers.loadNext,
                  child: Text(_customers.error != null ? '重试读取客户' : '加载更多'),
                ),
            ],
          ),
        ),
      ),
    ),
  );

  @override
  void dispose() {
    _customers.dispose();
    super.dispose();
  }
}

class _CandidateDialog extends StatefulWidget {
  const _CandidateDialog({required this.repository, required this.taskId});

  final CustomerRepository repository;
  final int taskId;

  @override
  State<_CandidateDialog> createState() => _CandidateDialogState();
}

class _CandidateDialogState extends State<_CandidateDialog> {
  late final _candidates = CustomerPagedController<CustomerView>(
    (keyword, page, size) => widget.repository.listTaskCandidates(
      widget.taskId,
      keyword: keyword,
      page: page,
      size: size,
    ),
    isAccessDenied: isCustomerAccessDenied,
  );

  @override
  void initState() {
    super.initState();
    unawaited(_candidates.loadNext());
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _candidates,
    builder: (context, _) {
      final denied =
          _candidates.error != null &&
          isCustomerAccessDenied(_candidates.error!);
      return AlertDialog(
        title: const Text('选择客户'),
        content: SizedBox(
          width: 420,
          height: 350,
          child: denied
              ? const Center(child: Text('当前无法关联客户'))
              : Column(
                  children: [
                    TextField(
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                        labelText: '搜索客户名称',
                        errorText: _candidates.keywordError,
                      ),
                      onSubmitted: _candidates.search,
                    ),
                    Expanded(
                      child: ListView(
                        children: [
                          for (final item in _candidates.items)
                            ListTile(
                              title: Text(item.name),
                              onTap: () => Navigator.of(context).pop(item),
                            ),
                          if (_candidates.busy) const LinearProgressIndicator(),
                          if (_candidates.error != null || _candidates.hasMore)
                            TextButton(
                              onPressed: _candidates.busy
                                  ? null
                                  : _candidates.loadNext,
                              child: Text(
                                _candidates.error != null
                                    ? '重试'
                                    : '加载更多（共 ${_candidates.total} 位客户）',
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('取消'),
          ),
        ],
      );
    },
  );

  @override
  void dispose() {
    _candidates.dispose();
    super.dispose();
  }
}
