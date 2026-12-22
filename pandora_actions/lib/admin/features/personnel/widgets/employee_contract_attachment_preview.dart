/// 劳动合同附件同页弹窗预览入口。
///
/// 已保存合同与上传成功但未提交的草稿共用同一弹窗与 PDF 视图：
/// - 调用方只提供附件名称 + [bytes]（本地草稿）或 [loadBytes]（受控读取）
///   之一，不要求也不构造 `userId`/`contractId`；
/// - [closeSignal] 与 [isCurrent] 成对可选：仅在两者都提供时监听，收到通知
///   先调用 `isCurrent()`，返回 true 保持预览，返回 false 才关闭本预览并丢弃
///   迟到加载结果；普通识别/加载/字段变动通知不关闭；
/// - 不跳转新路由、不触发下载、不重复做 PDF/20 MiB 校验，关闭即释放字节；
/// - 自管理预览路由：关闭只移除本预览 route，不误关压在其上的其它弹窗。
library;

import 'dart:async';

import 'package:flutter/material.dart';

import 'package:pandora_actions/admin/shell/admin_long_text.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import 'employee_contract_attachment_preview_stub.dart'
    if (dart.library.html) 'employee_contract_attachment_preview_web.dart';

/// 在同页打开可关闭的合同附件 PDF 预览窗。
///
/// [bytes] 与 [loadBytes] 必须且只需提供其一：本地草稿传内存字节，已保存合同
/// 传受控读取函数。[closeSignal] 与 [isCurrent] 成对传入时才注册关闭监听。
///
/// 返回本预览路由的 [Future]，并可通过 [routeRef] 把该路由交给调用方（窗格）
/// 在卸载时精确关闭。关闭一律走 [NavigatorState.removeRoute] 针对本路由，
/// 不调用 `Navigator.pop`，因此即使预览上方又压了其它弹窗也只会移除本预览。
Future<void> showEmployeeContractAttachmentPreview(
  BuildContext context,
  String attachmentName, {
  List<int>? bytes,
  Future<List<int>> Function()? loadBytes,
  Listenable? closeSignal,
  bool Function()? isCurrent,
  ValueNotifier<Route<void>?>? routeRef,
}) {
  final NavigatorState navigator = Navigator.of(context);
  final Completer<void> dismissed = Completer<void>();
  late final DialogRoute<void> route;
  void closeSelf() {
    if (routeRef != null && identical(routeRef.value, route)) {
      routeRef.value = null;
    }
    // isActive 为 true 表示 route 仍在 navigator 历史中（未 pop/dispose）。
    if (route.isActive) {
      navigator.removeRoute(route);
    }
    if (!dismissed.isCompleted) dismissed.complete();
  }

  route = DialogRoute<void>(
    context: context,
    barrierDismissible: true,
    builder: (BuildContext dialogContext) => _EmployeeContractPreviewDialog(
      attachmentName: attachmentName,
      bytes: bytes,
      loadBytes: loadBytes,
      closeSignal: closeSignal,
      isCurrent: isCurrent,
      closeSelf: closeSelf,
    ),
  );
  if (routeRef != null) routeRef.value = route;
  unawaited(
    navigator.push(route).then((_) {
      // 用户点遮罩/返回键等由 Navigator 自行 pop 时，同步清理引用与 future。
      if (routeRef != null && identical(routeRef.value, route)) {
        routeRef.value = null;
      }
      if (!dismissed.isCompleted) dismissed.complete();
    }),
  );
  return dismissed.future;
}

enum _PreviewPhase { loading, ready, error }

class _EmployeeContractPreviewDialog extends StatefulWidget {
  const _EmployeeContractPreviewDialog({
    required this.attachmentName,
    required this.closeSelf,
    this.bytes,
    this.loadBytes,
    this.closeSignal,
    this.isCurrent,
  });

  final String attachmentName;
  final List<int>? bytes;
  final Future<List<int>> Function()? loadBytes;
  final Listenable? closeSignal;
  final bool Function()? isCurrent;

  /// 精确移除本预览路由的回调，由入口函数创建并持有 route 引用。
  final VoidCallback closeSelf;

  @override
  State<_EmployeeContractPreviewDialog> createState() =>
      _EmployeeContractPreviewDialogState();
}

class _EmployeeContractPreviewDialogState
    extends State<_EmployeeContractPreviewDialog> {
  late final bool _listening;
  _PreviewPhase _phase = _PreviewPhase.loading;
  List<int>? _bytes;
  String? _error;
  bool _closed = false;

  @override
  void initState() {
    super.initState();
    _listening = widget.closeSignal != null && widget.isCurrent != null;
    if (_listening) {
      widget.closeSignal!.addListener(_handleCloseSignal);
    }
    if (widget.bytes != null) {
      _bytes = widget.bytes;
      _phase = _PreviewPhase.ready;
    } else {
      unawaited(_load());
    }
  }

  Future<void> _load() async {
    final loadBytes = widget.loadBytes;
    if (loadBytes == null) return;
    try {
      final loaded = await loadBytes();
      if (_closed || !mounted) return;
      setState(() {
        _bytes = loaded;
        _phase = _PreviewPhase.ready;
      });
    } on AppFailure catch (failure) {
      if (_closed || !mounted) return;
      setState(() {
        _error = failure.userMessage;
        _phase = _PreviewPhase.error;
      });
    } on Object {
      if (_closed || !mounted) return;
      setState(() {
        _error = '附件读取失败，请重试。';
        _phase = _PreviewPhase.error;
      });
    }
  }

  void _handleCloseSignal() {
    final isCurrent = widget.isCurrent;
    if (isCurrent == null || isCurrent()) return;
    _close();
  }

  void _close() {
    if (_closed) return;
    _closed = true;
    // 只移除本预览路由，不误关压在其上的其它弹窗。
    widget.closeSelf();
  }

  @override
  void dispose() {
    if (_listening) {
      widget.closeSignal!.removeListener(_handleCloseSignal);
    }
    // 关闭即释放字节引用，不写入任何控制器或全局缓存。
    _bytes = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = AppTheme.text(context);
    final colors = AppTheme.colors(context);

    return Dialog(
      key: const Key('employee-contract-preview-dialog'),
      backgroundColor: colors.surface,
      child: SizedBox(
        width: 640,
        height: 480,
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: AdminOverflowText(
                      text: widget.attachmentName,
                      style: text.section,
                      semanticsLabel: '附件预览 ${widget.attachmentName}',
                    ),
                  ),
                  PaperIconButton(
                    key: const Key('employee-contract-preview-close'),
                    glyph: PaperGlyph.close,
                    semanticLabel: '关闭预览',
                    onPressed: _close,
                  ),
                ],
              ),
              const SizedBox(height: AppSpace.sm),
              Expanded(child: _buildBody(context, text, colors)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    AppTextStyles text,
    AppColors colors,
  ) {
    switch (_phase) {
      case _PreviewPhase.loading:
        return const Center(
          key: Key('employee-contract-preview-loading'),
          child: CircularProgressIndicator(),
        );
      case _PreviewPhase.error:
        return Center(
          key: const Key('employee-contract-preview-error'),
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.md),
            child: Text(
              _error ?? '附件读取失败，请重试。',
              textAlign: TextAlign.center,
              style: text.body.copyWith(color: colors.danger),
            ),
          ),
        );
      case _PreviewPhase.ready:
        final bytes = _bytes;
        if (bytes == null) {
          return const SizedBox.shrink();
        }
        return ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: EmployeeContractPdfView(bytes: bytes),
        );
    }
  }
}
