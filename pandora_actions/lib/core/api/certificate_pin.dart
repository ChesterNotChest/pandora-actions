import 'package:crypto/crypto.dart';

/// Only supplements system trust for one explicitly configured certificate.
/// Public deployment values are provided at build time, never credentials.
class CertificatePin {
  const CertificatePin({required this.host, required this.sha256Fingerprint});

  static const configured = CertificatePin(
    host: String.fromEnvironment('PANDORA_TLS_PIN_HOST'),
    sha256Fingerprint: String.fromEnvironment('PANDORA_TLS_PIN_SHA256'),
  );

  final String host;
  final String sha256Fingerprint;

  String get _fingerprint =>
      sha256Fingerprint.replaceAll(':', '').toLowerCase();

  bool get isConfigured =>
      host.isNotEmpty && RegExp(r'^[0-9a-f]{64}$').hasMatch(_fingerprint);

  bool accepts({
    required String requestHost,
    required List<int> certificateDer,
    required DateTime validFrom,
    required DateTime validUntil,
    required DateTime now,
  }) =>
      isConfigured &&
      requestHost.toLowerCase() == host.toLowerCase() &&
      !now.isBefore(validFrom) &&
      !now.isAfter(validUntil) &&
      sha256.convert(certificateDer).toString() == _fingerprint;
}
