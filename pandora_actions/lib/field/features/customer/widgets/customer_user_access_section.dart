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
      includeInactive: true,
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
      if (user == null) {
        final directory = widget.directory;
        if (directory != null) {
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
            active: true,
            createdAt: DateTime.now(),
            revokeAt: null,
            disabledAt: null,
          );
        }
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
          mode: existing == null
              ? _AccessMode.create
              : customerUserStateOf(selected) == CustomerUserState.active
              ? _AccessMode.update
              : _AccessMode.regrant,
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
    builder: (context, _) {
      final active = <CustomerUser>[];
      final revoked = <CustomerUser>[];
      final expired = <CustomerUser>[];
      for (final user in _users.items) {
        switch (customerUserStateOf(user)) {
          case CustomerUserState.active:
            active.add(user);
          case CustomerUserState.revoked:
            revoked.add(user);
          case CustomerUserState.expired:
            expired.add(user);
        }
      }
      return Column(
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
          for (final user in active) _tile(user),
          if (revoked.isNotEmpty) const _GroupHeader('人工撤销'),
          for (final user in revoked) _tile(user),
          if (expired.isNotEmpty) const _GroupHeader('已到期待清理'),
          for (final user in expired) _tile(user),
          if (_failed) const Text('撤销授权失败，请重试'),
          if (_users.busy) const LinearProgressIndicator(),
          if (_users.error != null || _users.hasMore)
            TextButton(
              onPressed: _users.busy ? null : _users.loadNext,
              child: Text(
                _users.error != null
                    ? '重试读取授权'
                    : '加载更多（共 ${_users.total} 人）',
              ),
            ),
        ],
      );
    },
  );

  Widget _tile(CustomerUser user) {
    final state = customerUserStateOf(user);
    final subtitle = switch (state) {
      CustomerUserState.active => user.revokeAt == null
          ? '长期有效 · 创建 ${formatMinute(user.createdAt.toLocal())}'
          : '收回 ${formatMinute(user.revokeAt!.toLocal())} · 创建 ${formatMinute(user.createdAt.toLocal())}',
      CustomerUserState.revoked =>
        '已撤销 ${formatMinute(user.disabledAt!.toLocal())} · 收回 ${user.revokeAt == null ? '长期有效' : formatMinute(user.revokeAt!.toLocal())}',
      CustomerUserState.expired =>
        '已到期待清理 · 收回 ${formatMinute(user.revokeAt!.toLocal())}',
    };
    final unknown = _displayName(user) == '未知人员';
    return ListTile(
      title: Text(_displayName(user)),
      subtitle: Text(unknown ? 'ID ${user.userId} · $subtitle' : subtitle),
      onTap: _busy ? null : () => _edit(user),
      trailing: TextButton(
        onPressed: _busy ? null : () => _revoke(user),
        child: const Text('撤销'),
      ),
    );
  }

  @override
  void dispose() {
    _users.dispose();
    super.dispose();
  }
}

class _GroupHeader extends StatelessWidget {
  const _GroupHeader(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
    child: Text(
      label,
      style: Theme.of(context).textTheme.labelMedium?.copyWith(
        color: Theme.of(context).colorScheme.primary,
      ),
    ),
  );
}

enum _AccessMode { create, update, regrant }

class _AccessDialog extends StatefulWidget {
  const _AccessDialog({
    required this.customer,
    required this.customerId,
    required this.user,
    required this.mode,
  });

  final CustomerDetailController customer;
  final int customerId;
  final CustomerUser user;
  final _AccessMode mode;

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
  DateTime? _revokeAt;
  bool _revokeTouched = false;
  int _revokeHour = 0;
  int _revokeMinute = 0;
  DateTime? _revokeDate;
  bool _saving = false;
  String? _failedMessage;

  bool get _eligible =>
      widget.customer.canManage &&
      widget.customer.customerId == widget.customerId;

  DateTime get _createdAt => widget.user.createdAt.toLocal();

  @override
  void initState() {
    super.initState();
    _revokeAt = widget.user.revokeAt?.toLocal();
    final earliest = earliestRevokeMinute(_createdAt);
    _revokeHour = earliest.hour;
    _revokeMinute = earliest.minute;
  }

  /// 收回时间不得早于创建时刻：秒或毫秒非零时向上取整到下一分钟，
  /// 恰好整分钟取该分钟。
  bool _selectDay(DateTime day) {
    final earliest = earliestRevokeMinute(_createdAt);
    final sameDay = _isSameDay(day, earliest);
    final hour = sameDay ? earliest.hour : 0;
    final minute = sameDay ? earliest.minute : 0;
    setState(() {
      _revokeDate = day;
      _revokeHour = hour;
      _revokeMinute = minute;
      _revokeAt = DateTime(day.year, day.month, day.day, hour, minute);
      _revokeTouched = true;
    });
    return true;
  }

  void _selectTime(int hour, int minute) {
    final day = _revokeDate ?? _createdAt;
    setState(() {
      _revokeHour = hour;
      _revokeMinute = minute;
      _revokeAt = DateTime(day.year, day.month, day.day, hour, minute);
      _revokeTouched = true;
    });
  }

  void _clearRevokeAt() {
    setState(() {
      _revokeAt = null;
      _revokeTouched = true;
    });
  }

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  /// 时刻选择面板：创建当天的合法分钟从 earliest 开始，禁止更早分钟。
  bool get _pickingSameDayAsCreation =>
      _revokeDate != null && _isSameDay(_revokeDate!, earliestRevokeMinute(_createdAt));

  bool get _expiresImmediately {
    if (!_revokeTouched || _revokeAt == null) return false;
    final now = DateTime.now();
    return _revokeAt!.isBefore(now) &&
        !_revokeAt!.isBefore(earliestRevokeMinute(_createdAt));
  }

  bool get _revokeAtValid =>
      !_revokeTouched ||
      _revokeAt == null ||
      !_revokeAt!.isBefore(earliestRevokeMinute(_createdAt));

  Future<void> _save() async {
    if (_saving || !_eligible) return;
    if (!_revokeAtValid) {
      setState(() => _failedMessage = '收回时间无效（不得早于创建时刻）');
      return;
    }
    setState(() {
      _saving = true;
      _failedMessage = null;
    });
    final access = CustomerUserAccess(
      canViewContact: _enabled[0],
      canViewAddress: _enabled[1],
      canViewNotes: _enabled[2],
      canViewMembership: _enabled[3],
    );
    final repository = widget.customer.repository;
    try {
      switch (widget.mode) {
        case _AccessMode.create:
          await repository.createCustomerUser(
            widget.customerId,
            widget.user.userId,
            access,
            revokeAt: _revokeAt?.toUtc(),
          );
        case _AccessMode.update:
          await repository.setCustomerUser(
            widget.customerId,
            widget.user.userId,
            access,
            keepRevokeAt: !_revokeTouched,
            revokeAt: _revokeAt?.toUtc(),
          );
        case _AccessMode.regrant:
          await repository.regrantCustomerUser(
            widget.customerId,
            widget.user.userId,
            access,
            keepRevokeAt: !_revokeTouched,
            revokeAt: _revokeAt?.toUtc(),
          );
      }
      if (mounted && _eligible) Navigator.of(context).pop(true);
    } catch (failure) {
      if (!mounted || !_eligible) return;
      if (widget.customer.isAccessDenied(failure)) {
        Navigator.of(context).pop();
        widget.customer.handleFailure(failure);
        return;
      }
      setState(() {
        _saving = false;
        _failedMessage =
            revokeWriteFailureMessage(failure) ?? '授权保存失败，请重试';
      });
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.customer,
    builder: (context, _) => AlertDialog(
      title: Text(
        switch (widget.mode) {
          _AccessMode.create => '新增授权',
          _AccessMode.update => '编辑授权',
          _AccessMode.regrant => '重授授权',
        },
      ),
      scrollable: true,
      content: !_eligible
          ? const Text('客户授权维护权限已失效')
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_displayName(widget.user)),
                Text('创建 ${formatMinute(_createdAt)}'),
                if (customerUserStateOf(widget.user) !=
                    CustomerUserState.active)
                  Text(
                    customerUserStateOf(widget.user) ==
                            CustomerUserState.revoked
                        ? '已人工撤销，重授后恢复'
                        : '已到期待清理，重授后恢复',
                  ),
                for (var index = 0; index < _labels.length; index++)
                  SwitchListTile(
                    title: Text(_labels[index]),
                    value: _enabled[index],
                    onChanged: _saving
                        ? null
                        : (value) => setState(() => _enabled[index] = value),
                  ),
                Text(
                  _revokeAt == null
                      ? '收回时间：长期有效'
                      : '收回时间：${formatMinute(_revokeAt!)}',
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    TextButton(
                      onPressed: _saving
                          ? null
                          : () async {
                              final day = await showDatePicker(
                                context: context,
                                initialDate: _revokeDate ?? _createdAt,
                                firstDate: DateTime(
                                  _createdAt.year,
                                  _createdAt.month,
                                  _createdAt.day,
                                ),
                                lastDate: DateTime(
                                  _createdAt.year + 10,
                                  _createdAt.month,
                                  _createdAt.day,
                                ),
                              );
                              if (day != null) _selectDay(day);
                            },
                      child: const Text('设置收回时间'),
                    ),
                    if (_revokeAt != null)
                      TextButton(
                        onPressed: _saving ? null : _clearRevokeAt,
                        child: const Text('清空收回时间（长期有效）'),
                      ),
                  ],
                ),
                if (_revokeAt != null) ...[
                  Row(
                    children: [
                      const Text('时刻'),
                      const SizedBox(width: 8),
                      DropdownButton<int>(
                        value: _revokeHour,
                        items: [
                          for (var hour = 0; hour < 24; hour++)
                            if (!_pickingSameDayAsCreation ||
                                hour >= earliestRevokeMinute(_createdAt).hour)
                              DropdownMenuItem(
                                value: hour,
                                child: Text(hour.toString().padLeft(2, '0')),
                              ),
                        ],
                        onChanged: _saving
                            ? null
                            : (hour) => _selectTime(hour!, _revokeMinute),
                      ),
                      const Text(' : '),
                      DropdownButton<int>(
                        value: _revokeMinute,
                        items: [
                          for (var minute = 0; minute < 60; minute++)
                            if (!_pickingSameDayAsCreation ||
                                _revokeHour >
                                    earliestRevokeMinute(_createdAt).hour ||
                                minute >=
                                    earliestRevokeMinute(_createdAt).minute)
                              DropdownMenuItem(
                                value: minute,
                                child: Text(
                                  minute.toString().padLeft(2, '0'),
                                ),
                              ),
                        ],
                        onChanged: _saving
                            ? null
                            : (minute) => _selectTime(_revokeHour, minute!),
                      ),
                    ],
                  ),
                  if (_expiresImmediately)
                    const Text('保存后立即收回', style: TextStyle(color: Colors.red)),
                ],
                if (!_revokeAtValid)
                  const Text(
                    '收回时间无效（不得早于创建时刻）',
                    style: TextStyle(color: Colors.red),
                  ),
                if (_failedMessage != null)
                  Text(_failedMessage!, style: const TextStyle(color: Colors.red)),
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

/// 本地时间显示到分钟；提交值保持 UTC。
String formatMinute(DateTime value) {
  String two(int value) => value.toString().padLeft(2, '0');
  return '${value.year}-${two(value.month)}-${two(value.day)} '
      '${two(value.hour)}:${two(value.minute)}';
}
