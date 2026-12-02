/// 生产 PDF 文件选择入口与所选文件事实。
///
/// Web 生产环境通过条件导入走浏览器文件选择器；测试与不支持的环境使用
/// stub。控制器只消费文件名与字节，不持有平台文件句柄。
library;

import 'contract_file_pick.dart';

export 'contract_file_pick.dart' show EmployeeContractFilePick;
export 'contract_file_picker_stub.dart'
    if (dart.library.html) 'contract_file_picker_web.dart';

/// 文件选择的函数形态；宿主可以直接传替身。
typedef PickPdfFile = Future<EmployeeContractFilePick?> Function();
