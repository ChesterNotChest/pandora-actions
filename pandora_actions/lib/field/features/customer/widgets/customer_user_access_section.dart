import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/people_lookup/people_lookup_page.dart';
import '../../../../core/people_lookup/people_lookup_repository.dart';
import '../customer_detail_controller.dart';
import '../customer_models.dart';

class CustomerUserAccessSection extends StatefulWidget {
  const CustomerUserAccessSection({
    super.key,
    required this.customer,
    required this.directory,
  });

  final CustomerDetailController customer;
  final PeopleLookupRepository? directory;

  @override
  State<CustomerUserAccessSection> createState() =>
      _CustomerUserAccessSectionState();
}

class _CustomerUserAccessSectionState extends State<CustomerUserAccessSection> {
  late final _users = widget.customer.collection<CustomerUser>(
    (id, page, size) => widget.customer.repository.listCustomerUsers(
      id,
      page: page,
      size: size,
    ),
  );
  bool _busy = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    unawaited(_users.loadNext());
  }

  Future<void> _edit([CustomerUser? existing]) async {
    if (_busy || !widget.customer.canManage) return;
    final customerId = widget.customer.customerId!;
    setState(() => _busy = true);
    try {
      CustomerUser? user = existing;
      final directory = widget.directory;
      if (user == null && directory != null) {
        final picked = await showPeoplePicker(
          context,
          repository: directory,
          selected: const [],
          multiple: false,
          title: '选择授权员工',
        );
        if (!mounted ||
            !widget.customer.canManage ||
            widget.customer.customerId != customerId ||
            picked == null ||
            picked.isEmpty) {
          return;
        }
        final person = picked.single;
        final id = int.tryParse(person.id);
        if (id == null) return;
        user = (
          userId: id,
          name: person.name,
          access: const CustomerUserAccess(),
        );
      }
      if (user == null ||
          !mounted ||
          !widget.customer.canManage ||
          widget.customer.customerId != customerId) {
        return;
      }
      final selected = user;
      final saved = await showDialog<bool>(
        context: context,
        builder: (_) => _AccessDialog(
          customer: widget.customer,
          customerId: customerId,
          user: selected,
        ),
      );
      if (mounted && saved == true) await _refresh();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _refresh() async {
    _users.reset();
    await _users.loadNext();
  }

  Future<void> _revoke(CustomerUser user) async {
    if (_busy || !widget.customer.canManage) return;
    final customerId = widget.customer.customerId!;
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      await widget.customer.repository.removeCustomerUser(
        customerId,
        user.userId,
      );
      if (mounted) await _refresh();
    } catch (failure) {
      if (!mounted) return;
      if (widget.customer.isAccessDenied(failure)) {
        widget.customer.handleFailure(failure);
      } else {
        setState(() => _failed = true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _users,
    builder: (context, _) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListTile(
          title: const Text('人员授权'),
          trailing: IconButton(
            tooltip: '添加授权人员',
            onPressed: _busy || widget.directory == null ? null : _edit,
            icon: const Icon(Icons.person_add_outlined),
          ),
        ),
        for (final user in _users.items)
          ListTile(
            title: Text(_displayName(user)),
            subtitle: _displayName(user) == '未知人员'
                ? Text('ID ${user.userId}')
                : null,
            onTap: _busy ? null : () => _edit(user),
            trailing: TextButton(
              onPressed: _busy ? null : () => _revoke(user),
              child: const Text('撤销'),
            ),
          ),
        if (_failed) const Text('撤销授权失败，请重试'),
        if (_users.busy) const LinearProgressIndicator(),
        if (_users.error != null || _users.hasMore)
          TextButton(
            onPressed: _users.busy ? null : _users.loadNext,
            child: Text(
              _users.error != null ? '重试读取授权' : '加载更多（共 ${_users.total} 人）',
            ),
          ),
      ],
    ),
  );

  @override
  void dispose() {
    _users.dispose();
    super.dispose();
  }
}

class _AccessDialog extends StatefulWidget {
  const _AccessDialog({
    required this.customer,
    required this.customerId,
    required this.user,
  });

  final CustomerDetailController customer;
  final int customerId;
  final CustomerUser user;

  @override
  State<_AccessDialog> createState() => _AccessDialogState();
}

class _AccessDialogState extends State<_AccessDialog> {
  late final List<bool> _enabled = [
    widget.user.access.canViewContact,
    widget.user.access.canViewAddress,
    widget.user.access.canViewNotes,
    widget.user.access.canViewMembership,
  ];
  static const _labels = ['联系方式', '地址', '备注', '会员权益'];
  bool _saving = false;
  bool _failed = false;

  bool get _eligible =>
      widget.customer.canManage &&
      widget.customer.customerId == widget.customerId;

  Future<void> _save() async {
    if (_saving || !_eligible) return;
    setState(() {
      _saving = true;
      _failed = false;
    });
    try {
      await widget.customer.repository.setCustomerUser(
        widget.customerId,
        widget.user.userId,
        CustomerUserAccess(
          canViewContact: _enabled[0],
          canViewAddress: _enabled[1],
          canViewNotes: _enabled[2],
          canViewMembership: _enabled[3],
        ),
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

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.customer,
    builder: (context, _) => AlertDialog(
      title: const Text('人员授权'),
      scrollable: true,
      content: !_eligible
          ? const Text('客户授权维护权限已失效')
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_displayName(widget.user)),
                for (var index = 0; index < _labels.length; index++)
                  SwitchListTile(
                    title: Text(_labels[index]),
                    value: _enabled[index],
                    onChanged: _saving
                        ? null
                        : (value) => setState(() => _enabled[index] = value),
                  ),
                if (_failed) const Text('授权保存失败，请重试'),
              ],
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
}

String _displayName(CustomerUser user) {
  final name = user.name?.trim() ?? '';
  return name.isEmpty ? '未知人员' : name;
}
