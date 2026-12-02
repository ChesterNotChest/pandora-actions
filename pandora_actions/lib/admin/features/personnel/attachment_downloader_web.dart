import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

/// 浏览器保存：以服务端规范文件名交付 PDF 字节，不暴露原始地址。
bool saveAttachmentToBrowser({
  required String fileName,
  required List<int> bytes,
}) {
  try {
    final blob = web.Blob(
      <JSAny>[Uint8List.fromList(bytes).toJS].toJS,
      web.BlobPropertyBag(type: 'application/pdf'),
    );
    final url = web.URL.createObjectURL(blob);
    try {
      final anchor = web.HTMLAnchorElement()
        ..href = url
        ..download = fileName
        ..style.display = 'none';
      web.document.body?.appendChild(anchor);
      anchor.click();
      anchor.remove();
      return true;
    } finally {
      // 释放 Blob URL：下载动作已由锚点接管。
      web.URL.revokeObjectURL(url);
    }
  } on Object {
    return false;
  }
}
