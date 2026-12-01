import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pandora_actions/admin/shell/admin_long_text.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import '../personnel_list_controller.dart';
import '../personnel_models.dart';
import '../employee_contract_controller.dart';
import '../employee_contract_models.dart';
import 'personnel_status_chip.dart';

/// 人员列表 —— 左栏常驻表格；命中到期提醒的员工在状态旁显示提醒 chip。
class PersonnelListView extends StatelessWidget {
  const PersonnelListView({
    super.key,
    required this.controller,
    required this.onOpenDetail,
    this.selectedUserId,
    this.reminderController,
  });
  final PersonnelListController controller;
  final Future<void> Function(Personnel) onOpenDetail;
  final String? selectedUserId;

  /// 合同到期提醒控制器；未注入时不显示提醒 chip。
  final EmployeeContractReminderController? reminderController;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Expanded(
        child: PagedListView<Personnel>(
          controller: controller.paged,
          itemBuilder: (context, person, index) => person.isRoot
              ? const SizedBox.shrink()
              : _PersonnelRow(
                  person: person,
                  selected: person.id == selectedUserId,
                  onOpen: () => onOpenDetail(person),
                  reminderController: reminderController,
                ),
          separatorBuilder: (context, index) =>
              controller.paged.items[index].isRoot ||
                  controller.paged.items[index + 1].isRoot
              ? const SizedBox.shrink()
              : Divider(height: 1, color: AppTheme.colors(context).hairline),
          footer: PaperListFooter(
            isLoading: controller.isLoadingNext,
            error: controller.nextPageErrorMessage,
            hasMore: controller.hasMore,
            onRetry: controller.loadMore,
            endLabel: '已到最后一页',
          ),
        ),
      ),
    ],
  );
}

class PersonnelRootSection extends StatelessWidget {
  const PersonnelRootSection({
    super.key,
    required this.controller,
    required this.onOpenDetail,
    this.reminderController,
  });
  final PersonnelListController controller;
  final EmployeeContractReminderController? reminderController;
  final Future<void> Function(Personnel) onOpenDetail;
  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      children: [
        if (controller.rootFailure != null)
          TextButton(
            onPressed: controller.refreshRootPersonnel,
            child: const Text('顶层人员读取失败，重试'),
          ),
        for (final root in controller.rootPersonnel)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ActionChip(
                  backgroundColor: Theme.of(context).colorScheme.surface,
                  label: Text('${root.name} · ${root.position.label}'),
                  onPressed: () => unawaited(onOpenDetail(root)),
                ),
                _ContractReminderChip.forPerson(root, reminderController),
              ],
            ),
          ),
      ],
    ),
  );
}

class PersonnelTableHeader extends StatelessWidget {
  const PersonnelTableHeader({super.key, required this.controller});
  final PersonnelListController controller;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (final entry in <(String, PersonnelSortColumn)>[
        ('姓名', PersonnelSortColumn.realName),
        ('职位', PersonnelSortColumn.position),
        ('登录名', PersonnelSortColumn.username),
        ('电话', PersonnelSortColumn.phone),
        ('状态', PersonnelSortColumn.status),
      ])
        Expanded(
          child: _HeaderCell(
            label: entry.$1,
            column: entry.$2,
            controller: controller,
          ),
        ),
    ],
  );
}

/// 行级合同到期提醒 chip：命中 [EmployeeContractReminderController] 的员工
/// 显示「合同 N 天后到期」；未注入控制器、未命中或加载中都不占位。
class _ContractReminderChip extends StatelessWidget {
  const _ContractReminderChip({required this.daysRemaining});

  final int daysRemaining;

  static Widget forPerson(
    Personnel person,
    EmployeeContractReminderController? reminderController,
  ) {
    final EmployeeContractReminder? reminder = reminderController?.reminderFor(
      person.id,
    );
    if (reminder == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: _ContractReminderChip(daysRemaining: reminder.daysRemaining),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: Color.alphaBlend(
          colors.butter.withValues(alpha: 0.6),
          colors.surface,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.hairline, width: AppStroke.hair),
      ),
      child: Text('合同 $daysRemaining 天后到期', style: text.nav),
    );
  }
}

class _HeaderCell extends StatelessWidget {
  const _HeaderCell({
    required this.label,
    required this.column,
    required this.controller,
  });
  final String label;
  final PersonnelSortColumn column;
  final PersonnelListController controller;

  void _sort() {
    final query = controller.query;
    if (query.sortBy != column) {
      unawaited(
        controller.applyQuery(
          query.copyWith(
            sortBy: column,
            sortDirection: PersonnelSortDirection.asc,
          ),
        ),
      );
    } else if (query.sortDirection == PersonnelSortDirection.asc) {
      unawaited(
        controller.applyQuery(
          query.copyWith(sortDirection: PersonnelSortDirection.desc),
        ),
      );
    } else {
      unawaited(controller.applyQuery(query.copyWith(clearSort: true)));
    }
  }

  Future<void> _filter(BuildContext context) async {
    final query = controller.query;
    if (column == PersonnelSortColumn.position ||
        column == PersonnelSortColumn.status) {
      final positions = Set<PositionName>.of(query.positions);
      final statuses = Set<PersonnelStatus>.of(query.statuses);
      final result = await showDialog<bool>(
        context: context,
        builder: (context) => StatefulBuilder(
          builder: (context, update) => AlertDialog(
            title: Text('筛选$label'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (column == PersonnelSortColumn.position)
                    for (final value in PositionName.values)
                      CheckboxListTile(
                        title: Text(value.label),
                        value: positions.contains(value),
                        onChanged: (checked) => update(() {
                          if (checked == true) {
                            positions.add(value);
                          } else {
                            positions.remove(value);
                          }
                        }),
                      ),
                  if (column == PersonnelSortColumn.status)
                    for (final value in PersonnelStatus.values)
                      CheckboxListTile(
                        title: Text(value.label),
                        value: statuses.contains(value),
                        onChanged: (checked) => update(() {
                          if (checked == true) {
                            statuses.add(value);
                          } else {
                            statuses.remove(value);
                          }
                        }),
                      ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  positions.clear();
                  statuses.clear();
                  Navigator.pop(context, true);
                },
                child: const Text('清除此列'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('取消'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('应用'),
              ),
            ],
          ),
        ),
      );
      if (result == true) {
        await controller.applyQuery(
          column == PersonnelSortColumn.position
              ? query.copyWith(positions: positions)
              : query.copyWith(
                  statuses: statuses,
                  status: PersonnelStatusFilter.all,
                ),
        );
      }
      return;
    }
    final initial = switch (column) {
      PersonnelSortColumn.realName => query.nameContains,
      PersonnelSortColumn.username => query.usernameContains,
      PersonnelSortColumn.phone => query.phoneContains,
      _ => '',
    };
    final max = switch (column) {
      PersonnelSortColumn.realName => 32,
      PersonnelSortColumn.username => 64,
      _ => 32,
    };
    final result = await showDialog<String>(
      context: context,
      builder: (context) =>
          _TextFilterDialog(label: label, initial: initial, max: max),
    );
    if (result == null) return;
    final next = switch (column) {
      PersonnelSortColumn.realName => query.copyWith(nameContains: result),
      PersonnelSortColumn.username => query.copyWith(usernameContains: result),
      PersonnelSortColumn.phone => query.copyWith(phoneContains: result),
      _ => query,
    };
    await controller.applyQuery(next);
  }

  @override
  Widget build(BuildContext context) {
    final active = controller.query.sortBy == column;
    final filtered = switch (column) {
      PersonnelSortColumn.realName =>
        controller.query.nameContains.trim().isNotEmpty,
      PersonnelSortColumn.position => controller.query.positions.isNotEmpty,
      PersonnelSortColumn.username =>
        controller.query.usernameContains.trim().isNotEmpty,
      PersonnelSortColumn.phone =>
        controller.query.phoneContains.trim().isNotEmpty,
      PersonnelSortColumn.status => controller.query.statuses.isNotEmpty,
    };
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: TextButton(
            key: Key('personnel-sort-${column.name}'),
            onPressed: _sort,
            style: TextButton.styleFrom(
              padding: EdgeInsets.zero,
              minimumSize: Size.zero,
            ),
            child: Text(
              '$label${active ? (controller.query.sortDirection == PersonnelSortDirection.asc ? ' ↑' : ' ↓') : ' ↕'}',
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
        IconButton(
          key: Key('personnel-filter-${column.name}'),
          tooltip: '筛选$label',
          visualDensity: VisualDensity.compact,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 28, minHeight: 36),
          iconSize: 16,
          onPressed: () => _filter(context),
          icon: Icon(filtered ? Icons.filter_alt : Icons.filter_alt_outlined),
        ),
      ],
    );
  }
}

class _TextFilterDialog extends StatefulWidget {
  const _TextFilterDialog({
    required this.label,
    required this.initial,
    required this.max,
  });
  final String label;
  final String initial;
  final int max;
  @override
  State<_TextFilterDialog> createState() => _TextFilterDialogState();
}

class _TextFilterDialogState extends State<_TextFilterDialog> {
  late final TextEditingController input = TextEditingController(
    text: widget.initial,
  );
  String? error;
  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text('筛选${widget.label}'),
    content: TextField(
      controller: input,
      autofocus: true,
      decoration: InputDecoration(errorText: error),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context, ''),
        child: const Text('清除此列'),
      ),
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('取消'),
      ),
      TextButton(
        onPressed: () {
          if (input.text.trim().runes.length > widget.max) {
            setState(() => error = '最多 ${widget.max} 个字符');
          } else {
            Navigator.pop(context, input.text);
          }
        },
        child: const Text('应用'),
      ),
    ],
  );
}

class _PersonnelRow extends StatefulWidget {
  const _PersonnelRow({
    required this.person,
    required this.selected,
    required this.onOpen,
    this.reminderController,
  });
  final Personnel person;
  final bool selected;
  final Future<void> Function() onOpen;
  final EmployeeContractReminderController? reminderController;
  @override
  State<_PersonnelRow> createState() => _PersonnelRowState();
}

class _PersonnelRowState extends State<_PersonnelRow> {
  bool focused = false;
  @override
  Widget build(BuildContext context) {
    final person = widget.person;
    final selected = widget.selected;
    return Semantics(
      key: Key('personnel-row-${person.id}'),
      selected: selected,
      button: true,
      label: '${person.name}，${person.position.label}',
      child: Focus(
        onFocusChange: (value) {
          if (mounted) setState(() => focused = value);
        },
        onKeyEvent: (node, event) {
          if (event is KeyDownEvent &&
              (event.logicalKey == LogicalKeyboardKey.enter ||
                  event.logicalKey == LogicalKeyboardKey.space)) {
            unawaited(widget.onOpen());
            return KeyEventResult.handled;
          }
          return KeyEventResult.ignored;
        },
        child: Material(
          color: selected || focused
              ? AppTheme.colors(context).lilac
              : Colors.transparent,
          child: InkWell(
            canRequestFocus: false,
            onTap: () => unawaited(widget.onOpen()),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Row(
                children: [
                  for (final value in [
                    person.name,
                    person.position.label,
                    person.username,
                    person.phone,
                  ])
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: AdminOverflowText(
                          text: value.isEmpty ? '—' : value,
                        ),
                      ),
                    ),
                  Expanded(child: PersonnelStatusChip(status: person.status)),
                  _ContractReminderChip.forPerson(
                    person,
                    widget.reminderController,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
