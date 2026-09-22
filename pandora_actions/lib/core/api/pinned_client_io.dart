import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';

/// 部署目标的地址与证书指纹。
///
/// **换证书时这里必须同步更新，并重新构建 APK** —— 固定即意味着绑定。
/// 取值方式（在能访问部署目标的机器上执行）：
///
/// ```
/// python -c "import ssl,socket,hashlib;ctx=ssl.create_default_context();\
/// ctx.check_hostname=False;ctx.verify_mode=ssl.CERT_NONE;\
/// s=socket.create_connection(('8.153.105.132',8080),timeout=15);\
/// ss=ctx.wrap_socket(s);print(hashlib.sha256(ss.getpeercert(binary_form=True)).hexdigest())"
/// ```
///
/// 见 openspec/specs/transport-security。
const String kPinnedHost = '8.153.105.132';
const String kPinnedCertSha256 =
    '059c97900da64c10ec321621dcc2db8d67e4c9f22bbe256dcf77ece1f1f60412';

/// 构造一个只信任 [kPinnedCertSha256] 那一张证书的客户端。
///
/// 不属于固定目标的地址返回 null（用默认客户端）—— 例如部署到别的环境时
/// 由 `--dart-define=API_BASE_URL=...` 指定，那个环境若有正常证书，走系统
/// 信任库即可，不该被这里的固定值牵连。
http.Client? createPinnedClient(String baseUrl) {
  final uri = Uri.parse(baseUrl);
  if (uri.scheme != 'https' || uri.host != kPinnedHost) return null;

  final inner = HttpClient();
  // 注意方向：这个回调只在**系统信任库已经拒绝之后**才被调用，它做的是
  // 「再给一次机会」。所以这里返回 false 的效果与不写它一致，而不是相反。
  inner.badCertificateCallback = (cert, host, port) {
    if (host != kPinnedHost) return false;
    return sha256.convert(cert.der).toString() == kPinnedCertSha256;
  };
  return IOClient(inner);
}
