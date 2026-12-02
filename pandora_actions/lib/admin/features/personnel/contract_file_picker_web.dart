import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import 'contract_file_pick.dart';

/// 浏览器文件选择：仅接受 PDF，选择后完整读入字节并携带原始文件名返回。
///
/// 用户取消时不触发 change，返回 null。
Future<EmployeeContractFilePick?> pickPdfFile() {
  final completer = Completer<EmployeeContractFilePick?>();
  void complete(EmployeeContractFilePick? value) {
    if (!completer.isCompleted) completer.complete(value);
  }

  final input = web.HTMLInputElement()
    ..type = 'file'
    ..accept = 'application/pdf'
    ..multiple = false;

  input.addEventListener(
    'change',
    ((web.Event _) {
      final file = input.files?.item(0);
      if (file == null) {
        complete(null);
        return;
      }
      final reader = web.FileReader();
      reader.addEventListener(
        'load',
        ((web.Event _) {
          final buffer = reader.result?.dartify();
          if (buffer is! ByteBuffer) {
            complete(null);
            return;
          }
          complete(
            EmployeeContractFilePick(
              fileName: file.name,
              bytes: buffer.asUint8List(),
            ),
          );
        }).toJS,
      );
      reader.addEventListener('error', ((web.Event _) => complete(null)).toJS);
      reader.readAsArrayBuffer(file);
    }).toJS,
  );
  input.addEventListener('cancel', ((web.Event _) => complete(null)).toJS);

  // 元素必须挂在文档树上才可触发系统选择器。
  web.document.body?.appendChild(input);
  input.click();
  input.remove();
  return completer.future;
}
