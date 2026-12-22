import 'dart:async';

import 'personnel_field_grid.dart';

import 'package:flutter/material.dart';
import 'package:pandora_actions/admin/shell/admin_long_text.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import '../attachment_downloader.dart';
import '../contract_file_picker.dart';
import '../employee_contract_controller.dart';
import '../employee_contract_models.dart';
import '../personnel_models.dart';
import 'employee_contract_attachment_preview.dart';

/// 离开新建合同草稿时的三种决策（窗格内确认，宿主只接收最终 onBack）。
enum _ContractsLeaveDecision { save, discard, cancel }

/// 员工合同窗格：资料右栏原位切换为合同管理，不新增路由或弹窗。
///
/// 上方展示选中合同、动作与附件；下部固定历史小表。新建表单替换上部内容，
/// 但历史表保持可见。所有状态由 [EmployeeContractController] 提供。
class EmployeeContractPane extends StatefulWidget {
  const EmployeeContractPane({
    super.key,
    required this.controller,
    required this.userId,
    required this.onBack,
    this.employeeName = '',
    this.employee,
    this.onPickPdf,
    this.onCreateDisabled,
    this.onDisableSelected,
    this.onCreated,
    this.onDisabled,
  });

  final EmployeeContractController controller;

  /// 当前员工标识；窗格据此驱动控制器加载该员工的合同与草稿。
  final String userId;

  /// 当前选中员工名；只用于标题，不承担授权。
  final String employeeName;
  final Personnel? employee;

  final VoidCallback onBack;

  /// 生产环境通过该回调打开系统文件选择器；未注入时窗格使用平台默认选择
  /// （Web 为浏览器文件选择器），测试可直接调用 controller。
  ///
  /// 回调返回后，pane 会用 [EmployeeContractController.selectFile] 统一
  /// 做 PDF/大小前置校验并触发上传。
  final Future<EmployeeContractFilePick?> Function()? onPickPdf;

  /// 新建前确认；返回 false 时保持原视图。
  final Future<bool> Function()? onCreateDisabled;

  /// 停用前确认；返回 false 时保持原视图。
  final Future<bool> Function()? onDisableSelected;

  /// 创建成功回调；人员页可据此刷新列表行提醒。
  final Future<void> Function()? onCreated;

  /// 停用成功回调；人员页可据此失效该员工的行到期提醒。
  final Future<void> Function()? onDisabled;

  @override
  State<EmployeeContractPane> createState() => _EmployeeContractPaneState();
}

class _EmployeeContractPaneState extends State<EmployeeContractPane> {
  final _salaryController = TextEditingController();
  final TextEditingController _contractNoController = TextEditingController();

  /// 本窗格当前是否打开了附件预览；防止叠加多个预览窗。
  bool _previewOpen = false;

  /// 本窗格打开的预览路由引用；卸载时据此精确移除，不误关其它弹窗。
  final ValueNotifier<Route<void>?> _previewRoute = ValueNotifier<Route<void>?>(
    null,
  );

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_handleChanged);
    _syncControllerText();
    _loadForUser();
  }

  @override
  void didUpdateWidget(EmployeeContractPane oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      // 控制器被替换：旧预览已失效，兜底关闭本窗格打开的预览路由。
      _closeOwnPreview();
      oldWidget.controller.removeListener(_handleChanged);
      widget.controller.addListener(_handleChanged);
      _syncControllerText();
    }
    if (oldWidget.userId != widget.userId) {
      _loadForUser();
    }
  }

  void _loadForUser() {
    unawaited(widget.controller.load(widget.userId));
  }

  /// 兜底关闭本窗格打开的预览路由；只移除本预览 route，不误关其它弹窗。
  void _closeOwnPreview() {
    if (!_previewOpen) return;
    _previewOpen = false;
    final Route<void>? route = _previewRoute.value;
    _previewRoute.value = null;
    if (route != null && route.isActive) {
      route.navigator!.removeRoute(route);
    }
  }

  /// 打开已保存合同的受控附件预览。
  Future<void> _openSavedPreview(EmployeeContract contract) async {
    if (_previewOpen) return;
    final EmployeeContractController controller = widget.controller;
    final String? userId = controller.userId;
    final int? contractId = controller.selectedContractId;
    _previewOpen = true;
    try {
      await showEmployeeContractAttachmentPreview(
        context,
        contract.attachmentName,
        loadBytes: () => controller.loadSelectedAttachmentForPreview(),
        closeSignal: controller,
        routeRef: _previewRoute,
        isCurrent: () =>
            mounted &&
            identical(widget.controller, controller) &&
            controller.userId == userId &&
            controller.selectedContractId == contractId &&
            controller.selectedContract?.contractId == contractId &&
            controller.mode == EmployeeContractPaneMode.list,
      );
    } finally {
      _previewOpen = false;
    }
  }

  /// 打开上传成功但未提交草稿的本地字节预览。
  Future<void> _openDraftPreview(EmployeeContractSelectedFile file) async {
    if (_previewOpen) return;
    final EmployeeContractController controller = widget.controller;
    final String? userId = controller.userId;
    _previewOpen = true;
    try {
      await showEmployeeContractAttachmentPreview(
        context,
        file.fileName,
        bytes: file.bytes,
        closeSignal: controller,
        routeRef: _previewRoute,
        isCurrent: () =>
            mounted &&
            identical(widget.controller, controller) &&
            controller.userId == userId &&
            controller.mode == EmployeeContractPaneMode.create &&
            identical(controller.selectedFile, file) &&
            controller.attachmentPhase ==
                EmployeeContractAttachmentPhase.uploaded,
      );
    } finally {
      _previewOpen = false;
    }
  }

  @override
  void dispose() {
    // 窗格卸载：先精确移除本预览路由，再释放引用。
    _closeOwnPreview();
    _previewRoute.dispose();
    widget.controller.removeListener(_handleChanged);
    _salaryController.dispose();
    _contractNoController.dispose();
    super.dispose();
  }

  void _handleChanged() {
    _syncControllerText();
    if (mounted) setState(() {});
  }

  void _syncControllerText() {
    final salary = widget.controller.draft.salary;
    if (_salaryController.text != salary) {
      _salaryController.text = salary;
    }
    final value = widget.controller.draft.contractNo;
    if (_contractNoController.text != value) {
      _contractNoController.text = value;
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = AppTheme.text(context);
    final colors = AppTheme.colors(context);
    final controller = widget.controller;

    return AnimatedBuilder(
      animation: controller,
      builder: (BuildContext context, Widget? child) {
        return Padding(
          padding: const EdgeInsets.all(AppSpace.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _buildTopBar(context, text, controller),
              const SizedBox(height: AppSpace.sm),
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      if (controller.mode == EmployeeContractPaneMode.create)
                        _buildCreateForm(context, text, colors, controller)
                      else
                        _buildContractBody(context, text, colors, controller),
                      if (controller.mode != EmployeeContractPaneMode.create &&
                          controller.history.isNotEmpty) ...[
                        const SizedBox(height: AppSpace.md),
                        _buildHistory(context, text, controller),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildTopBar(
    BuildContext context,
    AppTextStyles text,
    EmployeeContractController controller,
  ) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        PaperButton(
          key: const Key('employee-contract-back'),
          label: '返回资料',
          variant: PaperButtonVariant.secondary,
          height: 36,
          // 先决策（保存/放弃/取消）再切换；取消或保存失败留在表单。
          onPressed: () => unawaited(_handleBack()),
        ),
        const SizedBox(width: AppSpace.sm),
        Expanded(
          child: AdminOverflowText(
            text: widget.employeeName.isEmpty
                ? '合同管理'
                : '合同管理 · ${widget.employeeName}',
            style: text.section,
          ),
        ),
        if (controller.phase != AsyncPhase.empty &&
            controller.mode != EmployeeContractPaneMode.create)
          PaperButton(
            key: const Key('employee-contract-create'),
            label: '新合同',
            variant: PaperButtonVariant.secondary,
            height: 36,
            onPressed: () => unawaited(_startCreate()),
          ),
      ],
    );
  }

  Future<void> _startCreate() async {
    final allowed = await widget.onCreateDisabled?.call() ?? true;
    if (!allowed || !mounted) return;
    widget.controller.startCreate();
  }

  /// 返回资料：有未保存草稿时先弹保存/放弃/取消确认，再执行切换。
  Future<void> _handleBack() async {
    if (!await _confirmLeaveIfNeeded()) return;
    if (!mounted) return;
    widget.controller.backToDetail();
    widget.onBack();
  }

  /// 从新建表单返回合同列表时，同样先处理未提交的草稿。
  Future<void> _returnToContracts() async {
    if (!await _confirmLeaveIfNeeded() || !mounted) return;
    widget.controller.backToDetail();
  }

  /// 离开保护：无草稿直接放行；有草稿时保存成功或明确放弃才放行。
  Future<bool> _confirmLeaveIfNeeded() async {
    final EmployeeContractController controller = widget.controller;
    if (!controller.hasUnsavedDraft) return true;
    final text = AppTheme.text(context);
    final _ContractsLeaveDecision? decision =
        await showDialog<_ContractsLeaveDecision>(
          context: context,
          builder: (BuildContext dialogContext) => AlertDialog(
            title: Text('离开前处理未提交的合同草稿', style: text.section),
            content: Text(
              '当前新建合同尚未提交：可以保存成功后离开、放弃后离开，或继续编辑。',
              style: text.body,
            ),
            actions: <Widget>[
              PaperButton(
                key: const Key('employee-contract-leave-cancel'),
                label: '继续编辑',
                variant: PaperButtonVariant.secondary,
                onPressed: () =>
                    Navigator.of(dialogContext)
                        .pop(_ContractsLeaveDecision.cancel),
              ),
              PaperButton(
                key: const Key('employee-contract-leave-discard'),
                label: '放弃并离开',
                variant: PaperButtonVariant.secondary,
                onPressed: () =>
                    Navigator.of(dialogContext)
                        .pop(_ContractsLeaveDecision.discard),
              ),
              PaperButton(
                key: const Key('employee-contract-leave-save'),
                label: '保存并离开',
                onPressed: () =>
                    Navigator.of(dialogContext)
                        .pop(_ContractsLeaveDecision.save),
              ),
            ],
          ),
        );
    if (!mounted) return false;
    switch (decision) {
      case _ContractsLeaveDecision.cancel:
      case null:
        return false;
      case _ContractsLeaveDecision.discard:
        controller.discardDraft();
        return true;
      case _ContractsLeaveDecision.save:
        // 与表单提交共用写后刷新：保存成功才离开，失败留在草稿。
        return _submitWithRefresh();
    }
  }

  Widget _buildContractBody(
    BuildContext context,
    AppTextStyles text,
    AppColors colors,
    EmployeeContractController controller,
  ) {
    switch (controller.phase) {
      case AsyncPhase.loading:
        return const AsyncRegion(
          phase: AsyncPhase.loading,
          loadingLabel: '正在读取合同',
          minHeight: 180,
        );
      case AsyncPhase.empty:
        return AsyncRegion(
          phase: AsyncPhase.empty,
          emptyTitle: '暂无合同',
          emptyMessage: '可以为该员工上传第一份劳动合同。',
          emptyAction: PaperButton(
            key: const Key('employee-contract-empty-create'),
            label: '新建合同',
            icon: PaperGlyph.plus,
            onPressed: () => unawaited(_startCreate()),
          ),
          onRefreshSemanticsAction: controller.retry,
        );
      case AsyncPhase.failed:
        return AsyncRegion(
          phase: AsyncPhase.failed,
          errorTitle: '合同读取失败',
          errorMessage: controller.errorMessage,
          onRetry: controller.retry,
          onRefreshSemanticsAction: controller.retry,
        );
      case AsyncPhase.denied:
        return AsyncRegion(
          phase: AsyncPhase.denied,
          deniedTitle: '没有劳动合同权限',
          deniedMessage: controller.errorMessage,
          onRefreshSemanticsAction: controller.retry,
        );
      case AsyncPhase.ready:
        final contract = controller.selectedContract;
        if (controller.isLoadingSelected && contract == null) {
          return const AsyncRegion(
            phase: AsyncPhase.loading,
            loadingLabel: '正在读取默认合同',
            minHeight: 180,
          );
        }
        if (contract == null) {
          if (controller.failure != null) {
            return AsyncRegion(
              phase: AsyncPhase.failed,
              errorTitle: '合同读取失败',
              errorMessage: controller.errorMessage,
              onRetry: controller.retry,
              onRefreshSemanticsAction: controller.retry,
            );
          }
          return AsyncRegion(
            phase: AsyncPhase.empty,
            emptyTitle: '暂无合同',
            emptyMessage: '当前员工还没有合同记录。',
            onRefreshSemanticsAction: controller.retry,
          );
        }
        return _buildContractDetail(context, text, colors, contract);
    }
  }

  Widget _buildContractDetail(
    BuildContext context,
    AppTextStyles text,
    AppColors colors,
    EmployeeContract contract,
  ) {
    final controller = widget.controller;
    return PaperCard(
      outerBorder: true,
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                _StatusChip(status: contract.status),
                const Spacer(),
                if (contract.status != EmployeeContractStatus.disabled)
                  PaperButton(
                    key: const Key('employee-contract-disable'),
                    label: controller.isDisabling ? '停用中' : '停用',
                    variant: PaperButtonVariant.secondary,
                    height: 36,
                    onPressed: controller.isDisabling
                        ? null
                        : () => unawaited(_disable()),
                  ),
                const SizedBox(width: AppSpace.sm),
                PaperButton(
                  key: const Key('employee-contract-download'),
                  label: controller.isDownloading ? '读取中' : '下载附件',
                  variant: PaperButtonVariant.secondary,
                  height: 36,
                  onPressed: controller.canDownload
                      ? () => unawaited(_download())
                      : null,
                ),
              ],
            ),
            const SizedBox(height: AppSpace.md),
            _FactRow(label: '合同编号', value: contract.contractNo),
            _FactRow(label: '期限类型', value: contract.termType.label),
            _FactRow(label: '签订日期', value: AppDate.dayShort(contract.signedOn)),
            _FactRow(label: '开始日期', value: AppDate.dayShort(contract.startsOn)),
            _FactRow(
              label: '结束日期',
              value: contract.endsOn == null
                  ? '无固定期限'
                  : AppDate.dayShort(contract.endsOn!),
            ),
            _FactRow(label: '月薪（人民币元）', value: contract.salary),
            const SizedBox(height: AppSpace.sm),
            Row(
              children: <Widget>[
                Text('附件', style: text.dense),
                const SizedBox(width: AppSpace.xs),
                Expanded(
                  child: InkWell(
                    key: const Key('employee-contract-attachment-preview'),
                    onTap: () => unawaited(_openSavedPreview(contract)),
                    child: AdminOverflowText(
                      text: contract.attachmentName,
                      style: text.body.copyWith(
                        color: colors.focus,
                        decoration: TextDecoration.underline,
                      ),
                      semanticsLabel: '附件 ${contract.attachmentName}，点击预览',
                    ),
                  ),
                ),
              ],
            ),
            if (controller.actionMessage != null) ...<Widget>[
              const SizedBox(height: AppSpace.xs),
              Text(
                controller.actionMessage!,
                key: const Key('employee-contract-action-message'),
                style: text.dense,
              ),
            ],
            if (controller.disableFailure != null) ...<Widget>[
              const SizedBox(height: AppSpace.xs),
              Text(
                controller.disableFailure!.userMessage,
                key: const Key('employee-contract-disable-error'),
                style: text.dense.copyWith(color: colors.danger),
              ),
            ],
            if (controller.downloadFailure != null) ...<Widget>[
              const SizedBox(height: AppSpace.xs),
              Text(
                controller.downloadFailure!.userMessage,
                key: const Key('employee-contract-download-error'),
                style: text.dense.copyWith(color: colors.danger),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildCreateForm(
    BuildContext context,
    AppTextStyles text,
    AppColors colors,
    EmployeeContractController controller,
  ) {
    final errors = controller.fieldErrors;
    final employee = widget.employee;
    final recognition = controller.recognition;
    final warnings =
        employee != null &&
            employee.id == widget.userId &&
            employee.id == controller.userId &&
            recognition != null
        ? identityMismatches(
            recognition,
            idCard: employee.idCard,
            name: employee.name,
            phone: employee.phone,
          )
        : const <EmployeeContractIdentityMismatch>[];
    return PaperCard(
      outerBorder: true,
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(child: Text('新建合同', style: text.section)),
                PaperButton(
                  key: const Key('employee-contract-cancel-create'),
                  label: '返回合同',
                  variant: PaperButtonVariant.secondary,
                  height: 36,
                  onPressed: () => unawaited(_returnToContracts()),
                ),
              ],
            ),
            const SizedBox(height: AppSpace.sm),
            PersonnelFieldGridRow(
              label: '合同编号',
              child: PaperTextField(
                key: const Key('employee-contract-no'),
                semanticLabel: '合同编号',
                dense: true,
                controller: _contractNoController,
                errorText: errors[EmployeeContractField.contractNo],
                enabled: !controller.isSubmitting,
                onChanged: controller.updateContractNo,
              ),
            ),
            const SizedBox(height: AppSpace.xs),
            PersonnelFieldGridRow(
              label: '期限类型',
              child: PaperDropdownField<EmployeeContractTermType>(
                key: const Key('employee-contract-term-type'),
                semanticLabel: '期限类型',
                dense: true,
                value: controller.draft.termType,
                errorText: errors[EmployeeContractField.termType],
                enabled: !controller.isSubmitting,
                items: <PaperDropdownItem<EmployeeContractTermType>>[
                  for (final term in EmployeeContractTermType.values)
                    PaperDropdownItem<EmployeeContractTermType>(
                      value: term,
                      label: term.label,
                    ),
                ],
                onChanged: controller.updateTermType,
              ),
            ),
            const SizedBox(height: AppSpace.xs),
            PersonnelFieldGridRow(
              label: '签订日期',
              child: PaperDateField(
                key: const Key('employee-contract-signed-on'),
                semanticLabel: '签订日期',
                dense: true,
                date: controller.draft.signedOn,
                errorText: errors[EmployeeContractField.signedOn],
                enabled: !controller.isSubmitting,
                onChanged: controller.updateSignedOn,
              ),
            ),
            const SizedBox(height: AppSpace.xs),
            PersonnelFieldGridRow(
              label: '开始日期',
              child: PaperDateField(
                key: const Key('employee-contract-starts-on'),
                semanticLabel: '开始日期',
                dense: true,
                date: controller.draft.startsOn,
                errorText: errors[EmployeeContractField.startsOn],
                enabled: !controller.isSubmitting,
                onChanged: controller.updateStartsOn,
              ),
            ),
            const SizedBox(height: AppSpace.xs),
            if (controller.draft.termType == EmployeeContractTermType.fixed)
              PersonnelFieldGridRow(
                label: '结束日期',
                child: PaperDateField(
                  key: const Key('employee-contract-ends-on'),
                  semanticLabel: '结束日期',
                  dense: true,
                  date: controller.draft.endsOn,
                  errorText: errors[EmployeeContractField.endsOn],
                  enabled: !controller.isSubmitting,
                  onChanged: controller.updateEndsOn,
                ),
              ),
            const SizedBox(height: AppSpace.xs),
            PersonnelFieldGridRow(
              label: '月薪（人民币元）',
              child: PaperTextField(
                key: const Key('employee-contract-salary'),
                semanticLabel: '月薪（人民币元）',
                controller: _salaryController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                dense: true,
                enabled: !controller.isSubmitting,
                errorText: errors[EmployeeContractField.salary],
                onChanged: controller.updateSalary,
              ),
            ),
            const SizedBox(height: AppSpace.md),
            PersonnelFieldGridRow(
              label: '附件',
              child: _buildAttachment(context, text, colors, controller),
            ),
            for (final warning in warnings)
              Padding(
                padding: const EdgeInsets.only(top: AppSpace.xs),
                child: Text(
                  '${warning.field.label}与当前员工不一致：识别值 ${warning.recognizedValue}，员工值 ${warning.employeeValue.isEmpty ? "未填写" : warning.employeeValue}',
                  key: Key(
                    'employee-contract-identity-warning-${warning.field.name}',
                  ),
                  style: text.dense.copyWith(color: colors.danger),
                ),
              ),
            const SizedBox(height: AppSpace.md),
            if (controller.formMessage != null)
              Text(
                controller.formMessage!,
                key: const Key('employee-contract-form-message'),
                style: text.dense.copyWith(color: colors.danger),
              ),
            const SizedBox(height: AppSpace.xs),
            Row(
              children: <Widget>[
                const Spacer(),
                PaperButton(
                  key: const Key('employee-contract-submit'),
                  label: controller.isSubmitting ? '提交中' : '提交合同',
                  variant: PaperButtonVariant.primary,
                  height: 36,
                  // 提交门槛 = 上传成功且凭据未过期 + 静态校验通过。
                  onPressed: controller.canSubmit
                      ? () => unawaited(_submit())
                      : null,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAttachment(
    BuildContext context,
    AppTextStyles text,
    AppColors colors,
    EmployeeContractController controller,
  ) {
    final phase = controller.attachmentPhase;
    final file = controller.selectedFile;
    final receipt = controller.receipt;
    final error = controller.attachmentError;
    // 凭据过期是可达状态：上传成功但超过有效期（本地时钟或服务端判定）。
    // 明确提示过期并提供保留原文件与其他输入的重传，不再显示“上传成功”。
    final bool receiptExpired = receipt != null && controller.isReceiptExpired;
    final recognition = controller.recognitionPhase;
    final emptyResult = controller.recognition?.hasRecognizableFields == false;
    final recognitionFailed =
        recognition == EmployeeContractRecognitionPhase.failed;
    final recognitionText = switch (recognition) {
      EmployeeContractRecognitionPhase.idle => null,
      EmployeeContractRecognitionPhase.recognizing => '正在识别合同内容…',
      EmployeeContractRecognitionPhase.failed =>
        '识别失败：${controller.recognitionError ?? "请重试或手工填写"}',
      EmployeeContractRecognitionPhase.succeeded =>
        emptyResult ? '未识别到可识别字段，请手工填写或重新识别' : '识别完成，请确认预填内容',
    };
    final bool canRetryUpload =
        file != null &&
        (phase == EmployeeContractAttachmentPhase.failed || receiptExpired);
    return Container(
      padding: const EdgeInsets.all(AppSpace.sm),
      decoration: BoxDecoration(
        border: Border.all(color: colors.hairline),
        borderRadius: colors.panelRadius(BorderRadius.circular(12)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(child: Text('PDF 附件', style: text.dense)),
              PaperButton(
                key: const Key('employee-contract-select-file'),
                label: file == null ? '选择 PDF' : '重新选择',
                variant: PaperButtonVariant.secondary,
                height: 32,
                onPressed: controller.isSubmitting
                    ? null
                    : () => unawaited(_pickFile()),
              ),
              if (canRetryUpload) const SizedBox(width: AppSpace.xs),
              if (canRetryUpload)
                PaperButton(
                  key: const Key('employee-contract-retry-upload'),
                  label: '重传附件',
                  variant: PaperButtonVariant.secondary,
                  height: 32,
                  onPressed: () => unawaited(controller.retryUpload()),
                ),
            ],
          ),
          const SizedBox(height: AppSpace.xxs),
          Text(
            switch (phase) {
              EmployeeContractAttachmentPhase.empty => '尚未选择文件',
              EmployeeContractAttachmentPhase.selected =>
                '已选择：${file?.fileName ?? ''}',
              EmployeeContractAttachmentPhase.uploading =>
                '正在上传：${file?.fileName ?? ''}',
              EmployeeContractAttachmentPhase.uploaded when receiptExpired =>
                '凭据已过期：请重传同一 PDF 文件。${file?.fileName ?? receipt.fileName}',
              EmployeeContractAttachmentPhase.uploaded =>
                '上传成功：${file?.fileName ?? receipt?.fileName ?? ''}',
              EmployeeContractAttachmentPhase.failed => '上传失败：${error ?? ''}',
            },
            key: const Key('employee-contract-attachment-state'),
            style: text.dense.copyWith(
              color: receiptExpired ? colors.danger : null,
            ),
          ),
          if (recognitionText != null) ...[
            const SizedBox(height: AppSpace.xs),
            Text(
              recognitionText,
              key: const Key('employee-contract-recognition-state'),
              style: text.dense.copyWith(
                color: recognitionFailed ? colors.danger : null,
              ),
            ),
          ],
          if (recognitionFailed || emptyResult || receiptExpired) ...[
            const SizedBox(height: AppSpace.xs),
            PaperButton(
              key: const Key('employee-contract-retry-recognition'),
              label: '重新识别',
              variant: PaperButtonVariant.secondary,
              height: 32,
              onPressed:
                  receipt == null ||
                      receiptExpired ||
                      controller.isSubmitting ||
                      recognition ==
                          EmployeeContractRecognitionPhase.recognizing
                  ? null
                  : () => unawaited(controller.retryRecognition()),
            ),
          ],
          // 上传成功即可预览本地草稿字节；凭据过期不阻止本地预览。
          if (phase == EmployeeContractAttachmentPhase.uploaded && file != null)
            InkWell(
              key: const Key('employee-contract-draft-preview'),
              onTap: () => unawaited(_openDraftPreview(file)),
              child: Padding(
                padding: const EdgeInsets.only(top: AppSpace.xxs),
                child: Text(
                  '预览 ${file.fileName}',
                  style: text.dense.copyWith(
                    color: colors.focus,
                    decoration: TextDecoration.underline,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildHistory(
    BuildContext context,
    AppTextStyles text,
    EmployeeContractController controller,
  ) {
    return PaperCard(
      outerBorder: true,
      child: SizedBox(
        height: 220,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpace.md,
                vertical: AppSpace.xs,
              ),
              child: Text('历史合同', style: text.dense),
            ),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.only(bottom: AppSpace.xs),
                itemCount: controller.history.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: AppSpace.xxs),
                itemBuilder: (BuildContext context, int index) {
                  final contract = controller.history[index];
                  final selected =
                      controller.selectedContractId == contract.contractId;
                  return Material(
                    shape: selected && AppTheme.colors(context).isAdminLight
                        ? Border(
                            left: BorderSide(
                              width: 3,
                              color: AppTheme.colors(context).blueMark,
                            ),
                          )
                        : null,
                    color: selected
                        ? AppTheme.colors(context).sky
                        : Colors.transparent,
                    child: InkWell(
                      key: Key(
                        'employee-contract-history-${contract.contractId}',
                      ),
                      onTap: () => unawaited(
                        controller.selectContract(contract.contractId),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpace.md,
                          vertical: AppSpace.xxs,
                        ),
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              flex: 3,
                              child: AdminOverflowText(
                                text: contract.contractNo,
                              ),
                            ),
                            Expanded(
                              flex: 4,
                              child: Text(
                                '${AppDate.dayShort(contract.startsOn)}'
                                ' ~ '
                                '${contract.endsOn == null ? '无固定期限' : AppDate.dayShort(contract.endsOn!)}',
                                style: text.dense,
                              ),
                            ),
                            Expanded(
                              flex: 3,
                              child: Text(
                                contract.status.label,
                                style: text.dense,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            PaperListFooter(
              isLoading: controller.isLoadingMore,
              hasMore: controller.hasMore,
              error: controller.errorMessage,
              onRetry: controller.loadMore,
              endLabel: '已到最后一页',
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickFile() async {
    // 未注入替身时走平台默认选择器（Web 条件导入的浏览器实现）。
    final Future<EmployeeContractFilePick?> Function() picker =
        widget.onPickPdf ?? pickPdfFile;
    final picked = await picker();
    if (picked == null || !mounted) return;
    await widget.controller.selectFile(
      fileName: picked.fileName,
      bytes: picked.bytes,
    );
  }

  /// 所有成功创建路径（表单提交、离开时「保存并离开」）共用：成功后
  /// 作废旧提醒批次并重查该员工，失败保留草稿。
  Future<bool> _submitWithRefresh() async {
    final success = await widget.controller.submit();
    if (!success || !mounted) return false;
    await widget.onCreated?.call();
    return true;
  }

  Future<void> _submit() async {
    await _submitWithRefresh();
  }

  Future<void> _disable() async {
    final allowed = await widget.onDisableSelected?.call() ?? true;
    if (!allowed || !mounted) return;
    final ok = await widget.controller.disableSelected();
    if (!ok || !mounted) return;
    await widget.onDisabled?.call();
  }

  Future<void> _download() async {
    final attachment = await widget.controller.downloadSelected();
    if (attachment == null || !mounted) return;
    // 受控附件按服务端规范名交给浏览器下载；不支持的环境如实提示。
    final delivered = saveAttachmentToBrowser(
      fileName: attachment.fileName,
      bytes: attachment.bytes,
    );
    if (!delivered && mounted) {
      widget.controller.reportDownloadNotDelivered();
    }
  }
}

class _FactRow extends StatelessWidget {
  const _FactRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final text = AppTheme.text(context);
    return PersonnelFieldGridRow(
      label: label,
      readOnly: true,
      child: Text(value, style: text.body),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});

  final EmployeeContractStatus status;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    // 与 PersonnelStatusChip 同一惯例：柔和底色 + 默认文字色，不靠彩色文字表意。
    final Color tint = switch (status) {
      EmployeeContractStatus.pendingActivation => colors.butter,
      EmployeeContractStatus.active => colors.mint,
      EmployeeContractStatus.expired => colors.coral,
      EmployeeContractStatus.disabled => colors.sky,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: 2),
      decoration: BoxDecoration(
        color: Color.alphaBlend(tint.withValues(alpha: 0.6), colors.surface),
        borderRadius: colors.panelRadius(BorderRadius.circular(999)),
        border: Border.all(color: colors.hairline, width: AppStroke.hair),
      ),
      child: Text(status.label, style: text.dense),
    );
  }
}
