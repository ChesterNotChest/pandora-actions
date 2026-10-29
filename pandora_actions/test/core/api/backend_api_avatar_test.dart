import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:pandora_actions/core/api/backend_api.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';

class _CaptureClient extends http.BaseClient {
  _CaptureClient(this.respond);

  final Future<http.StreamedResponse> Function(http.BaseRequest request)
  respond;
  http.BaseRequest? last;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    last = request;
    return respond(request);
  }
}

http.StreamedResponse _jsonResponse(
  Map<String, Object?> body, {
  int status = 200,
}) => http.StreamedResponse(
  Stream<List<int>>.value(utf8.encode(jsonEncode(body))),
  status,
  headers: <String, String>{'content-type': 'application/json'},
);

void main() {
  test('读取头像复用 Bearer 认证，但不把字节当 JSON', () async {
    final Uint8List bytes = Uint8List.fromList(<int>[0x89, 0x50, 0x4E, 0x47]);
    final _CaptureClient client = _CaptureClient(
      (http.BaseRequest request) async => http.StreamedResponse(
        Stream<List<int>>.value(bytes),
        200,
        headers: <String, String>{'content-type': 'image/png'},
      ),
    );
    final BackendApi api = BackendApi(
      baseUrl: Uri.parse('https://example.test'),
      token: () => 'secret-token',
      httpClient: client,
    );
    addTearDown(api.close);

    expect(await api.fetchAvatar('7'), bytes);
    expect(client.last!.method, 'GET');
    expect(client.last!.url.path, '/api/users/7/avatar');
    expect(client.last!.headers['Authorization'], 'Bearer secret-token');
  });

  test('读取 404 映射 NOT_FOUND，不返回空图', () async {
    final _CaptureClient client = _CaptureClient(
      (http.BaseRequest request) async => _jsonResponse(<String, Object?>{
        'success': false,
        'error': <String, Object?>{'code': 'NOT_FOUND', 'message': '没有头像'},
      }, status: 404),
    );
    final BackendApi api = BackendApi(
      baseUrl: Uri.parse('https://example.test'),
      token: () => 'token',
      httpClient: client,
    );
    addTearDown(api.close);

    await expectLater(
      api.fetchAvatar('7'),
      throwsA(
        isA<AppFailure>().having(
          (AppFailure failure) => failure.kind,
          'kind',
          FailureKind.notFound,
        ),
      ),
    );
  });

  test('上传 multipart 带 Bearer；成功解析 avatarUrl', () async {
    final _CaptureClient client = _CaptureClient((
      http.BaseRequest request,
    ) async {
      expect(request, isA<http.MultipartRequest>());
      final http.MultipartRequest multipart = request as http.MultipartRequest;
      expect(multipart.method, 'POST');
      expect(multipart.url.path, '/api/profile/avatar');
      expect(multipart.files.single.field, 'file');
      return _jsonResponse(<String, Object?>{
        'success': true,
        'data': <String, Object?>{
          'avatarUrl': '/api/users/7/avatar?v=server-version',
        },
      });
    });
    final BackendApi api = BackendApi(
      baseUrl: Uri.parse('https://example.test'),
      token: () => 'secret-token',
      httpClient: client,
    );
    addTearDown(api.close);

    final String url = await api.uploadOwnAvatar(
      bytes: Uint8List.fromList(<int>[1, 2, 3]),
      filename: 'avatar.png',
      contentType: 'image/png',
    );
    expect(url, '/api/users/7/avatar?v=server-version');
    expect(client.last!.headers['Authorization'], 'Bearer secret-token');
  });

  test('上传失败保留稳定错误，不把 2xx+success=false 当成功', () async {
    final _CaptureClient client = _CaptureClient(
      (http.BaseRequest request) async => _jsonResponse(<String, Object?>{
        'success': false,
        'error': <String, Object?>{
          'code': 'VALIDATION_FAILED',
          'message': '文件格式无效',
          'fields': <String, Object?>{'file': '只支持 PNG/JPEG'},
        },
      }),
    );
    final BackendApi api = BackendApi(
      baseUrl: Uri.parse('https://example.test'),
      token: () => 'token',
      httpClient: client,
    );
    addTearDown(api.close);

    await expectLater(
      api.uploadOwnAvatar(
        bytes: Uint8List.fromList(<int>[1]),
        filename: 'avatar.png',
        contentType: 'image/png',
      ),
      throwsA(
        isA<AppFailure>()
            .having(
              (AppFailure failure) => failure.kind,
              'kind',
              FailureKind.validation,
            )
            .having(
              (AppFailure failure) => failure.fields['file'],
              'file',
              '只支持 PNG/JPEG',
            ),
      ),
    );
  });
}
