/// 按平台分派的「证书固定」客户端工厂。
///
/// 部署目标用自签名证书（阿里云拦截未备案域名，只能以 IP 访问，而公网 CA
/// 不为裸 IP 签发证书，见 openspec/specs/transport-security）。**系统信任库
/// 不认它**，于是移动端直接握手失败：
///
/// ```
/// HandshakeException: CERTIFICATE_VERIFY_FAILED: self signed certificate
/// ```
///
/// 解法的选择很关键。把 `badCertificateCallback` 写成一律放行，等于关掉
/// 证书校验 —— 凭据会经这条通道传输，那不是可接受的取舍。这里改为**固定
/// 证书**：只认部署目标那一张，指纹对不上照样拒绝。这比信任整个系统库更严，
/// 而不是更松。
///
/// ⚠️ **换证书就要重新发版**。自签名证书会到期，届时客户端会连不上，
/// 必须同步更新固定值并重新构建 APK。这是固定的固有代价，不是缺陷。
library;

export 'pinned_client_web.dart' if (dart.library.io) 'pinned_client_io.dart';
