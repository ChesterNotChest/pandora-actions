import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/ui/paper_ui.dart';
import '../customer_list_controller.dart';
import '../customer_models.dart';
import '../customer_repository.dart';
import '../customer_route_pages.dart';

/// 共享客户候选弹层：详情单选，新建任务多选。
///
/// 分页、128 码点搜索、失败保留与迟到响应丢弃都由
/// [CustomerPagedController] 提供；本组件只负责多/单选交互。
Future<List<CustomerView>?> showTaskCustomerPicker(
  BuildContext context, {
  required CustomerPagedController<CustomerView> candidates,
  List<CustomerView> selected = const <CustomerView>[],
  bool multiSelect = false,
}) {
  return showDialog<List<CustomerView>>(
    context: context,
    builder: (_) => TaskCustomerPickerDialog(
      candidates: candidates,
      selected: selected,
      multiSelect: multiSelect,
    ),
  );
}

class TaskCustomerPickerDialog extends StatefulWidget {
  const TaskCustomerPickerDialog({
    super.key,
    required this.candidates,
    this.selected = const <CustomerView>[],
    this.multiSelect = false,
  });

  final CustomerPagedController<CustomerView> candidates;
  final List<CustomerView> selected;
  final bool multiSelect;

  @override
  State<TaskCustomerPickerDialog> createState() =>
      _TaskCustomerPickerDialogState();
}

class _TaskCustomerPickerDialogState extends State<TaskCustomerPickerDialog> {
  late final Set<int> _selected = widget.selected
      .map((customer) => customer.id)
      .toSet();
  late final Map<int, CustomerView> _selectedViews = <int, CustomerView>{
    for (final customer in widget.selected) customer.id: customer,
  };

  @override
  void initState() {
    super.initState();
    final candidates = widget.candidates;
    if (!candidates.hasLoadedPage &&
        !candidates.busy &&
        candidates.error == null) {
      unawaited(candidates.loadNext());
    }
  }

  void _toggle(CustomerView customer) {
    if (!widget.multiSelect) {
      Navigator.of(context).pop(<CustomerView>[customer]);
      return;
    }
    setState(() {
      if (_selected.remove(customer.id)) {
        _selectedViews.remove(customer.id);
      } else {
        _selected.add(customer.id);
        _selectedViews[customer.id] = customer;
      }
    });
  }

  void _confirm() {
    Navigator.of(context)
        .pop(<CustomerView>[for (final id in _selected) ?_selectedViews[id]]);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.candidates,
      builder: (context, _) {
        final candidates = widget.candidates;
        final denied =
            candidates.error != null &&
            isCustomerAccessDenied(candidates.error!);
        return AlertDialog(
          title: const Text('选择客户'),
          content: SizedBox(
            width: 420,
            height: 350,
            child: denied
                ? const Center(child: Text('当前无法关联客户'))
                : Column(
                    children: <Widget>[
                      TextField(
                        textInputAction: TextInputAction.search,
                        decoration: InputDecoration(
                          labelText: '搜索客户名称',
                          errorText: candidates.keywordError,
                        ),
                        onSubmitted: candidates.search,
                      ),
                      Expanded(
                        child: ListView(
                          children: <Widget>[
                            if (candidates.items.isEmpty &&
                                !candidates.busy &&
                                candidates.error == null)
                              const ListTile(title: Text('暂无可选客户')),
                            if (candidates.items.isEmpty &&
                                !candidates.busy &&
                                candidates.error != null)
                              const ListTile(
                                title: Text('客户候选读取失败'),
                                subtitle: Text('请重试读取候选。'),
                              ),
                            for (final item in candidates.items)
                              ListTile(
                                leading: widget.multiSelect
                                    ? Checkbox(
                                        value: _selected.contains(item.id),
                                        onChanged: (_) => _toggle(item),
                                      )
                                    : null,
                                title: Text(item.name),
                                subtitle: Text(
                                  item.type == CustomerType.enterprise
                                      ? '企业'
                                      : '普通',
                                ),
                                selected: _selected.contains(item.id),
                                onTap: () => _toggle(item),
                              ),
                          ],
                        ),
                      ),
                      if (candidates.busy) const LinearProgressIndicator(),
                      if (candidates.error != null || candidates.hasMore)
                        TextButton(
                          onPressed: candidates.busy
                              ? null
                              : candidates.loadNext,
                          child: Text(
                            candidates.error != null
                                ? '重试'
                                : '加载更多（共 ${candidates.total} 位客户）',
                          ),
                        ),
                    ],
                  ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('取消'),
            ),
            if (widget.multiSelect)
              TextButton(onPressed: _confirm, child: const Text('确认')),
          ],
        );
      },
    );
  }
}

/// 新建任务客户区：候选空/失败不阻断创建，选中项以名称和类型展示并可移除。
class TaskCustomerSelection extends StatefulWidget {
  const TaskCustomerSelection({
    super.key,
    required this.repository,
    required this.selected,
    required this.onChanged,
    this.enabled = true,
    this.errorText,
  });

  final CustomerRepository? repository;
  final List<CustomerView> selected;
  final ValueChanged<List<CustomerView>> onChanged;
  final bool enabled;
  final String? errorText;

  @override
  State<TaskCustomerSelection> createState() => _TaskCustomerSelectionState();
}

class _TaskCustomerSelectionState extends State<TaskCustomerSelection> {
  CustomerPagedController<CustomerView>? _candidates;

  @override
  void initState() {
    super.initState();
    _openRepository(widget.repository);
  }

  @override
  void didUpdateWidget(covariant TaskCustomerSelection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.repository, widget.repository)) {
      _candidates?.dispose();
      _candidates = null;
      _openRepository(widget.repository);
    }
  }

  void _openRepository(CustomerRepository? repository) {
    if (repository == null) {
      if (mounted) setState(() {});
      return;
    }
    final controller = CustomerPagedController<CustomerView>(
      (keyword, page, size) => repository.listTaskCreateCandidates(
        keyword: keyword,
        page: page,
        size: size,
      ),
      isAccessDenied: isCustomerAccessDenied,
    );
    _candidates = controller;
    unawaited(controller.loadNext());
  }

  Future<void> _pick() async {
    final controller = _candidates;
    if (controller == null) return;
    final result = await showTaskCustomerPicker(
      context,
      candidates: controller,
      selected: widget.selected,
      multiSelect: true,
    );
    if (!mounted || result == null) return;
    widget.onChanged(result);
  }

  void _retry() {
    final controller = _candidates;
    if (controller == null) return;
    controller.reset();
    unawaited(controller.loadNext());
  }

  @override
  void dispose() {
    _candidates?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = AppTheme.text(context);
    final controller = _candidates;
    return ListenableBuilder(
      listenable: controller ?? const _NoopListenable(),
      builder: (context, _) {
        final busy = controller?.busy ?? false;
        final failed = controller?.error != null;
        final loadedEmpty =
            controller?.hasLoadedPage == true && controller!.total == 0;
        final unavailable = widget.repository == null;
        return Column(
          key: const Key('task-create-customers'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text('客户（可选）', style: text.nav),
            const SizedBox(height: AppSpace.xs),
            if (widget.selected.isEmpty)
              if (unavailable)
                Text(
                  '客户候选暂不可用，仍可不选客户创建。',
                  key: const Key('task-create-customers-unavailable'),
                  style: text.dense,
                )
              else if (busy)
                Text(
                  '正在读取客户候选…',
                  key: const Key('task-create-customers-loading'),
                  style: text.dense,
                )
              else if (failed)
                Text(
                  '客户候选读取失败，仍可不选客户创建。',
                  key: const Key('task-create-customers-error-state'),
                  style: text.dense,
                )
              else if (loadedEmpty)
                Text(
                  '暂无可选客户',
                  key: const Key('task-create-customers-empty'),
                  style: text.dense,
                )
              else
                Text('未选择客户', style: text.dense)
            else
              Wrap(
                spacing: AppSpace.xs,
                runSpacing: AppSpace.xs,
                children: <Widget>[
                  for (final customer in widget.selected)
                    InputChip(
                      key: ValueKey('task-create-customer-${customer.id}'),
                      label: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(customer.name),
                          Text(
                            customer.type == CustomerType.enterprise
                                ? '企业'
                                : '普通',
                            style: text.dense,
                          ),
                        ],
                      ),
                      onDeleted: widget.enabled
                          ? () => widget.onChanged(
                              widget.selected
                                  .where((item) => item.id != customer.id)
                                  .toList(growable: false),
                            )
                          : null,
                    ),
                ],
              ),
            if (failed)
              TextButton(
                key: const Key('task-create-customers-retry'),
                onPressed: busy || !widget.enabled ? null : _retry,
                child: const Text('重试读取客户'),
              ),
            if (widget.errorText != null) ...[
              const SizedBox(height: AppSpace.xs),
              Text(
                widget.errorText!,
                key: const Key('task-create-customers-field-error'),
                style: text.body.copyWith(
                  color: AppTheme.colors(context).danger,
                ),
              ),
            ],
            const SizedBox(height: AppSpace.xs),
            Align(
              alignment: Alignment.centerLeft,
              child: PaperButton(
                key: const Key('task-create-customers-picker'),
                label: '选择客户',
                variant: PaperButtonVariant.secondary,
                icon: PaperGlyph.plus,
                onPressed: widget.enabled && controller != null
                    ? () => unawaited(_pick())
                    : null,
              ),
            ),
          ],
        );
      },
    );
  }
}

class _NoopListenable implements Listenable {
  const _NoopListenable();

  @override
  void addListener(VoidCallback listener) {}

  @override
  void removeListener(VoidCallback listener) {}
}
