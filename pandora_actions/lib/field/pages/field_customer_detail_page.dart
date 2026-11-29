import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/ui/cheerful_art.dart';
import '../../core/ui/field_page_frame.dart';
import '../../core/ui/page_header.dart';
import '../../core/ui/paper_button.dart';
import '../../core/ui/paper_card.dart';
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
  });

  final CustomerDetailController controller;
  final VoidCallback onBack;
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
                    if (!editing && controller.canManage) ...[
                      if (widget.buildManagement case final build?)
                        build(controller),
                    ] else if (!editing) ...[
                      if (view.membershipBenefits case final page?)
                        _ProjectionSection<CustomerBenefit>(
                          key: ObjectKey(page),
                          title: '会员权益',
                          createController: () => controller.collection(
                            (id, page, size) =>
                                controller.repository.listCustomerBenefits(
                                  id,
                                  page: page,
                                  size: size,
                                ),
                            initialPage: page,
                          ),
                          itemLabel: (item) =>
                              '${item.name}\n${item.benefitsContent}\n'
                              '${_date(item.startsOn)} 至 ${_date(item.endsOn)}',
                        ),
                      if (view.membershipContracts case final page?)
                        _ProjectionSection<CustomerContract>(
                          key: ObjectKey(page),
                          title: '会员合同',
                          createController: () => controller.collection(
                            (id, page, size) =>
                                controller.repository.listCustomerContracts(
                                  id,
                                  page: page,
                                  size: size,
                                ),
                            initialPage: page,
                          ),
                          itemLabel: (item) =>
                              '${item.contractNo}\n签订日期 ${_date(item.signedOn)}',
                        ),
                    ],
                  ],
                ),
        );
      },
    );
  }
}

String _date(DateTime date) => date.toIso8601String().split('T').first;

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

class _ProjectionSection<T> extends StatefulWidget {
  const _ProjectionSection({
    super.key,
    required this.title,
    required this.createController,
    required this.itemLabel,
  });

  final String title;
  final CustomerPagedController<T> Function() createController;
  final String Function(T) itemLabel;

  @override
  State<_ProjectionSection<T>> createState() => _ProjectionSectionState<T>();
}

class _ProjectionSectionState<T> extends State<_ProjectionSection<T>> {
  late final controller = widget.createController();

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(widget.title, style: Theme.of(context).textTheme.titleMedium),
        for (final item in controller.items)
          Card(child: ListTile(title: Text(widget.itemLabel(item)))),
        if (controller.items.isEmpty && controller.error == null)
          const Text('暂无记录'),
        if (controller.error != null || controller.hasMore)
          TextButton(
            onPressed: controller.busy ? null : controller.loadNext,
            child: Text(
              controller.error != null ? '重试' : '加载更多（共 ${controller.total} 条）',
            ),
          ),
      ],
    ),
  );

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }
}
