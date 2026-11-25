import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/api/certificate_pin.dart';
import 'package:pandora_actions/core/api/transport_client_io.dart';

class _TrustedFixtureOverrides extends HttpOverrides {
  _TrustedFixtureOverrides(this.trust);
  final SecurityContext trust;

  @override
  HttpClient createHttpClient(SecurityContext? context) =>
      super.createHttpClient(trust);
}

void main() {
  late Directory directory;
  HttpServer? server;
  late String fingerprint;
  late Uri uri;
  late String certPath;
  var requests = 0;

  setUpAll(() async {
    directory = await Directory.systemTemp.createTemp('pandora_tls_test_');
    final cert = '${directory.path}/cert.pem';
    certPath = cert;
    final key = '${directory.path}/key.pem';
    final config = File('${directory.path}/openssl.cnf');
    await config.writeAsString('[req]\ndistinguished_name=req_dn\n[req_dn]\n');
    final process = await Process.run('openssl', [
      'req',
      '-x509',
      '-newkey',
      'rsa:2048',
      '-nodes',
      '-days',
      '1',
      '-config',
      config.path,
      '-keyout',
      key,
      '-out',
      cert,
      '-subj',
      '/CN=127.0.0.1',
      '-addext',
      'subjectAltName=IP:127.0.0.1',
    ]);
    if (process.exitCode != 0) {
      fail('Unable to generate local TLS fixture: ${process.stderr}');
    }
    final pem = await File(cert).readAsString();
    final encoded = pem
        .replaceAll('-----BEGIN CERTIFICATE-----', '')
        .replaceAll('-----END CERTIFICATE-----', '')
        .replaceAll(RegExp(r'\s'), '');
    fingerprint = sha256.convert(base64.decode(encoded)).toString();
    final context = SecurityContext()
      ..useCertificateChain(cert)
      ..usePrivateKey(key);
    final activeServer = await HttpServer.bindSecure(
      InternetAddress.loopbackIPv4,
      0,
      context,
    );
    server = activeServer;
    uri = Uri.parse('https://127.0.0.1:${activeServer.port}/');
    activeServer.listen((request) async {
      requests++;
      request.response.write('ok');
      await request.response.close();
    });
  });

  tearDownAll(() async {
    await server?.close(force: true);
    await directory.delete(recursive: true);
  });

  test(
    'self-signed certificate succeeds only for matching host and pin',
    () async {
      final client = createTransportClient(
        pin: CertificatePin(host: '127.0.0.1', sha256Fingerprint: fingerprint),
      );
      addTearDown(client.close);
      final before = requests;
      final response = await client.get(uri);
      expect(response.statusCode, 200);
      expect(response.body, 'ok');
      expect(requests, before + 1);
    },
  );

  test('wrong pin rejects untrusted certificate without sending request', () async {
    final client = createTransportClient(
      pin: const CertificatePin(
        host: '127.0.0.1',
        sha256Fingerprint:
            '0000000000000000000000000000000000000000000000000000000000000000',
      ),
    );
    addTearDown(client.close);
    final before = requests;
    await expectLater(client.get(uri), throwsA(isA<Exception>()));
    expect(requests, before);
  });

  test('wrong host does not grant fallback trust', () async {
    final client = createTransportClient(
      pin: CertificatePin(
        host: 'other.example',
        sha256Fingerprint: fingerprint,
      ),
    );
    addTearDown(client.close);
    final before = requests;
    await expectLater(client.get(uri), throwsA(isA<Exception>()));
    expect(requests, before);
  });

  test('unconfigured pin does not accept an untrusted certificate', () async {
    final client = createTransportClient(
      pin: const CertificatePin(host: '', sha256Fingerprint: ''),
    );
    addTearDown(client.close);
    final before = requests;
    await expectLater(client.get(uri), throwsA(isA<Exception>()));
    expect(requests, before);
  });

  test(
    'server without a TLS handshake cannot establish a secure connection',
    () async {
      final invalidServer = await ServerSocket.bind(
        InternetAddress.loopbackIPv4,
        0,
      );
      final subscription = invalidServer.listen((socket) => socket.destroy());
      final client = createTransportClient(
        pin: CertificatePin(host: '127.0.0.1', sha256Fingerprint: fingerprint),
      );
      try {
        await expectLater(
          client.get(Uri.parse('https://127.0.0.1:${invalidServer.port}/')),
          throwsA(isA<Exception>()),
        );
      } finally {
        client.close();
        await subscription.cancel();
        await invalidServer.close();
      }
    },
  );

  test(
    'trusted certificate succeeds even when configured pin does not match',
    () async {
      final trusted = SecurityContext(withTrustedRoots: false)
        ..setTrustedCertificates(certPath);
      await HttpOverrides.runZoned(() async {
        final client = createTransportClient(
          pin: const CertificatePin(
            host: 'other.example',
            sha256Fingerprint: '0000000000000000000000000000000000000000000000000000000000000000',
          ),
        );
        try {
          final response = await client.get(uri);
          expect(response.statusCode, 200);
          expect(response.body, 'ok');
        } finally {
          client.close();
        }
      }, createHttpClient: _TrustedFixtureOverrides(trusted).createHttpClient);
    },
  );
}
