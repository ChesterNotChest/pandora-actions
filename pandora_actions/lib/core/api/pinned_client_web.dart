import 'package:http/http.dart' as http;

/// Web 上不介入证书校验。
///
/// 两端 Web 形态都由服务端**同源托管**（管理端挂 `/admins`，员工端同理），
/// 因此浏览器自己按系统信任库处理即可；证书是否受信由使用者决定要不要点
/// 「继续访问」。客户端在这里插一手没有意义 —— 浏览器不允许。
///
/// 返回 null 即「用默认客户端」。
http.Client? createPinnedClient(String baseUrl) => null;
