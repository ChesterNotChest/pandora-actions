"""Compare a deployed TLS certificate with the native client's configured pin.

This diagnostic intentionally obtains an untrusted certificate for comparison;
it is not a substitute for the client's normal TLS verification.
"""
import argparse
import hashlib
import hmac
import ipaddress
import os
from pathlib import Path
import re
import socket
import ssl
import sys
import tempfile
import time


def fetch_certificate(host, port, timeout):
    context = ssl.SSLContext(ssl.PROTOCOL_TLS_CLIENT)
    context.check_hostname = False
    context.verify_mode = ssl.CERT_NONE
    with socket.create_connection((host, port), timeout=timeout) as connection:
        with context.wrap_socket(connection, server_hostname=host) as secure:
            return secure.getpeercert(binary_form=True)


def decode_certificate(der):
    # getpeercert() does not return decoded fields when verification is disabled.
    pem = ssl.DER_cert_to_PEM_cert(der)
    with tempfile.TemporaryDirectory() as directory:
        path = Path(directory) / 'certificate.pem'
        path.write_text(pem, encoding='ascii')
        return ssl._ssl._test_decode_cert(str(path))


def match_certificate_host(certificate, host):
    """Match DNS/IP SANs, with common-name fallback only when no DNS SAN exists."""
    host = host.rstrip('.')
    try:
        address = ipaddress.ip_address(host)
    except ValueError:
        address = None
    alternatives = certificate.get('subjectAltName', ())
    if address is not None:
        for kind, value in alternatives:
            if kind == 'IP Address':
                try:
                    if ipaddress.ip_address(value) == address:
                        return
                except ValueError:
                    continue
        raise ValueError('certificate IP address does not match host')
    try:
        hostname = host.encode('idna').decode('ascii').lower()
    except UnicodeError as exc:
        raise ValueError('invalid host name') from exc
    names = [value for kind, value in alternatives if kind == 'DNS']
    if not any(kind in ('DNS', 'IP Address') for kind, _ in alternatives):
        names = [value for rdn in certificate.get('subject', ())
                 for key, value in rdn if key == 'commonName']
    for name in names:
        try:
            pattern = name.rstrip('.').encode('idna').decode('ascii').lower()
        except UnicodeError:
            continue
        if '*' not in pattern and pattern == hostname:
            return
        labels, host_labels = pattern.split('.'), hostname.split('.')
        if (labels[0] == '*' and len(labels) >= 3 and len(labels) == len(host_labels)
                and all('*' not in label for label in labels[1:])
                and host_labels[0] and labels[1:] == host_labels[1:]):
            return
    raise ValueError('certificate DNS name does not match host')


def compare(der, host, fingerprint, now=None):
    normalized = fingerprint.replace(':', '').lower()
    if not re.fullmatch(r'[0-9a-f]{64}', normalized):
        raise ValueError('SHA-256 指纹格式无效')
    if not hmac.compare_digest(hashlib.sha256(der).hexdigest(), normalized):
        raise ValueError('证书指纹不一致')
    certificate = decode_certificate(der)
    match_certificate_host(certificate, host)
    current = time.time() if now is None else now
    if not ssl.cert_time_to_seconds(certificate['notBefore']) <= current <= ssl.cert_time_to_seconds(certificate['notAfter']):
        raise ValueError('证书不在有效期内')


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--host', default=os.environ.get('PANDORA_TLS_PIN_HOST'), required=not os.environ.get('PANDORA_TLS_PIN_HOST'))
    parser.add_argument('--fingerprint', default=os.environ.get('PANDORA_TLS_PIN_SHA256'), required=not os.environ.get('PANDORA_TLS_PIN_SHA256'))
    parser.add_argument('--port', type=int, default=443)
    parser.add_argument('--timeout', type=float, default=10)
    args = parser.parse_args(argv)
    try:
        der = fetch_certificate(args.host, args.port, args.timeout)
        if not der:
            raise OSError('服务端未提供证书')
    except (OSError, ValueError) as exc:
        print(f'无法连接或获取证书: {exc}；无法核对固定值，确认后重新构建发布客户端。', file=sys.stderr)
        return 2
    try:
        compare(der, args.host, args.fingerprint)
    except (ValueError, KeyError, OSError, ssl.SSLError) as exc:
        print(f'证书不一致或无法判定: {exc}；请核对固定值并重新构建发布客户端。', file=sys.stderr)
        return 1
    print('证书指纹、主机和有效期一致')
    return 0


if __name__ == '__main__':
    sys.exit(main())
