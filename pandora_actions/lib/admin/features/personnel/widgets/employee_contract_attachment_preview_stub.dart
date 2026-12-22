/// 非 Web 环境的合同附件 PDF 视图占位。
///
/// 由 `employee_contract_attachment_preview.dart` 以 `if (dart.library.html)`
/// 条件导入：VM/widget 测试与桌面端不会编译 Web 实现，这里给出明确提示，
/// 不引入 `package:web` 或 `dart:ui_web`。测试可通过语义与文本断言字节
/// 是否传入视图，而不验证真实 PDF 渲染。
library;

import 'package:flutter/material.dart';

import 'package:pandora_actions/core/theme/app_theme.dart';

/// 非 Web 占位：显式说明当前环境不支持内嵌 PDF 预览。
///
/// 保留 [bytes] 入参以与 Web 实现同签名；测试据此断言字节确实传入视图。
class EmployeeContractPdfView extends StatelessWidget {
  const EmployeeContractPdfView({super.key, required this.bytes});

  final List<int> bytes;

  @override
  Widget build(BuildContext context) {
    final text = AppTheme.text(context);
    final colors = AppTheme.colors(context);
    return Semantics(
      container: true,
      label: '附件预览字节数 ${bytes.length}',
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.md),
          child: Text(
            '当前环境不支持内嵌预览，请下载后查看。',
            key: const Key('employee-contract-pdf-stub'),
            textAlign: TextAlign.center,
            style: text.dense.copyWith(color: colors.inkMuted),
          ),
        ),
      ),
    );
  }
}
