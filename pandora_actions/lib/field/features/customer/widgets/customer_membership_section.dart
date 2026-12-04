import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/ui/paper_fields.dart';
import '../customer_detail_controller.dart';
import '../customer_list_controller.dart';
import '../customer_models.dart';
import '../customer_repository.dart';

class CustomerMembershipSection extends StatefulWidget {
  const CustomerMembershipSection({super.key, required this.customer});

  final CustomerDetailController customer;

  @override
  State<CustomerMembershipSection> createState() =>
      _CustomerMembershipSectionState();
}

class _CustomerMembershipSectionState extends State<CustomerMembershipSection> {
  late final _relations = widget.customer.collection<CustomerBenefit>(
    (id, page, size) => widget.customer.repository.listCustomerBenefits(
      id,
      page: page,
      size: size,
    ),
  );
  bool _busy = false;
  String? _failure;

  @override
  void initState() {
    super.initState();
    unawaited(_relations.loadNext());
  }

  bool _stillEligible(int customerId) =>
      widget.customer.canManage && widget.customer.customerId == customerId;

  Future<void> _refresh() async {
    _relations.reset();
    await _relations.loadNext();
  }

  Future<void> _add() async {
    if (_busy || !widget.customer.canManage) return;
    final customerId = widget.customer.customerId!;
    setState(() {
      _busy = true;
      _failure = null;
    });
    try {
      final selected = await showDialog<MembershipDefinition>(
        context: context,
        builder: (_) => _MembershipPicker(
          customer: widget.customer,
          existingMembershipIds: _relations.items
              .map((item) => item.membershipId)
              .toSet(),
        ),
      );
      if (!mounted || selected == null || !_stillEligible(customerId)) return;
      await widget.customer.repository.addCustomerMembership(
        customerId,
        selected.id,
      );
      if (!mounted || !_stillEligible(customerId)) return;
      await _refresh();
    } catch (failure) {
      if (!mounted) return;
      if (widget.customer.isAccessDenied(failure)) {
        widget.customer.handleFailure(failure);
      } else {
        setState(() => _failure = '添加会员失败，请重试');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _remove(CustomerBenefit item) async {
    if (_busy || !widget.customer.canManage) return;
    final customerId = widget.customer.customerId!;
    setState(() {
      _busy = true;
      _failure = null;
    });
    try {
      await widget.customer.repository.removeCustomerMembership(
        customerId,
        item.membershipId,
      );
      if (!mounted || !_stillEligible(customerId)) return;
      await _refresh();
    } catch (failure) {
      if (!mounted) return;
      if (widget.customer.isAccessDenied(failure)) {
        widget.customer.handleFailure(failure);
      } else {
        setState(() => _failure = '移除会员失败，请重试');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _relations,
    builder: (context, _) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListTile(
          title: const Text('当前会员权益'),
          trailing: IconButton(
            tooltip: '添加当前会员',
            onPressed: _busy ? null : _add,
            icon: const Icon(Icons.add),
          ),
        ),
        if (_relations.items.isEmpty &&
            !_relations.busy &&
            _relations.error == null)
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Text('暂无当前会员权益'),
          ),
        for (final item in _relations.items)
          ListTile(
            title: Text(item.name),
            subtitle: Text(
              '${item.benefitsContent}\n更新 ${_updatedLabel(item.updatedAt)}',
            ),
            trailing: TextButton(
              onPressed: _busy ? null : () => _remove(item),
              child: const Text('移除'),
            ),
          ),
        if (_failure != null)
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Text('会员关系操作失败，请重试'),
          ),
        if (_relations.busy) const LinearProgressIndicator(),
        if (_relations.error != null || _relations.hasMore)
          TextButton(
            onPressed: _relations.busy ? null : _relations.loadNext,
            child: Text(
              _relations.error != null
                  ? '重试读取当前会员'
                  : '加载更多（共 ${_relations.total} 条）',
            ),
          ),
      ],
    ),
  );

  @override
  void dispose() {
    _relations.dispose();
    super.dispose();
  }
}

String _updatedLabel(DateTime value) =>
    value.toLocal().toIso8601String().split('.').first.replaceFirst('T', ' ');

class _MembershipPicker extends StatefulWidget {
  const _MembershipPicker({
    required this.customer,
    required this.existingMembershipIds,
  });

  final CustomerDetailController customer;
  final Set<int> existingMembershipIds;

  @override
  State<_MembershipPicker> createState() => _MembershipPickerState();
}

class _MembershipPickerState extends State<_MembershipPicker> {
  late final _items = widget.customer.collection<MembershipDefinition>(
    (_, page, size) =>
        widget.customer.repository.listMemberships(page: page, size: size),
  );

  @override
  void initState() {
    super.initState();
    unawaited(_items.loadNext());
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([_items, widget.customer]),
    builder: (context, _) => AlertDialog(
      title: const Text('选择会员'),
      content: SizedBox(
        height: 320,
        width: 400,
        child: !widget.customer.canManage
            ? const Center(child: Text('会员维护权限已失效'))
            : ListView(
                children: [
                  for (final item in _items.items)
                    ListTile(
                      title: Text(item.name),
                      subtitle: Text(
                        item.benefitsContent,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      enabled: !widget.existingMembershipIds.contains(item.id),
                      trailing: widget.existingMembershipIds.contains(item.id)
                          ? const Text('已添加')
                          : null,
                      onTap: widget.existingMembershipIds.contains(item.id)
                          ? null
                          : () => Navigator.of(context).pop(item),
                    ),
                  if (_items.items.isEmpty &&
                      !_items.busy &&
                      _items.error == null)
                    const ListTile(title: Text('暂无可选会员')),
                  if (_items.busy) const LinearProgressIndicator(),
                  if (_items.error != null || _items.hasMore)
                    TextButton(
                      onPressed: _items.busy ? null : _items.loadNext,
                      child: Text(
                        _items.error != null
                            ? '重试'
                            : '加载更多（共 ${_items.total} 项）',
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
    ),
  );

  @override
  void dispose() {
    _items.dispose();
    super.dispose();
  }
}

class CustomerMembershipCatalog extends StatefulWidget {
  const CustomerMembershipCatalog({
    super.key,
    required this.repository,
    required this.isAccessDenied,
    this.wrapEditor,
  });

  final CustomerRepository repository;
  final bool Function(Object) isAccessDenied;
  final Widget Function(Widget)? wrapEditor;

  @override
  State<CustomerMembershipCatalog> createState() =>
      _CustomerMembershipCatalogState();
}

class _CustomerMembershipCatalogState extends State<CustomerMembershipCatalog> {
  late final _items = CustomerPagedController<MembershipDefinition>(
    (_, page, size) =>
        widget.repository.listMemberships(page: page, size: size),
    isAccessDenied: widget.isAccessDenied,
  );
  bool _editing = false;

  @override
  void initState() {
    super.initState();
    unawaited(_items.loadNext());
  }

  Future<void> _edit([MembershipDefinition? member]) async {
    if (_editing) return;
    setState(() => _editing = true);
    try {
      final saved = await showDialog<bool>(
        context: context,
        builder: (_) {
          final editor = _MembershipDefinitionDialog(
            repository: widget.repository,
            isAccessDenied: widget.isAccessDenied,
            initial: member,
          );
          return widget.wrapEditor?.call(editor) ?? editor;
        },
      );
      if (!mounted) return;
      if (saved == false) {
        Navigator.of(context).pop();
        return;
      }
      if (saved != true) return;
      _items.reset();
      await _items.loadNext();
    } finally {
      if (mounted) setState(() => _editing = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _items,
    builder: (context, _) {
      final error = _items.error;
      final denied = error != null && widget.isAccessDenied(error);
      return AlertDialog(
        title: const Text('会员目录'),
        content: SizedBox(
          width: 420,
          height: 360,
          child: denied
              ? const Center(child: Text('会员目录权限已失效'))
              : ListView(
                  children: [
                    for (final member in _items.items)
                      ListTile(
                        title: Text(member.name),
                        subtitle: Text(
                          member.benefitsContent,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                        ),
                        onTap: _editing ? null : () => _edit(member),
                      ),
                    if (_items.busy) const LinearProgressIndicator(),
                    if (error != null || _items.hasMore)
                      TextButton(
                        onPressed: _items.busy ? null : _items.loadNext,
                        child: Text(
                          error != null
                              ? '重试读取会员'
                              : '加载更多（共 ${_items.total} 项）',
                        ),
                      ),
                  ],
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('返回'),
          ),
          if (!denied)
            TextButton(
              onPressed: _editing ? null : _edit,
              child: const Text('新建会员'),
            ),
        ],
      );
    },
  );

  @override
  void dispose() {
    _items.dispose();
    super.dispose();
  }
}

class _MembershipDefinitionDialog extends StatefulWidget {
  const _MembershipDefinitionDialog({
    required this.repository,
    required this.isAccessDenied,
    required this.initial,
  });

  final CustomerRepository repository;
  final MembershipDefinition? initial;
  final bool Function(Object) isAccessDenied;

  @override
  State<_MembershipDefinitionDialog> createState() =>
      _MembershipDefinitionDialogState();
}

class _MembershipDefinitionDialogState
    extends State<_MembershipDefinitionDialog> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.initial?.name);
  late final _benefits = TextEditingController(
    text: widget.initial?.benefitsContent,
  );
  bool _saving = false;
  bool _failure = false;

  Future<void> _save() async {
    if (_saving || _form.currentState?.validate() != true) return;
    setState(() {
      _saving = true;
      _failure = false;
    });
    try {
      await widget.repository.saveMembership(
        id: widget.initial?.id,
        name: _name.text.trim(),
        benefitsContent: _benefits.text.trim(),
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (failure) {
      if (!mounted) return;
      if (widget.isAccessDenied(failure)) {
        Navigator.of(context).pop(false);
      } else {
        setState(() {
          _saving = false;
          _failure = true;
        });
      }
    }
  }

  Widget _field(
    String label,
    TextEditingController controller,
    int limit, {
    int lines = 1,
  }) => ValueListenableBuilder(
    valueListenable: controller,
    builder: (_, value, _) => PaperTextField(
      label: label,
      controller: controller,
      enabled: !_saving,
      maxLines: lines,
      counterText: '${value.text.runes.length}/$limit',
      validator: (text) => CustomerFieldLimits.validationError(
        text ?? '',
        limit,
        required: true,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.initial == null ? '新建会员' : '编辑会员'),
    scrollable: true,
    content: Form(
      key: _form,
      child: Column(
        children: [
          _field('名称', _name, CustomerFieldLimits.membershipName),
          const SizedBox(height: 12),
          _field(
            '权益内容',
            _benefits,
            CustomerFieldLimits.benefitsContent,
            lines: 4,
          ),
          if (_failure) const Text('会员保存失败，请重试'),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: _saving ? null : () => Navigator.of(context).pop(),
        child: const Text('取消'),
      ),
      TextButton(onPressed: _saving ? null : _save, child: const Text('保存')),
    ],
  );

  @override
  void dispose() {
    _name.dispose();
    _benefits.dispose();
    super.dispose();
  }
}
