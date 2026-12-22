// ignore_for_file: avoid_web_libraries_in_flutter

/// Web 环境的最小合同附件 PDF 内嵌视图。
///
/// 由 `employee_contract_attachment_preview.dart` 以 `if (dart.library.html)`
/// 条件导入。只做一件事：把已校验的 PDF 字节包成 Blob/ObjectURL，放进一个
/// 无边框 iframe 交给浏览器自身 PDF 插件渲染；不设置锚点下载、不导航新页、
/// 不重复做 PDF/20 MiB 校验，也不新增 PDF 渲染依赖。
///
/// 生命周期：Flutter 的 `platformViewRegistry.registerViewFactory` 没有对应的
/// 注销 API，工厂闭包会常驻全局。因此闭包只持有一个可清空的 [_IframeHolder]，
/// 不直接捕获 iframe 元素；dispose 时把元素从 DOM 移除并清空 holder 引用，
/// 使本实例的 iframe/内嵌文档可被 GC，不随每次打开累积持有旧实例。
library;

import 'dart:js_interop';
import 'dart:typed_data';
import 'dart:ui_web' as ui_web;

import 'package:flutter/material.dart';
import 'package:web/web.dart' as web;

/// 每次实例递增，避免同一页面多个预览共用 viewType 时互相覆盖。
int _nextViewType = 0;

/// 工厂闭包持有的可变引用；元素只在这里被间接引用，dispose 时置空即释放。
class _IframeHolder {
  web.HTMLIFrameElement? iframe;
}

class EmployeeContractPdfView extends StatefulWidget {
  const EmployeeContractPdfView({super.key, required this.bytes});

  final List<int> bytes;

  @override
  State<EmployeeContractPdfView> createState() =>
      _EmployeeContractPdfViewState();
}

class _EmployeeContractPdfViewState extends State<EmployeeContractPdfView> {
  final String _viewType = 'employee-contract-pdf-${_nextViewType++}';
  final _IframeHolder _holder = _IframeHolder();
  String? _objectUrl;
  bool _registered = false;
  bool _disposed = false;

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
      ..id = _viewType
      ..src = url
      ..style.border = '0'
      ..style.width = '100%'
      ..style.height = '100%';
    _holder.iframe = iframe;
    // 工厂闭包只捕获 holder（可变引用），不直接捕获 iframe 元素；这样工厂常驻
    // 全局也不会长期持有本实例的元素，dispose 清空 holder 后即可被 GC。
    ui_web.platformViewRegistry.registerViewFactory(
      _viewType,
      (int viewId) => _holder.iframe ?? web.HTMLIFrameElement(),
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
    if (_disposed) return;
    _disposed = true;
    // 幂等：URL 置空后只撤销一次。
    final url = _objectUrl;
    if (url != null) {
      web.URL.revokeObjectURL(url);
      _objectUrl = null;
    }
    // 把元素从 DOM 移除并断开 holder 引用，释放本实例的 iframe/内嵌文档。
    final iframe = _holder.iframe;
    if (iframe != null) {
      iframe.remove();
      _holder.iframe = null;
    }
    super.dispose();
  }
}
