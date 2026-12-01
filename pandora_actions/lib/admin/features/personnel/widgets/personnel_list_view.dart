import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:pandora_actions/admin/shell/admin_long_text.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import '../personnel_list_controller.dart';
import '../personnel_models.dart';
import '../employee_contract_controller.dart';
import '../employee_contract_models.dart';
import 'personnel_status_chip.dart';

/// 人员列表 —— 宽屏按表格列呈现，窄屏改为同字段的卡片列表。
///
/// 列表是人员管理的主形态（`frontend--admin-personnel`「人员管理以列表形式呈现」）：
/// - 分页直接使用共享的 [PagedListView]（按视口可见需求加载、显式末页、
///   失败保留已加载内容、不可见不请求），页面不另建一套分页；
/// - 长姓名 / 长电话号码在悬停与键盘焦点下可读全文，复用 admin-shell 的
///   [AdminOverflowText]（管理端专用，不套用员工端自动滚动/触摸拖动）；
/// - 状态始终带完整文字，不靠颜色单独表意；
/// - 命中到期提醒的员工在状态旁显示「合同 N 天后到期」chip；
/// - 行内唯一动作是「查看」；写动作在详情内按权限提供，
///   非管理员看不到任何写入口；
/// - 外层边距与背景由外壳 `AdminWorkArea`（padding 24）统一提供，本页不再加第二层。
class PersonnelListView extends StatelessWidget {
  const PersonnelListView({
    super.key,
    required this.controller,
    required this.onOpenDetail,
    this.reminderController,
  });

  final PersonnelListController controller;

  /// 合同到期提醒控制器；未注入时不显示提醒 chip。
  final EmployeeContractReminderController? reminderController;

  /// 打开详情（查看资料）；写动作在详情内按权限判定。
  final Future<void> Function(Personnel person) onOpenDetail;

  /// 宽屏表格与窄屏卡片的切换宽度。
  static const double wideBreakpoint = 900;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        // 固定宽度的表格列在文字放大后会互相挤压；按“等效列宽”切换卡片，
        // 保证 1600×900、100% 仍是参考表格，放大文字时改用同字段卡片。
        final double textScale = MediaQuery.textScalerOf(context).scale(1);
        final bool wide =
            constraints.maxWidth >= wideBreakpoint * math.max(1.0, textScale);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PersonnelRootSection(
              controller: controller,
              onOpenDetail: onOpenDetail,
              reminderController: reminderController,
            ),
            if (wide) const _TableHeader(),
            Expanded(
              child: PagedListView<Personnel>(
                controller: controller.paged,
                padding: const EdgeInsets.only(bottom: AppSpace.lg),
                separatorBuilder: (BuildContext context, int index) =>
                    const SizedBox(height: AppSpace.xs),
                itemBuilder:
                    (BuildContext context, Personnel person, int index) {
                      if (person.isRoot) return const SizedBox.shrink();
                      return wide
                          ? _PersonnelRow(
                              person: person,
                              onOpen: () => onOpenDetail(person),
                              reminderController: reminderController,
                            )
                          : _PersonnelCard(
                              person: person,
                              onOpen: () => onOpenDetail(person),
                              reminderController: reminderController,
                            );
                    },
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
      },
    );
  }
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
  final Future<void> Function(Personnel person) onOpenDetail;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (controller.rootFailure != null)
        Row(
          children: [
            const Expanded(child: Text('顶层人员读取失败')),
            TextButton(
              onPressed: controller.refreshRootPersonnel,
              child: const Text('重试'),
            ),
          ],
        ),
      if (controller.rootPersonnel.isNotEmpty) ...[
        const Padding(
          padding: EdgeInsets.fromLTRB(12, 0, 12, 4),
          child: Text('创始人和管理员'),
        ),
        for (final root in controller.rootPersonnel)
          Card(
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => onOpenDetail(root),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 44),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 2,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Row(
                        children: [
                          Text(
                            root.name,
                            style: const TextStyle(fontSize: 14, height: 1.2),
                          ),
                          const SizedBox(width: AppSpace.xs),
                          Expanded(
                            child: _ContractReminderChip.forPerson(
                              root,
                              reminderController,
                            ),
                          ),
                        ],
                      ),
                      Text(
                        '${root.username} · ${root.position.label}',
                        style: const TextStyle(fontSize: 12, height: 1.2),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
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
    return _ContractReminderChip(daysRemaining: reminder.daysRemaining);
  }

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.xs,
        vertical: AppSpace.xxs,
      ),
      decoration: BoxDecoration(
        color: Color.alphaBlend(
          colors.butter.withValues(alpha: 0.6),
          colors.surface,
        ),
        borderRadius: colors.isAdminLight
            ? BorderRadius.circular(20)
            : AppRadius.chipBorder,
        border: Border.all(color: colors.hairline, width: AppStroke.hair),
      ),
      child: Text('合同 $daysRemaining 天后到期', style: text.nav),
    );
  }
}

class _TableHeader extends StatelessWidget {
  const _TableHeader();

  @override
  Widget build(BuildContext context) {
    final AppTextStyles text = AppTheme.text(context);
    final AppColors colors = AppTheme.colors(context);
    final TextStyle style = text.nav.copyWith(color: colors.inkMuted);

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.md,
        AppSpace.xs,
        AppSpace.md,
        AppSpace.xxs,
      ),
      child: Row(
        children: <Widget>[
          _cell(3, Text('姓名', style: style)),
          _cell(2, Text('职位', style: style)),
          _cell(2, Text('登录名', style: style)),
          _cell(3, Text('电话号码', style: style)),
          _cell(2, Text('MBTI', style: style)),
          _cell(2, Text('状态', style: style)),
          _cell(2, Text('操作', style: style)),
        ],
      ),
    );
  }
}

Widget _cell(int flex, Widget child) => Expanded(
  flex: flex,
  child: Padding(
    padding: const EdgeInsets.only(right: AppSpace.sm),
    child: child,
  ),
);

class _PersonnelRow extends StatelessWidget {
  const _PersonnelRow({
    required this.person,
    required this.onOpen,
    this.reminderController,
  });

  final Personnel person;
  final Future<void> Function() onOpen;
  final EmployeeContractReminderController? reminderController;

  @override
  Widget build(BuildContext context) {
    final AppTextStyles text = AppTheme.text(context);
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.colors(context).lilac,
        borderRadius: BorderRadius.circular(12),
      ),
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: 4),
      child: Row(
        children: <Widget>[
          _cell(
            3,
            AdminOverflowText(
              text: person.name,
              style: text.body,
              semanticsLabel: '姓名 ${person.name}',
            ),
          ),
          _cell(2, Text(person.position.label, style: text.dense)),
          _cell(
            2,
            AdminOverflowText(
              text: person.username.isEmpty ? '未填写' : person.username,
              style: text.dense,
            ),
          ),
          _cell(
            3,
            AdminOverflowText(
              text: person.phone.isEmpty ? '未填写' : person.phone,
              style: text.dense,
              semanticsLabel: '电话号码 ${person.phone}',
            ),
          ),
          _cell(2, Text(person.mbti?.label ?? '未填写', style: text.dense)),
          _cell(
            2,
            Wrap(
              spacing: AppSpace.xxs,
              runSpacing: AppSpace.xxs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                PersonnelStatusChip(status: person.status),
                _ContractReminderChip.forPerson(person, reminderController),
              ],
            ),
          ),
          _cell(
            2,
            Align(
              alignment: Alignment.centerLeft,
              child: PaperButton(
                label: '查看',
                variant: PaperButtonVariant.secondary,
                height: 36,
                // 打开详情浮层是长生命周期动作：不把它交给按钮的「进行中」状态。
                onPressed: () => unawaited(onOpen()),
                semanticHint: '查看 ${person.name} 的人员资料',
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PersonnelCard extends StatelessWidget {
  const _PersonnelCard({
    required this.person,
    required this.onOpen,
    this.reminderController,
  });

  final Personnel person;
  final Future<void> Function() onOpen;
  final EmployeeContractReminderController? reminderController;

  @override
  Widget build(BuildContext context) {
    final AppTextStyles text = AppTheme.text(context);
    return PaperCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: AdminOverflowText(
                  text: person.name,
                  style: text.section,
                  semanticsLabel: '姓名 ${person.name}',
                ),
              ),
              const SizedBox(width: AppSpace.xs),
              PersonnelStatusChip(status: person.status),
              _ContractReminderChip.forPerson(person, reminderController),
            ],
          ),
          const SizedBox(height: AppSpace.xs),
          _FieldLine(
            label: '登录名',
            value: person.username.isEmpty ? '未填写' : person.username,
            fullText: true,
          ),
          _FieldLine(label: '职位', value: person.position.label),
          _FieldLine(
            label: '电话',
            value: person.phone.isEmpty ? '未填写' : person.phone,
            fullText: true,
            semanticsLabel: '电话号码 ${person.phone}',
          ),
          _FieldLine(label: 'MBTI', value: person.mbti?.label ?? '未填写'),
          const SizedBox(height: AppSpace.sm),
          Align(
            alignment: Alignment.centerLeft,
            child: PaperButton(
              label: '查看资料',
              variant: PaperButtonVariant.secondary,
              height: 40,
              onPressed: () => unawaited(onOpen()),
              semanticHint: '查看 ${person.name} 的人员资料',
            ),
          ),
        ],
      ),
    );
  }
}

class _FieldLine extends StatelessWidget {
  const _FieldLine({
    required this.label,
    required this.value,
    this.fullText = false,
    this.semanticsLabel,
  });

  final String label;
  final String value;
  final bool fullText;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final AppTextStyles text = AppTheme.text(context);
    // 3 个中文字在 1.3 字号下已接近 56 宽；固定 56 会让「登录名」贴住值。
    // 标签列随系统字号等比放宽，保持列对齐且留出稳定的图文间距。
    final double labelWidth = 56 * MediaQuery.textScalerOf(context).scale(1);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.xxs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: labelWidth,
            child: Text(label, style: text.nav),
          ),
          Expanded(
            child: fullText
                ? AdminOverflowText(
                    text: value,
                    style: text.dense,
                    semanticsLabel: semanticsLabel,
                  )
                : Text(value, style: text.dense),
          ),
        ],
      ),
    );
  }
}
