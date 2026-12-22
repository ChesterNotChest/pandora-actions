import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/ui/paper_date_time_field.dart';
import '../../../../core/errors/app_failure.dart';
import '../../../../core/people_lookup/people_lookup_page.dart';
import '../../../../core/people_lookup/people_lookup_repository.dart';
import '../customer_detail_controller.dart';
import '../customer_models.dart';

const List<String> _accessLabels = [
  '联系方式',
  '地址',
  '备注',
  '会员权益',
  '活动参与次数',
  '未中奖次数',
];

CustomerUserAccess _accessFrom(List<bool> enabled) => CustomerUserAccess(
  canViewContact: enabled[0],
  canViewAddress: enabled[1],
  canViewNotes: enabled[2],
  canViewMembership: enabled[3],
  canViewActivityParticipationCount: enabled[4],
  canViewNoWinCount: enabled[5],
);

class _BulkPerson {
  const _BulkPerson(this.person, this.userId);

  final LookupPerson person;
  final int userId;
  String get name => person.name;
}

class CustomerUserAccessSection extends StatefulWidget {
  const CustomerUserAccessSection({
    super.key,
    required this.customer,
    required this.directory,
    this.now,
  });

  final CustomerDetailController customer;
  final PeopleLookupRepository? directory;

  /// 可选时钟注入，仅用于测试批量收回时刻过期校验；默认取系统当前时间。
  final DateTime Function()? now;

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
  String? _notice;

  @override
  void initState() {
    super.initState();
    unawaited(_users.loadNext());
  }

  bool _sameScope(int generation, int customerId) =>
      widget.customer.generation == generation &&
      widget.customer.customerId == customerId &&
      widget.customer.canManage;

  Future<void> _edit([CustomerUser? existing]) async {
    if (_busy || !widget.customer.canManage) return;
    final customerId = widget.customer.customerId!;
    final generation = widget.customer.generation;
    setState(() {
      _busy = true;
      _notice = null;
    });
    try {
      if (existing == null) {
        final directory = widget.directory;
        if (directory == null) return;
        final picked = await showPeoplePicker(
          context,
          repository: directory,
          selected: const [],
          multiple: true,
          title: '选择授权员工',
        );
        if (!mounted ||
            picked == null ||
            picked.isEmpty ||
            !_sameScope(generation, customerId)) {
          return;
        }
        final people = <_BulkPerson>[];
        for (final person in picked) {
          final id = int.tryParse(person.id);
          if (id != null) people.add(_BulkPerson(person, id));
        }
        if (people.isEmpty || !mounted || !_sameScope(generation, customerId)) {
          return;
        }
        final changed = await showDialog<bool>(
          context: context,
          barrierDismissible: false,
          builder: (_) => _BulkAccessDialog(
            customer: widget.customer,
            customerId: customerId,
            generation: generation,
            directory: directory,
            people: people,
            now: widget.now,
          ),
        );
        if (!mounted || !_sameScope(generation, customerId)) return;
        if (changed == true) await _refresh();
        return;
      }
      if (!_sameScope(generation, customerId)) return;
      // 404（授权已收回）/409（已有授权）由弹窗分流后带回提示，关闭失效编辑。
      final notice = await showDialog<String>(
        context: context,
        builder: (_) => _AccessDialog(
          customer: widget.customer,
          customerId: customerId,
          user: existing,
          creating: false,
        ),
      );
      if (!mounted) return;
      if (notice != null) {
        setState(() => _notice = notice);
        await _refresh();
      } else if (widget.customer.customerId == customerId) {
        await _refresh();
      }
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
      _notice = null;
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
          for (final user in _users.items) _tile(user),
          if (_notice != null) Text(_notice!),
          if (_failed) const Text('收回授权失败，请重试'),
          if (_users.busy) const LinearProgressIndicator(),
          if (_users.error != null || _users.hasMore)
            TextButton(
              onPressed: _users.busy ? null : _users.loadNext,
              child: Text(
                _users.error != null ? '重试读取授权' : '加载更多（共 ${_users.total} 人）',
              ),
            ),
        ],
      );
    },
  );

  Widget _tile(CustomerUser user) {
    final subtitle = user.revokeAt == null
        ? '长期有效 · 创建 ${formatMinute(user.createdAt.toLocal())}'
        : '收回 ${formatMinute(user.revokeAt!.toLocal())} · 创建 ${formatMinute(user.createdAt.toLocal())}';
    final unknown = _displayName(user) == '未知人员';
    return ListTile(
      title: Text(_displayName(user)),
      subtitle: Text(unknown ? 'ID ${user.userId} · $subtitle' : subtitle),
      onTap: _busy ? null : () => _edit(user),
      trailing: TextButton(
        onPressed: _busy ? null : () => _revoke(user),
        child: const Text('收回'),
      ),
    );
  }

  @override
  void dispose() {
    _users.dispose();
    super.dispose();
  }
}

class _BulkAccessDialog extends StatefulWidget {
  const _BulkAccessDialog({
    required this.customer,
    required this.customerId,
    required this.generation,
    required this.directory,
    required this.people,
    this.now,
  });

  final CustomerDetailController customer;
  final int customerId;
  final int generation;
  final PeopleLookupRepository directory;
  final List<_BulkPerson> people;
  final DateTime Function()? now;

  @override
  State<_BulkAccessDialog> createState() => _BulkAccessDialogState();
}

class _BulkAccessDialogState extends State<_BulkAccessDialog> {
  final List<bool> _enabled = List<bool>.filled(_accessLabels.length, false);
  DateTime? _revokeAt;
  bool _saving = false;
  bool _locked = false;
  List<bool>? _fixedEnabled;
  DateTime? _fixedRevokeAt;
  final List<_BulkPerson> _people = [];
  final List<_BulkPerson> _remaining = [];
  final List<_BulkPerson> _succeeded = [];
  final List<({_BulkPerson person, String reason})> _failed = [];
  bool _showResult = false;
  bool _expired = false;

  @override
  void initState() {
    super.initState();
    _people.addAll(widget.people);
    _remaining.addAll(widget.people);
  }

  bool get _eligible =>
      widget.customer.canManage &&
      widget.customer.customerId == widget.customerId &&
      widget.customer.generation == widget.generation;

  CustomerUserAccess _currentAccess() =>
      _accessFrom(_locked ? _fixedEnabled! : _enabled);

  DateTime? _currentRevokeAt() => _locked ? _fixedRevokeAt : _revokeAt;

  DateTime _now() => widget.now?.call() ?? DateTime.now();

  bool _revokeExpired(DateTime? revokeAt) =>
      revokeAt != null && revokeAt.isBefore(earliestRevokeMinute(_now()));

  Future<void> _pickRevokeAt() async {
    if (_saving || _locked) return;
    final minimum = earliestRevokeMinute(_now());
    final picked = await showPaperDateTimePicker(
      context: context,
      initialDateTime: _revokeAt ?? minimum,
      helpText: '收回时刻',
      minimumDateTime: minimum,
    );
    if (!mounted || _saving || _locked || picked == null) return;
    if (_revokeAt != null &&
        picked.year == _revokeAt!.year &&
        picked.month == _revokeAt!.month &&
        picked.day == _revokeAt!.day &&
        picked.hour == _revokeAt!.hour &&
        picked.minute == _revokeAt!.minute) {
      return;
    }
    setState(() {
      _revokeAt = picked;
      _expired = false;
    });
  }

  void _clearRevokeAt() {
    if (_saving || _locked) return;
    setState(() {
      _revokeAt = null;
      _expired = false;
    });
  }

  bool get _canEditPeople => !_saving && !_locked && _eligible;

  void _replacePeople(List<_BulkPerson> people) {
    setState(() {
      _people
        ..clear()
        ..addAll(people);
      _remaining
        ..clear()
        ..addAll(people);
      _failed.clear();
      _showResult = false;
      _expired = false;
    });
  }

  void _removePerson(_BulkPerson person) {
    if (!_canEditPeople) return;
    _replacePeople([
      for (final candidate in _people)
        if (candidate.userId != person.userId) candidate,
    ]);
  }

  Future<void> _pickMorePeople() async {
    if (!_canEditPeople) return;
    final picked = await showPeoplePicker(
      context,
      repository: widget.directory,
      selected: [for (final person in _people) person.person],
      multiple: true,
      title: '选择授权员工',
    );
    if (!mounted ||
        !_canEditPeople ||
        widget.customer.generation != widget.generation ||
        widget.customer.customerId != widget.customerId ||
        picked == null) {
      return;
    }
    final next = <_BulkPerson>[];
    for (final person in picked) {
      final id = int.tryParse(person.id);
      if (id != null && !next.any((candidate) => candidate.userId == id)) {
        next.add(_BulkPerson(person, id));
      }
    }
    _replacePeople(next);
  }

  String _failureMessage(Object failure, {bool updating = false}) {
    final status = failure is AppFailure ? failure.statusCode : null;
    if (updating && status == 404) return '授权状态已变化，重试将重新创建';
    return revokeWriteFailureMessage(failure) ?? '授权保存失败，请重试';
  }

  void _recordSuccess(
    _BulkPerson person,
    CustomerUserAccess access,
    DateTime? revokeAt,
  ) {
    if (!_locked) {
      _locked = true;
      _fixedEnabled = List<bool>.from(_enabled);
      _fixedRevokeAt = revokeAt;
    }
    _succeeded.add(person);
    _remaining.removeWhere((candidate) => candidate.userId == person.userId);
  }

  void _stopOnExpired() {
    if (!mounted) return;
    setState(() {
      _saving = false;
      _showResult = true;
      _expired = true;
    });
  }

  void _stopOnAccessDenied(
    Object failure,
    List<_BulkPerson> targets,
    int index,
  ) {
    final unsubmitted = targets.sublist(index);
    final succeededNames = _succeeded.map((person) => person.name).join('、');
    final failedNames = _failed
        .map((entry) => '${entry.person.name} — ${entry.reason}')
        .join('、');
    final unsubmittedNames = unsubmitted.map((person) => person.name).join('、');
    final message =
        '本次成功：${succeededNames.isEmpty ? '无' : succeededNames}；'
        '${_failed.isEmpty ? '' : '本次失败：$failedNames；'}'
        '未提交：${unsubmittedNames.isEmpty ? '无' : unsubmittedNames}';
    ScaffoldMessenger.maybeOf(context)
        ?.showSnackBar(SnackBar(content: Text(message)));
    widget.customer.handleFailure(failure);
    if (mounted) Navigator.of(context).pop(_succeeded.isNotEmpty);
  }

  Future<void> _submit() async {
    if (_saving || _remaining.isEmpty) return;
    final access = _currentAccess();
    final revokeAt = _currentRevokeAt();
    if (_revokeExpired(revokeAt)) {
      _stopOnExpired();
      return;
    }
    final targets = List<_BulkPerson>.from(_remaining);
    setState(() {
      _saving = true;
      _failed.clear();
      _showResult = false;
      _expired = false;
    });
    for (var index = 0; index < targets.length; index++) {
      if (!mounted) return;
      if (!_eligible) {
        Navigator.of(context).pop();
        return;
      }
      if (_revokeExpired(revokeAt)) {
        _stopOnExpired();
        return;
      }
      final person = targets[index];
      try {
        await widget.customer.repository.createCustomerUser(
          widget.customerId,
          person.userId,
          access,
          revokeAt: revokeAt?.toUtc(),
        );
        if (!mounted) return;
        if (!_eligible) {
          Navigator.of(context).pop();
          return;
        }
        _recordSuccess(person, access, revokeAt);
      } catch (failure) {
        if (!mounted) return;
        if (!_eligible) {
          Navigator.of(context).pop();
          return;
        }
        if (widget.customer.isAccessDenied(failure)) {
          _stopOnAccessDenied(failure, targets, index);
          return;
        }
        final status = failure is AppFailure ? failure.statusCode : null;
        if (status == 409) {
          if (_revokeExpired(revokeAt)) {
            _stopOnExpired();
            return;
          }
          try {
            await widget.customer.repository.setCustomerUser(
              widget.customerId,
              person.userId,
              access,
              keepRevokeAt: false,
              revokeAt: revokeAt?.toUtc(),
            );
            if (!mounted) return;
            if (!_eligible) {
              Navigator.of(context).pop();
              return;
            }
            _recordSuccess(person, access, revokeAt);
          } catch (putFailure) {
            if (!mounted) return;
            if (!_eligible) {
              Navigator.of(context).pop();
              return;
            }
            if (widget.customer.isAccessDenied(putFailure)) {
              _stopOnAccessDenied(putFailure, targets, index);
              return;
            }
            _failed.add((
              person: person,
              reason: _failureMessage(putFailure, updating: true),
            ));
          }
        } else {
          _failed.add((person: person, reason: _failureMessage(failure)));
        }
      }
    }
    if (!mounted) return;
    if (_remaining.isEmpty) {
      if (_eligible) {
        Navigator.of(context).pop(true);
      } else {
        Navigator.of(context).pop();
      }
      return;
    }
    setState(() {
      _saving = false;
      _showResult = true;
    });
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.customer,
    builder: (context, _) {
      final locked = _saving || _locked;
      return PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop || !mounted) return;
          if (_saving) return;
          if (!_eligible) {
            Navigator.of(context).pop();
          } else if (_showResult) {
            Navigator.of(context).pop(_succeeded.isNotEmpty);
          } else {
            Navigator.of(context).pop(false);
          }
        },
        child: AlertDialog(
          key: const Key('customer-user-bulk-dialog'),
          title: Text('批量授权（${_people.length} 人）'),
          scrollable: true,
          content: !_eligible
              ? const Text('客户授权维护权限已失效')
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            children: [
                              for (final person in _people)
                                InputChip(
                                  key: ValueKey(
                                    'customer-user-bulk-selected-${person.userId}',
                                  ),
                                  label: Text(person.name),
                                  deleteButtonTooltipMessage:
                                      '移除 ${person.name}',
                                  onDeleted: _canEditPeople
                                      ? () => _removePerson(person)
                                      : null,
                                ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: '继续选择授权人员',
                          visualDensity: VisualDensity.compact,
                          onPressed: _canEditPeople ? _pickMorePeople : null,
                          icon: const Icon(Icons.person_add_outlined),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    for (var index = 0; index < _accessLabels.length; index++)
                      SwitchListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        visualDensity: VisualDensity.compact,
                        title: Text(_accessLabels[index]),
                        value: _enabled[index],
                        onChanged: locked
                            ? null
                            : (value) =>
                                  setState(() => _enabled[index] = value),
                      ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        const Expanded(child: Text('收回时刻')),
                        if (_revokeAt != null)
                          IconButton(
                            tooltip: '长期有效',
                            visualDensity: VisualDensity.compact,
                            onPressed: locked ? null : _clearRevokeAt,
                            icon: const Icon(Icons.clear_rounded, size: 20),
                          ),
                      ],
                    ),
                    InkWell(
                      key: const Key('customer-user-bulk-revoke-at'),
                      onTap: locked ? null : _pickRevokeAt,
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          isDense: true,
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 12,
                          ),
                          suffixIcon: Icon(
                            Icons.calendar_month_outlined,
                            size: 20,
                          ),
                        ),
                        child: Text(
                          _revokeAt == null
                              ? '长期有效'
                              : formatMinute(_revokeAt!).replaceAll('-', '.'),
                        ),
                      ),
                    ),
                    if (_saving) const LinearProgressIndicator(),
                    if (_showResult) ...[
                      const Divider(),
                      if (_expired)
                        Text(
                          _locked ? '本批收回时刻已过期，请关闭后重新发起' : '收回时刻已过期，请重新选择',
                          style: const TextStyle(color: Colors.red),
                        ),
                      if (_succeeded.isNotEmpty)
                        Text(
                          '成功：${_succeeded.map((person) => person.name).join('、')}',
                        ),
                      for (final failed in _failed)
                        Text('失败：${failed.person.name} — ${failed.reason}'),
                    ],
                  ],
                ),
          actions: !_eligible
              ? [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('关闭'),
                  ),
                ]
              : _showResult
              ? [
                  TextButton(
                    onPressed: _saving
                        ? null
                        : () =>
                              Navigator.of(context).pop(_succeeded.isNotEmpty),
                    child: const Text('关闭'),
                  ),
                  if (_remaining.isNotEmpty && !(_expired && _locked))
                    TextButton(
                      onPressed: _saving ? null : _submit,
                      child: Text('重试失败人员（${_remaining.length} 人）'),
                    ),
                ]
              : [
                  TextButton(
                    onPressed: _saving
                        ? null
                        : () => Navigator.of(context).pop(false),
                    child: const Text('取消'),
                  ),
                  TextButton(
                    onPressed: _saving || _people.isEmpty ? null : _submit,
                    child: const Text('保存'),
                  ),
                ],
        ),
      );
    },
  );
}

class _AccessDialog extends StatefulWidget {
  const _AccessDialog({
    required this.customer,
    required this.customerId,
    required this.user,
    required this.creating,
  });

  final CustomerDetailController customer;
  final int customerId;
  final CustomerUser user;
  final bool creating;

  @override
  State<_AccessDialog> createState() => _AccessDialogState();
}

class _AccessDialogState extends State<_AccessDialog> {
  late final List<bool> _enabled = [
    widget.user.access.canViewContact,
    widget.user.access.canViewAddress,
    widget.user.access.canViewNotes,
    widget.user.access.canViewMembership,
    widget.user.access.canViewActivityParticipationCount,
    widget.user.access.canViewNoWinCount,
  ];
  DateTime? _revokeAt;
  bool _revokeTouched = false;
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
  }

  Future<void> _pickRevokeAt() async {
    final picked = await showPaperDateTimePicker(
      context: context,
      initialDateTime: _revokeAt ?? DateTime.now(),
      helpText: '收回时刻',
      minimumDateTime: _createdAt,
    );
    if (!mounted || _saving || picked == null) return;
    if (_revokeAt != null &&
        picked.year == _revokeAt!.year &&
        picked.month == _revokeAt!.month &&
        picked.day == _revokeAt!.day &&
        picked.hour == _revokeAt!.hour &&
        picked.minute == _revokeAt!.minute) {
      return;
    }
    setState(() {
      _revokeAt = picked;
      _revokeTouched = true;
    });
  }

  void _clearRevokeAt() {
    setState(() {
      _revokeAt = null;
      _revokeTouched = true;
    });
  }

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
    final access = _accessFrom(_enabled);
    final repository = widget.customer.repository;
    try {
      if (widget.creating) {
        await repository.createCustomerUser(
          widget.customerId,
          widget.user.userId,
          access,
          revokeAt: _revokeAt?.toUtc(),
        );
      } else {
        await repository.setCustomerUser(
          widget.customerId,
          widget.user.userId,
          access,
          keepRevokeAt: !_revokeTouched,
          revokeAt: _revokeAt?.toUtc(),
        );
      }
      if (mounted && _eligible) Navigator.of(context).pop();
    } catch (failure) {
      if (!mounted || !_eligible) return;
      if (widget.customer.isAccessDenied(failure)) {
        Navigator.of(context).pop();
        widget.customer.handleFailure(failure);
        return;
      }
      // 404：授权已收回，关闭失效编辑并刷新；409：已有授权，关闭并刷新；
      // 400：保留草稿展示收回时间错误。
      final status = failure is AppFailure ? failure.statusCode : null;
      if (status == 404 || status == 409) {
        Navigator.of(context).pop(revokeWriteFailureMessage(failure));
        return;
      }
      setState(() {
        _saving = false;
        _failedMessage = revokeWriteFailureMessage(failure) ?? '授权保存失败，请重试';
      });
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.customer,
    builder: (context, _) => AlertDialog(
      title: Text(widget.creating ? '新增授权' : '编辑授权'),
      scrollable: true,
      content: !_eligible
          ? const Text('客户授权维护权限已失效')
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_displayName(widget.user)),
                Text('创建 ${formatMinute(_createdAt)}'),
                for (var index = 0; index < _accessLabels.length; index++)
                  SwitchListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    visualDensity: VisualDensity.compact,
                    title: Text(_accessLabels[index]),
                    value: _enabled[index],
                    onChanged: _saving
                        ? null
                        : (value) => setState(() => _enabled[index] = value),
                  ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Expanded(child: Text('收回时刻')),
                    if (_revokeAt != null)
                      IconButton(
                        tooltip: '长期有效',
                        visualDensity: VisualDensity.compact,
                        onPressed: _saving ? null : _clearRevokeAt,
                        icon: const Icon(Icons.clear_rounded, size: 20),
                      ),
                  ],
                ),
                InkWell(
                  key: const Key('customer-user-revoke-at'),
                  onTap: _saving ? null : _pickRevokeAt,
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 12,
                      ),
                      suffixIcon: Icon(Icons.calendar_month_outlined, size: 20),
                    ),
                    child: Text(
                      _revokeAt == null
                          ? '长期有效'
                          : formatMinute(_revokeAt!).replaceAll('-', '.'),
                    ),
                  ),
                ),
                if (_expiresImmediately)
                  const Text('保存后立即收回', style: TextStyle(color: Colors.red)),
                if (!_revokeAtValid)
                  const Text(
                    '收回时间无效（不得早于创建时刻）',
                    style: TextStyle(color: Colors.red),
                  ),
                if (_failedMessage != null)
                  Text(
                    _failedMessage!,
                    style: const TextStyle(color: Colors.red),
                  ),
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
