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
  late final _contracts = widget.customer.collection<ManagedCustomerMembership>(
    (id, page, size) => widget.customer.repository.listCustomerMemberships(
      id,
      page: page,
      size: size,
    ),
  );
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    unawaited(_contracts.loadNext());
  }

  Future<void> _edit([ManagedCustomerMembership? initial]) async {
    if (_busy || !widget.customer.canManage) return;
    final customerId = widget.customer.customerId!;
    setState(() => _busy = true);
    try {
      final result = await showDialog<bool>(
        context: context,
        builder: (_) => _ContractDialog(
          customer: widget.customer,
          customerId: customerId,
          initial: initial,
        ),
      );
      if (!mounted || result != true) return;
      _contracts.reset();
      await _contracts.loadNext();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _contracts,
    builder: (context, _) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListTile(
          title: const Text('会员合同管理'),
          trailing: IconButton(
            tooltip: '添加会员合同',
            onPressed: _busy ? null : _edit,
            icon: const Icon(Icons.add),
          ),
        ),
        for (final contract in _contracts.items)
          ListTile(
            title: Text(contract.values.contractNo),
            subtitle: Text(
              '${_date(contract.values.startsOn)} 至 ${_date(contract.values.endsOn)}',
            ),
            onTap: _busy ? null : () => _edit(contract),
          ),
        if (_contracts.busy) const LinearProgressIndicator(),
        if (_contracts.error != null || _contracts.hasMore)
          TextButton(
            onPressed: _contracts.busy ? null : _contracts.loadNext,
            child: Text(
              _contracts.error != null
                  ? '重试读取合同'
                  : '加载更多（共 ${_contracts.total} 条）',
            ),
          ),
      ],
    ),
  );

  @override
  void dispose() {
    _contracts.dispose();
    super.dispose();
  }
}

String _date(DateTime value) => value.toIso8601String().split('T').first;

class _ContractDialog extends StatefulWidget {
  const _ContractDialog({
    required this.customer,
    required this.customerId,
    required this.initial,
  });

  final CustomerDetailController customer;
  final int customerId;
  final ManagedCustomerMembership? initial;

  @override
  State<_ContractDialog> createState() => _ContractDialogState();
}

class _ContractDialogState extends State<_ContractDialog> {
  final _form = GlobalKey<FormState>();
  late final _number = TextEditingController(
    text: widget.initial?.values.contractNo,
  );
  late int? _membershipId = widget.initial?.values.membershipId;
  String? _membershipName;
  late DateTime? _signed = widget.initial?.values.signedOn;
  late DateTime? _starts = widget.initial?.values.startsOn;
  late DateTime? _ends = widget.initial?.values.endsOn;
  bool _saving = false;
  bool _attempted = false;
  bool _failed = false;

  bool get _eligible =>
      widget.customer.canManage &&
      widget.customer.customerId == widget.customerId;

  Future<void> _selectMembership() async {
    final selected = await showDialog<MembershipDefinition>(
      context: context,
      builder: (_) => _MembershipPicker(customer: widget.customer),
    );
    if (!mounted || !_eligible || selected == null) return;
    setState(() {
      _membershipId = selected.id;
      _membershipName = selected.name;
    });
  }

  Future<void> _pick(DateTime? value, ValueChanged<DateTime> update) async {
    final chosen = await showDatePicker(
      context: context,
      initialDate: value,
      firstDate: DateTime(1),
      lastDate: DateTime(9999, 12, 31),
      initialEntryMode: DatePickerEntryMode.calendarOnly,
    );
    if (mounted && _eligible && chosen != null) setState(() => update(chosen));
  }

  Future<void> _save() async {
    if (_saving || !_eligible) return;
    setState(() => _attempted = true);
    if (_form.currentState?.validate() != true ||
        _membershipId == null ||
        _signed == null ||
        _starts == null ||
        _ends == null ||
        _starts!.isAfter(_ends!)) {
      return;
    }
    setState(() {
      _saving = true;
      _failed = false;
    });
    try {
      await widget.customer.repository.saveCustomerMembership(
        widget.customerId,
        (
          membershipId: _membershipId!,
          contractNo: _number.text.trim(),
          signedOn: _signed!,
          startsOn: _starts!,
          endsOn: _ends!,
        ),
        relationId: widget.initial?.relationId,
      );
      if (mounted && _eligible) Navigator.of(context).pop(true);
    } catch (failure) {
      if (!mounted || !_eligible) return;
      if (widget.customer.isAccessDenied(failure)) {
        Navigator.of(context).pop();
        widget.customer.handleFailure(failure);
      } else {
        setState(() {
          _saving = false;
          _failed = true;
        });
      }
    }
  }

  Widget _dateInput(
    String label,
    DateTime? value,
    ValueChanged<DateTime> update,
  ) => ListTile(
    title: Text(value == null ? label : '$label · ${_date(value)}'),
    subtitle: _attempted && value == null ? const Text('请选择日期') : null,
    onTap: _saving ? null : () => _pick(value, update),
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.customer,
    builder: (context, _) => AlertDialog(
      title: const Text('会员合同'),
      scrollable: true,
      content: !_eligible
          ? const Text('合同维护权限已失效')
          : Form(
              key: _form,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ListTile(
                    title: Text(
                      _membershipName ??
                          (_membershipId == null ? '选择会员' : '沿用原会员（可更换）'),
                    ),
                    subtitle: _attempted && _membershipId == null
                        ? const Text('请选择会员')
                        : null,
                    onTap: _saving ? null : _selectMembership,
                  ),
                  ValueListenableBuilder(
                    valueListenable: _number,
                    builder: (_, value, _) => PaperTextField(
                      label: '合同编号',
                      controller: _number,
                      enabled: !_saving,
                      counterText:
                          '${value.text.runes.length}/${CustomerFieldLimits.contractNo}',
                      validator: (text) => CustomerFieldLimits.validationError(
                        text ?? '',
                        CustomerFieldLimits.contractNo,
                        required: true,
                      ),
                    ),
                  ),
                  _dateInput('签订日期', _signed, (value) => _signed = value),
                  _dateInput('开始日期', _starts, (value) => _starts = value),
                  _dateInput('结束日期', _ends, (value) => _ends = value),
                  if (_attempted &&
                      _starts != null &&
                      _ends != null &&
                      _starts!.isAfter(_ends!))
                    const Text('结束日期不能早于开始日期'),
                  if (_failed) const Text('保存失败，请重试'),
                ],
              ),
            ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        if (_eligible)
          TextButton(
            onPressed: _saving ? null : _save,
            child: const Text('保存'),
          ),
      ],
    ),
  );

  @override
  void dispose() {
    _number.dispose();
    super.dispose();
  }
}

class _MembershipPicker extends StatefulWidget {
  const _MembershipPicker({required this.customer});
  final CustomerDetailController customer;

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
                      onTap: () => Navigator.of(context).pop(item),
                    ),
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
