/// 把受控附件交给浏览器的条件导入入口。
///
/// Web 生产环境用 Blob + 锚点触发浏览器保存；不支持的环境返回 false，
/// 由调用方如实提示，不伪造下载成功。
library;

export 'attachment_downloader_stub.dart'
    if (dart.library.html) 'attachment_downloader_web.dart';
