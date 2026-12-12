import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/errors/app_failure.dart';
import '../../core/theme/app_theme.dart';
import '../../core/time/business_time.dart';
import '../../core/ui/cheerful_art.dart';
import '../../core/ui/cheerful_sketch_border.dart';
import '../../core/ui/field_page_frame.dart';
import '../../core/ui/page_header.dart';
import '../../core/ui/paper_button.dart';
import '../../core/ui/paper_card.dart';
import '../../core/ui/paper_date_time_field.dart';
import '../../core/ui/paper_fields.dart';
import '../../core/ui/paper_icon.dart';
import '../features/customer/customer_detail_controller.dart';
import '../features/customer/customer_list_controller.dart';
import '../features/customer/customer_models.dart';
import '../features/customer/widgets/customer_form_fields.dart';

class FieldCustomerDetailPage extends StatefulWidget {
  const FieldCustomerDetailPage({
    super.key,
    required this.controller,
    required this.onBack,
    this.buildManagement,
    this.liaisonId,
  });

  final CustomerDetailController controller;
  final VoidCallback onBack;
  final int? liaisonId;
  final Widget Function(CustomerDetailController)? buildManagement;

  @override
  State<FieldCustomerDetailPage> createState() =>
      _FieldCustomerDetailPageState();
}

class _FieldCustomerDetailPageState extends State<FieldCustomerDetailPage> {
  final _form = GlobalKey<FormState>();
  CustomerInput? _input;

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final view = controller.view;
        final editing = controller.draft != null;
        if (controller.accessLost) _input = null;
        return FieldPageFrame(
          artMotif: CheerfulMotif.journal,
          header: PageHeader(
            showBack: true,
            onBack: widget.onBack,
            contextLabel: '客户详情',
            actions: [
              if (editing) ...[
                HeaderAction(
                  glyph: PaperGlyph.close,
                  semanticLabel: '取消',
                  tooltip: '取消编辑',
                  label: '取消',
                  onPressed: controller.saving ? null : controller.cancelEdit,
                ),
                HeaderAction(
                  glyph: PaperGlyph.save,
                  semanticLabel: '保存',
                  tooltip: '保存资料',
                  label: '保存',
                  onPressed: controller.saving
                      ? null
                      : () async {
                          if (_form.currentState?.validate() != true) return;
                          await controller.save(_input ?? controller.draft!);
                        },
                ),
              ] else if (controller.canManage)
                HeaderAction(
                  glyph: PaperGlyph.edit,
                  semanticLabel: '资料编辑',
                  tooltip: '资料编辑',
                  label: '资料编辑',
                  onPressed: () {
                    _input = null;
                    controller.beginEdit();
                  },
                ),
            ],
          ),
          child: controller.loading
              ? const Center(child: CircularProgressIndicator())
              : view == null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(controller.accessLost ? '客户访问权限已失效' : '客户读取失败'),
                      PaperButton(label: '返回', onPressed: widget.onBack),
                    ],
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    if (editing)
                      CustomerFormFields(
                        key: ValueKey(view.id),
                        initial: controller.draft!,
                        formKey: _form,
                        enabled: !controller.saving,
                        onChanged: (value) => _input = value,
                      )
                    else
                      CheerfulPanel(
                        style: CheerfulPanelStyle.taskPeople,
                        child: PaperCard(child: _CustomerFacts(view)),
                      ),
                    if (editing && controller.error != null)
                      const Text('保存失败，请检查资料后重试'),
                    if (!editing && controller.canManage)
                      if (widget.buildManagement case final build?)
                        build(controller),
                    if (!editing)
                      _LiaisonSection(
                        key: ObjectKey((view, widget.liaisonId)),
                        customer: controller,
                        focusLiaisonId: widget.liaisonId,
                      ),
                  ],
                ),
        );
      },
    );
  }
}

String _liaisonDateText(DateTime instant) {
  final local = instant.toLocal();
  String two(int value) => value.toString().padLeft(2, '0');
  return '${local.year}-${two(local.month)}-${two(local.day)}';
}

String _liaisonTime(DateTime instant) {
  final local = instant.toLocal();
  String two(int value) => value.toString().padLeft(2, '0');
  return '${_liaisonDateText(local)} '
      '${two(local.hour)}:${two(local.minute)}';
}

class _CustomerFacts extends StatelessWidget {
  const _CustomerFacts(this.view);

  final CustomerView view;

  @override
  Widget build(BuildContext context) {
    final fields = <Widget>[
      ListTile(title: const Text('名称'), subtitle: Text(view.name)),
      ListTile(
        title: const Text('客户类型'),
        subtitle: Text(view.type == CustomerType.enterprise ? '企业' : '普通'),
      ),
      if (view.contact case final group?) ...[
        ListTile(
          title: const Text('联系人'),
          subtitle: Text(group.value?.contactName ?? '未填写'),
        ),
        ListTile(
          title: const Text('电话'),
          subtitle: Text(group.value?.contactPhone ?? '未填写'),
        ),
      ],
      if (view.address case final group?)
        ListTile(title: const Text('地址'), subtitle: Text(group.value ?? '未填写')),
      if (view.notes case final group?)
        ListTile(title: const Text('备注'), subtitle: Text(group.value ?? '未填写')),
      if (view.membershipExpiresOn case final group?)
        ListTile(
          title: const Text('会员到期日'),
          subtitle: Text(
            CustomerFieldLimits.dateText(group.value) == ''
                ? '未填写'
                : CustomerFieldLimits.dateText(group.value),
          ),
        ),
      if (view.benefitsReturnedAmount case final group?)
        ListTile(
          title: const Text('权益已返金额'),
          subtitle: Text(group.value ?? '未填写'),
        ),
      if (view.activityParticipationCount case final group?)
        ListTile(title: const Text('活动参与次数'), subtitle: Text('${group.value}')),
      if (view.noWinCount case final group?)
        ListTile(title: const Text('未中奖次数'), subtitle: Text('${group.value}')),
    ];
    final divider = Divider(
      height: 1,
      thickness: 1,
      indent: 16,
      endIndent: 16,
      color: AppTheme.colors(context).inkMuted.withValues(alpha: 0.22),
    );
    return Column(
      children: [
        for (var index = 0; index < fields.length; index++) ...[
          if (index > 0) divider,
          fields[index],
        ],
      ],
    );
  }
}

class _LiaisonSection extends StatefulWidget {
  const _LiaisonSection({
    super.key,
    required this.customer,
    this.focusLiaisonId,
  });

  final CustomerDetailController customer;
  final int? focusLiaisonId;

  @override
  State<_LiaisonSection> createState() => _LiaisonSectionState();
}

class _LiaisonSectionState extends State<_LiaisonSection> {
  late final CustomerPagedController<CustomerLiaison> _page = widget.customer
      .collection(
        (id, page, size) => widget.customer.repository.listCustomerLiaisons(
          id,
          page: page,
          size: size,
        ),
      );
  final Set<int> _expanded = <int>{};
  CustomerLiaison? _focused;
  bool _focusUnavailable = false;

  @override
  void initState() {
    super.initState();
    unawaited(_page.loadNext());
    final focus = widget.focusLiaisonId;
    if (focus != null) unawaited(_loadFocus(focus));
  }

  Future<void> _loadFocus(int liaisonId) async {
    final customerId = widget.customer.customerId;
    if (customerId == null) return;
    try {
      final item = await widget.customer.repository.loadCustomerLiaison(
        customerId,
        liaisonId,
      );
      if (mounted && widget.customer.customerId == customerId) {
        setState(() => _focused = item);
      }
    } catch (_) {
      if (mounted && widget.customer.customerId == customerId) {
        setState(() => _focusUnavailable = true);
      }
    }
  }

  Future<void> _create() async {
    final customerId = widget.customer.customerId;
    final generation = widget.customer.generation;
    if (customerId == null || widget.customer.accessLost) return;
    final created = await showDialog<bool>(
      context: context,
      builder: (_) => _LiaisonCreateDialog(
        customer: widget.customer,
        customerId: customerId,
      ),
    );
    if (!mounted ||
        created != true ||
        widget.customer.customerId != customerId ||
        widget.customer.generation != generation) {
      return;
    }
    // 成功新增：回到第一页刷新时间轴，让新记录按服务端排序落到正确位置。
    _page.reset();
    await _page.loadNext();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _page,
    builder: (context, _) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Text(
                '对接记录',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            PaperButton(
              key: const ValueKey('liaison-create-entry'),
              label: '新增',
              variant: PaperButtonVariant.secondary,
              cartoon: true,
              height: 32,
              onPressed: _page.busy ? null : () => unawaited(_create()),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (_focused case final focused?) ...[
          _LiaisonTimelineRow(
            key: ValueKey('liaison-focused-${focused.id}'),
            item: focused,
            dateLabel: _liaisonDateText(focused.liaisonAt),
            expanded: true,
            onTap: () {},
            onAccept:
                widget.customer.canManage &&
                    focused.status == CustomerLiaisonStatus.pending
                ? () => unawaited(_review(focused, decision: 'ACCEPT'))
                : null,
            onReject:
                widget.customer.canManage &&
                    focused.status == CustomerLiaisonStatus.pending
                ? () => unawaited(_review(focused, decision: 'REJECT'))
                : null,
          ),
          const SizedBox(height: 8),
        ],
        if (_focusUnavailable) const Text('对接记录不可用或无权查看'),
        for (var index = 0; index < _page.items.length; index++)
          if (_focused?.id != _page.items[index].id) _timelineRow(index),
        if (_page.items.isEmpty &&
            _focused == null &&
            _page.error == null &&
            !_page.busy &&
            _page.hasLoadedPage)
          const Text('暂无对接记录'),
        if (_page.busy)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: LinearProgressIndicator(minHeight: 2),
          ),
        if (_page.error != null) ...[
          const Text('对接记录加载失败'),
          TextButton(
            onPressed: _page.busy ? null : _page.loadNext,
            child: const Text('重试'),
          ),
        ],
        if (_page.error == null && !_page.busy && _page.hasMore)
          TextButton(
            onPressed: _page.loadNext,
            child: Text('加载更多（共 ${_page.total} 条）'),
          ),
      ],
    ),
  );

  Widget _timelineRow(int index) {
    final items = _page.items;
    final item = items[index];
    final date = _liaisonDateText(item.liaisonAt);
    final isLastOfLocalDay =
        index == items.length - 1 ||
        date != _liaisonDateText(items[index + 1].liaisonAt);
    final canReview =
        widget.customer.canManage &&
        item.status == CustomerLiaisonStatus.pending;
    return _LiaisonTimelineRow(
      key: ValueKey('liaison-timeline-${item.id}'),
      item: item,
      dateLabel: isLastOfLocalDay ? date : null,
      expanded: _expanded.contains(item.id),
      onTap: () => setState(() {
        if (!_expanded.remove(item.id)) _expanded.add(item.id);
      }),
      onAccept: canReview
          ? () => unawaited(_review(item, decision: 'ACCEPT'))
          : null,
      onReject: canReview
          ? () => unawaited(_review(item, decision: 'REJECT'))
          : null,
    );
  }

  Future<void> _review(CustomerLiaison item, {required String decision}) async {
    final customerId = widget.customer.customerId;
    final generation = widget.customer.generation;
    if (customerId == null || widget.customer.accessLost) return;
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => _LiaisonReviewDialog(
        decision: decision,
        customerName: widget.customer.view?.name ?? '客户',
      ),
    );
    if (reason == null ||
        !mounted ||
        widget.customer.customerId != customerId ||
        widget.customer.generation != generation) {
      return;
    }
    try {
      final updated = await widget.customer.repository.reviewCustomerLiaison(
        customerId,
        item.id,
        decision: decision,
        reviewComment: reason.trim().isEmpty ? null : reason.trim(),
      );
      if (!mounted ||
          widget.customer.customerId != customerId ||
          widget.customer.generation != generation) {
        return;
      }
      if (_focused?.id == updated.id) {
        setState(() => _focused = updated);
      }
      _page.reset();
      await _page.loadNext();
    } catch (failure) {
      if (!mounted) return;
      if (widget.customer.isAccessDenied(failure)) {
        widget.customer.handleFailure(failure);
        return;
      }
      final message =
          failure is AppFailure && failure.kind == FailureKind.conflict
          ? '该对接记录已被处理，请刷新后重试'
          : '审核失败，请重试';
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }
}

class _LiaisonTimelineRow extends StatelessWidget {
  const _LiaisonTimelineRow({
    super.key,
    required this.item,
    required this.dateLabel,
    required this.expanded,
    required this.onTap,
    this.onAccept,
    this.onReject,
  });

  final CustomerLiaison item;

  /// 只有设备本地日期组的最下方一条记录才把日期文字作为节点。
  final String? dateLabel;
  final bool expanded;
  final VoidCallback onTap;
  final VoidCallback? onAccept;
  final VoidCallback? onReject;

  static const double _railWidth = 64;
  static const double _railGap = 4;
  static const double _axisX = 32;
  static const double _axisWidth = 1;
  static const double _dateTop = 12;
  static const double _dateBandHeight = 18;
  static const double _gapTop = 10;
  static const double _gapBottom = 32;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.outlineVariant;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: _railWidth,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                if (dateLabel == null)
                  Positioned(
                    left: _axisX - _axisWidth / 2,
                    top: 0,
                    bottom: 0,
                    width: _axisWidth,
                    child: ColoredBox(
                      key: ValueKey('liaison-axis-full-${item.id}'),
                      color: color,
                    ),
                  )
                else ...[
                  Positioned(
                    left: _axisX - _axisWidth / 2,
                    top: 0,
                    width: _axisWidth,
                    height: _gapTop,
                    child: ColoredBox(
                      key: ValueKey('liaison-axis-above-${item.id}'),
                      color: color,
                    ),
                  ),
                  Positioned(
                    left: _axisX - _axisWidth / 2,
                    top: _gapBottom,
                    bottom: 0,
                    width: _axisWidth,
                    child: ColoredBox(
                      key: ValueKey('liaison-axis-below-${item.id}'),
                      color: color,
                    ),
                  ),
                ],
                if (dateLabel case final date?)
                  Positioned(
                    left: 0,
                    right: 0,
                    top: _dateTop,
                    child: SizedBox(
                      key: ValueKey('liaison-date-node-$date'),
                      height: _dateBandHeight,
                      child: Center(
                        child: Text(
                          date,
                          key: ValueKey('liaison-date-label-$date'),
                          maxLines: 1,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: color,
                            fontSize: 9.5,
                            letterSpacing: 0,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: _railGap),
          Expanded(
            child: _LiaisonRow(
              item: item,
              expanded: expanded,
              onTap: onTap,
              onAccept: onAccept,
              onReject: onReject,
            ),
          ),
        ],
      ),
    );
  }
}

class _LiaisonRow extends StatelessWidget {
  const _LiaisonRow({
    required this.item,
    required this.expanded,
    required this.onTap,
    this.onAccept,
    this.onReject,
  });

  final CustomerLiaison item;
  final bool expanded;
  final VoidCallback onTap;
  final VoidCallback? onAccept;
  final VoidCallback? onReject;

  static const double _gapOffset = 21;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final themeShape = theme.cardTheme.shape;
    final liaisonShape = themeShape is CheerfulCardShape
        ? themeShape.copyWith(gapOffset: _gapOffset)
        : null;
    return Card(
      key: ValueKey('liaison-card-${item.id}'),
      shape: liaisonShape,
      margin: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        key: ValueKey('liaison-row-${item.id}'),
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 2,
                crossAxisAlignment: WrapCrossAlignment.start,
                children: [
                  Text(
                    _liaisonTime(item.liaisonAt),
                    key: ValueKey('liaison-time-${item.id}'),
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  Text(
                    item.authorName,
                    key: ValueKey('liaison-author-${item.id}'),
                    softWrap: true,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  Text(
                    item.status.label,
                    key: ValueKey('liaison-status-${item.id}'),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: switch (item.status) {
                        CustomerLiaisonStatus.pending =>
                          theme.colorScheme.tertiary,
                        CustomerLiaisonStatus.approved =>
                          theme.colorScheme.primary,
                        CustomerLiaisonStatus.rejected =>
                          theme.colorScheme.error,
                      },
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                item.content,
                key: ValueKey('liaison-content-${item.id}'),
                maxLines: expanded ? null : 2,
                overflow: expanded
                    ? TextOverflow.visible
                    : TextOverflow.ellipsis,
              ),
              if (onAccept != null && onReject != null) ...[
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  children: [
                    TextButton(
                      key: ValueKey('liaison-accept-${item.id}'),
                      onPressed: onAccept,
                      child: const Text('接受'),
                    ),
                    TextButton(
                      key: ValueKey('liaison-reject-${item.id}'),
                      onPressed: onReject,
                      child: const Text('驳回'),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _LiaisonReviewDialog extends StatefulWidget {
  const _LiaisonReviewDialog({
    required this.decision,
    required this.customerName,
  });

  final String decision;
  final String customerName;

  @override
  State<_LiaisonReviewDialog> createState() => _LiaisonReviewDialogState();
}

class _LiaisonReviewDialogState extends State<_LiaisonReviewDialog> {
  final _comment = TextEditingController();
  bool get _accept => widget.decision == 'ACCEPT';

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(_accept ? '接受对接记录' : '驳回对接记录'),
    scrollable: true,
    content: TextField(
      key: const ValueKey('liaison-review-comment'),
      controller: _comment,
      minLines: 2,
      maxLines: 4,
      maxLength: 2000,
      decoration: const InputDecoration(labelText: '审核理由（可选）', hintText: '可留空'),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(null),
        child: const Text('取消'),
      ),
      FilledButton(
        key: const ValueKey('liaison-review-confirm'),
        onPressed: () => Navigator.of(context).pop(_comment.text),
        child: Text(_accept ? '确认接受' : '确认驳回'),
      ),
    ],
  );
}

class _LiaisonCreateDialog extends StatefulWidget {
  const _LiaisonCreateDialog({
    required this.customer,
    required this.customerId,
  });

  final CustomerDetailController customer;
  final int customerId;

  @override
  State<_LiaisonCreateDialog> createState() => _LiaisonCreateDialogState();
}

class _LiaisonCreateDialogState extends State<_LiaisonCreateDialog> {
  final _form = GlobalKey<FormState>();
  final _content = TextEditingController();
  late final BusinessTime _time;
  late final int _generation;
  late DateTime _liaisonAt;
  bool _saving = false;
  String? _failedMessage;

  /// 能查看该客户的人均可新增；失权、切客户、换账号（generation 变化）后失效。
  bool get _eligible =>
      widget.customer.generation == _generation &&
      widget.customer.customerId == widget.customerId &&
      !widget.customer.accessLost;

  @override
  void initState() {
    super.initState();
    _time = BusinessTime.fromEnvironment();
    _generation = widget.customer.generation;
    _liaisonAt = _time.nowWall();
  }

  @override
  void dispose() {
    _content.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !_eligible) return;
    if (_form.currentState?.validate() != true) return;
    setState(() {
      _saving = true;
      _failedMessage = null;
    });
    try {
      await widget.customer.repository.createCustomerLiaison(
        widget.customerId,
        liaisonAt: _time.toInstant(_liaisonAt),
        content: _content.text.trim(),
      );
      if (!mounted) return;
      // scope 未变才回报成功并触发刷新；否则只关闭失效弹窗，不污染时间轴。
      if (_eligible) {
        Navigator.of(context).pop(true);
      } else {
        Navigator.of(context).pop(false);
      }
    } catch (failure) {
      if (!mounted || !_eligible) return;
      if (widget.customer.isAccessDenied(failure)) {
        Navigator.of(context).pop(false);
        widget.customer.handleFailure(failure);
        return;
      }
      setState(() {
        _saving = false;
        _failedMessage = '新增对接失败，请重试';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.customer,
      builder: (context, _) => AlertDialog(
        title: const Text('新增对接'),
        scrollable: true,
        content: !_eligible
            ? const Text('客户对接权限已失效')
            : Form(
                key: _form,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    PaperDateTimeField(
                      key: const ValueKey('liaison-create-at'),
                      dateTime: _liaisonAt,
                      label: '对接时间',
                      enabled: !_saving,
                      onChanged: (value) => setState(() => _liaisonAt = value),
                    ),
                    const SizedBox(height: 12),
                    PaperTextField(
                      key: const ValueKey('liaison-create-content'),
                      controller: _content,
                      label: '对接正文',
                      enabled: !_saving,
                      minLines: 3,
                      maxLines: 6,
                      counterText:
                          '${_content.text.runes.length}/${CustomerFieldLimits.liaisonContent}',
                      validator: (value) =>
                          CustomerFieldLimits.liaisonContentError(value ?? ''),
                      onChanged: (_) => setState(() {}),
                    ),
                    if (_failedMessage != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          _failedMessage!,
                          style: const TextStyle(color: Colors.red),
                        ),
                      ),
                  ],
                ),
              ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          if (_eligible)
            TextButton(
              key: const ValueKey('liaison-create-save'),
              onPressed: _saving ? null : _save,
              child: const Text('保存'),
            ),
        ],
      ),
    );
  }
}
