// 校验部署目标的证书指纹是否仍与客户端固定的一致。
//
// 用法：
//   dart run tool/check_cert_pin.dart [host:port]
//
// 【为什么需要它】
// 客户端按指纹固定了部署目标的自签名证书（见 lib/core/api/pinned_client.dart）。
// 固定即绑定：**服务端一换证书，未重新构建的客户端就连不上**。而自签名证书会
// 到期（本张 825 天），届时症状是「应用突然连不上后端」，且移动端不会给出任何
// 有用的提示。这个脚本把那一刻提前暴露成一个明确的比对结果。
//
// 退出码：0 一致；1 不一致（须更新固定值并重新构建 APK 与两端产物）；2 连不上。

import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:pandora_actions/core/api/pinned_client_io.dart';

Future<void> main(List<String> args) async {
  final target = args.isNotEmpty ? args.first : '$kPinnedHost:8080';
  final parts = target.split(':');
  final host = parts[0];
  final port = parts.length > 1 ? int.parse(parts[1]) : 8080;

  final ctx = SecurityContext(withTrustedRoots: false);
  final client = HttpClient(context: ctx);
  client.badCertificateCallback = (_, _, _) => true; // 本脚本就是要看未受信的证书

  try {
    final req = await client.getUrl(Uri.parse('https://$host:$port/actuator/health'));
    final res = await req.close();
    await res.drain<void>();
    final cert = res.certificate;
    if (cert == null) {
      stderr.writeln('!! 未取到服务端证书');
      exit(2);
    }
    final actual = sha256.convert(cert.der).toString();
    stdout.writeln('目标      $host:$port');
    stdout.writeln('实际指纹  $actual');
    stdout.writeln('固定指纹  $kPinnedCertSha256');
    if (actual == kPinnedCertSha256) {
      stdout.writeln('结果      一致');
      exit(0);
    }
    stdout.writeln('结果      !! 不一致 —— 须更新 kPinnedCertSha256 并重新构建 APK');
    exit(1);
  } catch (e) {
    stderr.writeln('!! 连不上 $target：$e');
    exit(2);
  }
}
