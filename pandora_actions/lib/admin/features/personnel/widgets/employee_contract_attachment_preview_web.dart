// ignore_for_file: avoid_web_libraries_in_flutter

/// Web 环境的最小合同附件 PDF 内嵌视图。
///
/// 由 `employee_contract_attachment_preview.dart` 以 `if (dart.library.html)`
/// 条件导入。只做一件事：把已校验的 PDF 字节包成 Blob/ObjectURL，放进一个
/// 无边框 iframe 交给浏览器自身 PDF 插件渲染；不设置锚点下载、不导航新页、
/// 不重复做 PDF/20 MiB 校验，也不新增 PDF 渲染依赖。关闭时只撤销一次 URL。
library;

import 'dart:js_interop';
import 'dart:typed_data';
import 'dart:ui_web' as ui_web;

import 'package:flutter/material.dart';
import 'package:web/web.dart' as web;

/// 每次实例递增，避免同一页面多个预览共用 viewType 时互相覆盖。
int _nextViewType = 0;

class EmployeeContractPdfView extends StatefulWidget {
  const EmployeeContractPdfView({super.key, required this.bytes});

  final List<int> bytes;

  @override
  State<EmployeeContractPdfView> createState() =>
      _EmployeeContractPdfViewState();
}

class _EmployeeContractPdfViewState extends State<EmployeeContractPdfView> {
  final String _viewType = 'employee-contract-pdf-${_nextViewType++}';
  String? _objectUrl;
  bool _registered = false;

  @override
  void initState() {
    super.initState();
    final blob = web.Blob(
      <JSAny>[Uint8List.fromList(widget.bytes).toJS].toJS,
      web.BlobPropertyBag(type: 'application/pdf'),
    );
    final url = web.URL.createObjectURL(blob);
    _objectUrl = url;
    final iframe = web.HTMLIFrameElement()
      ..src = url
      ..style.border = '0'
      ..style.width = '100%'
      ..style.height = '100%';
    // iframe 由闭包持有交给平台视图工厂；实例不长期保留引用。
    ui_web.platformViewRegistry.registerViewFactory(
      _viewType,
      (int viewId) => iframe,
    );
    _registered = true;
  }

  @override
  Widget build(BuildContext context) {
    if (!_registered) return const SizedBox.shrink();
    return HtmlElementView(
      key: const ValueKey('employee-contract-pdf-view'),
      viewType: _viewType,
    );
  }

  @override
  void dispose() {
    // 幂等：URL 置空后只撤销一次，iframe 引用一并清空，不写入静态/全局缓存。
    final url = _objectUrl;
    if (url != null) {
      web.URL.revokeObjectURL(url);
      _objectUrl = null;
    }
    super.dispose();
  }
}
