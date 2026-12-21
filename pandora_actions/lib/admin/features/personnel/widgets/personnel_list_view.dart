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
          PaperButton(
            label: '顶层人员读取失败，重试',
            variant: PaperButtonVariant.secondary,
            onPressed: controller.refreshRootPersonnel,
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
  const PersonnelTableHeader({
    super.key,
    required this.controller,
    this.showContractStatus = false,
  });
  final bool showContractStatus;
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
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: _HeaderCell(
              label: entry.$1,
              column: entry.$2,
              controller: controller,
            ),
          ),
        ),
      Expanded(
        child: showContractStatus
            ? Padding(
                padding: const EdgeInsets.only(left: 4),
                child: Text('合同状态', style: AppTheme.text(context).nav),
              )
            : const SizedBox.shrink(),
      ),
    ],
  );
}

/// 行级合同提示；读取中和失败不冒充无合同。
class _ContractReminderChip extends StatelessWidget {
  const _ContractReminderChip({required this.label, required this.kind});
  final EmployeeContractReminderKind? kind;
  final String label;

  static Widget forPerson(
    Personnel person,
    EmployeeContractReminderController? controller,
  ) {
    if (person.isRoot || controller == null) return const SizedBox.shrink();
    final state = controller.stateFor(person.id);
    final reminder = controller.reminderFor(person.id);
    final String? label = switch (state) {
      ContractReminderState.hidden => null,
      ContractReminderState.loading => '合同信息读取中',
      ContractReminderState.failed => '合同信息读取失败',
      ContractReminderState.ready => switch (reminder?.kind) {
        EmployeeContractReminderKind.expiring =>
          reminder!.daysRemaining == 0
              ? '合同今天到期'
              : '合同将在${reminder.daysRemaining}天后到期',
        EmployeeContractReminderKind.expired => '合同已到期',
        EmployeeContractReminderKind.noContract => '无合同',
        EmployeeContractReminderKind.noValidContract => '无有效合同',
        null => null,
      },
    };
    if (label == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Align(
        alignment: Alignment.centerLeft,
        child: _ContractReminderChip(
          label: label,
          kind: state == ContractReminderState.ready ? reminder?.kind : null,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    final (background, marker) = switch (kind) {
      EmployeeContractReminderKind.expired => (colors.coral, colors.redMark),
      EmployeeContractReminderKind.expiring => (
        colors.butter,
        colors.ochreMark,
      ),
      EmployeeContractReminderKind.noValidContract => (
        colors.lilac,
        colors.violetMark,
      ),
      _ => (colors.paper, colors.inkMuted),
    };
    if (colors.isAdminLight) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        decoration: BoxDecoration(
          color: background,
          border: Border(left: BorderSide(color: marker, width: 2)),
        ),
        child: Text(label, style: text.dense.copyWith(color: colors.ink)),
      );
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: Color.alphaBlend(
          colors.butter.withValues(alpha: 0.6),
          colors.surface,
        ),
        borderRadius: colors.panelRadius(BorderRadius.circular(20)),
        border: Border.all(color: colors.hairline, width: AppStroke.hair),
      ),
      child: Text(label, style: text.nav),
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
              PaperButton(
                label: '清除此列',
                variant: PaperButtonVariant.secondary,
                onPressed: () {
                  positions.clear();
                  statuses.clear();
                  Navigator.pop(context, true);
                },
              ),
              PaperButton(
                label: '取消',
                variant: PaperButtonVariant.secondary,
                onPressed: () => Navigator.pop(context, false),
              ),
              PaperButton(
                label: '应用',
                onPressed: () => Navigator.pop(context, true),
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
        PaperIconButton(
          key: Key('personnel-filter-${column.name}'),
          glyph: PaperGlyph.filter,
          semanticLabel: '筛选$label',
          tooltip: '筛选$label',
          size: 16,
          color: filtered ? AppTheme.colors(context).coralAccent : null,
          onPressed: () => _filter(context),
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
    content: PaperTextField(
      controller: input,
      autofocus: true,
      label: widget.label,
      errorText: error,
    ),
    actions: [
      PaperButton(
        label: '清除此列',
        variant: PaperButtonVariant.secondary,
        onPressed: () => Navigator.pop(context, ''),
      ),
      PaperButton(
        label: '取消',
        variant: PaperButtonVariant.secondary,
        onPressed: () => Navigator.pop(context),
      ),
      PaperButton(
        label: '应用',
        onPressed: () {
          if (input.text.trim().runes.length > widget.max) {
            setState(() => error = '最多 ${widget.max} 个字符');
          } else {
            Navigator.pop(context, input.text);
          }
        },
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
    final colors = AppTheme.colors(context);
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
          shape: colors.isAdminLight && (selected || focused)
              ? Border(
                  left: BorderSide(
                    color: focused ? colors.ink : colors.blueMark,
                    width: 3,
                  ),
                )
              : null,
          color: selected || focused
              ? (colors.isAdminLight ? colors.sky : colors.lilac)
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
                        child: LayoutBuilder(
                          builder: (context, box) {
                            final label = AdminOverflowText(
                              text: value.isEmpty ? '—' : value,
                            );
                            if (!colors.isAdminLight ||
                                value != person.name ||
                                value.isEmpty ||
                                box.maxWidth < 88 ||
                                MediaQuery.textScalerOf(context).scale(1) >
                                    1.3) {
                              return label;
                            }
                            return Row(
                              children: [
                                Container(
                                  color: colors.ink,
                                  width: 26,
                                  height: 26,
                                  alignment: Alignment.center,
                                  child: ExcludeSemantics(
                                    child: Text(
                                      value.characters.first,
                                      style: AppTheme.text(context).dense
                                          .copyWith(
                                            color: colors.surface,
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(child: label),
                              ],
                            );
                          },
                        ),
                      ),
                    ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: PersonnelStatusChip(status: person.status),
                    ),
                  ),
                  Expanded(
                    child: _ContractReminderChip.forPerson(
                      person,
                      widget.reminderController,
                    ),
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
