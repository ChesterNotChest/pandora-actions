import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/api/certificate_pin.dart';

void main() {
  final der = <int>[1, 2, 3, 4];
  final fingerprint = sha256.convert(der).toString();
  final start = DateTime.utc(2026, 10, 1);
  final end = DateTime.utc(2027, 10, 1);
  final now = DateTime.utc(2026, 10, 18);
  final pin = CertificatePin(
    host: 'dev.example',
    sha256Fingerprint: fingerprint,
  );

  bool accepts(
    CertificatePin policy, {
    String host = 'dev.example',
    List<int>? bytes,
    DateTime? time,
  }) => policy.accepts(
    requestHost: host,
    certificateDer: bytes ?? der,
    validFrom: start,
    validUntil: end,
    now: time ?? now,
  );

  test('matching host, exact DER fingerprint and validity are required', () {
    expect(accepts(pin), isTrue);
    expect(accepts(pin, host: 'other.example'), isFalse);
    expect(accepts(pin, bytes: <int>[1, 2, 3, 5]), isFalse);
    expect(
      accepts(pin, time: start.subtract(const Duration(seconds: 1))),
      isFalse,
    );
    expect(accepts(pin, time: end.add(const Duration(seconds: 1))), isFalse);
  });

  test('missing or malformed configuration never grants fallback trust', () {
    for (final policy in <CertificatePin>[
      const CertificatePin(host: '', sha256Fingerprint: ''),
      CertificatePin(host: '', sha256Fingerprint: fingerprint),
      const CertificatePin(host: 'dev.example', sha256Fingerprint: 'invalid'),
    ]) {
      expect(policy.isConfigured, isFalse);
      expect(accepts(policy), isFalse);
    }
  });

  test('colon separated uppercase SHA-256 and DNS case are accepted', () {
    final formatted = RegExp(r'.{2}')
        .allMatches(fingerprint.toUpperCase())
        .map((match) => match.group(0))
        .join(':');
    expect(
      accepts(
        CertificatePin(host: 'DEV.EXAMPLE', sha256Fingerprint: formatted),
      ),
      isTrue,
    );
  });
}
