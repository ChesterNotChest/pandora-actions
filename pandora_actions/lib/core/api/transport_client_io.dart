import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';

import 'certificate_pin.dart';

/// The callback runs only after normal system certificate validation fails.
http.Client createTransportClient({
  CertificatePin pin = CertificatePin.configured,
}) {
  final client = HttpClient();
  if (pin.isConfigured) {
    client.badCertificateCallback = (certificate, host, port) => pin.accepts(
      requestHost: host,
      certificateDer: certificate.der,
      validFrom: certificate.startValidity,
      validUntil: certificate.endValidity,
      now: DateTime.now(),
    );
  }
  return IOClient(client);
}
