/// 非浏览器环境：无法触发浏览器保存，如实返回未交付。
bool saveAttachmentToBrowser({
  required String fileName,
  required List<int> bytes,
}) => false;
