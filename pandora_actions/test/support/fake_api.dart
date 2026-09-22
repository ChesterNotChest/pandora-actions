import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/session/session.dart';
import 'package:pandora_actions/core/session/session_scope.dart';

/// 一层假 HTTP：按 (方法, 路径) 给应答，完全不碰网络。
///
/// 两端共用同一层。应答体的形状必须与真实服务端一致 —— 即
/// `{success, data}` / `{success, error:{message}}`，因为业务代码判成功看的是
/// 服务端给的 `success`，不看 HTTP 状态码。
typedef ApiHandler = (int status, Object body) Function(
  String method,
  String path,
  String requestBody,
);

/// 一次成功的应答。
(int, Object) okJson(Object? data) => (200, <String, Object?>{
      'success': true,
      'data': data,
    });

/// 一次失败的应答。[status] 用 4xx/5xx，服务端也确实这么回。
(int, Object) failJson(int status, String message) => (status, <String, Object?>{
      'success': false,
      'error': <String, Object?>{'message': message},
    });

/// 没登记过的路径。写测试时撞见它，说明假服务端缺一条路由 —— 补齐即可。
(int, Object) noRoute(String path) => failJson(404, '没这条路径: $path');

/// 一次被假服务端记下来的调用。
class ApiCall {
  ApiCall(this.method, this.path, this.body);

  final String method;
  final String path;
  final String body;

  /// 请求体解析成 JSON。剥掉 chopper 可能带的 `content-type` 之类，此处只留原文。
  Map<String, Object?> get json => body.isEmpty
      ? const <String, Object?>{}
      : (jsonDecode(body) as Map).cast<String, Object?>();

  /// 请求体里的某个字段。
  Object? operator [](String key) => json[key];

  @override
  String toString() => '$method $path';
}

/// 路径是否命中模板（`{id}` 匹配任意一段）。查询串不在模板里 ——
/// 假 HTTP 只拿得到 `uri.path`，形如 `/api/journals` 的模板对带参请求同样命中。
bool matchesPattern(String method, String pattern, String callMethod,
    String callPath) {
  if (method != callMethod) return false;
  final segments = pattern.split('/');
  final parts = callPath.split('/');
  if (parts.length != segments.length) return false;
  for (var i = 0; i < parts.length; i++) {
    final segment = segments[i];
    final isWildcard = segment.startsWith('{') && segment.endsWith('}');
    if (!isWildcard && segment != parts[i]) return false;
  }
  return true;
}

/// 一条路由：方法 + 路径模板（`{id}` 表示任意一段）。
class _Route {
  _Route(this.method, this.pattern, this.reply);

  final String method;
  final String pattern;
  final (int, Object) Function(ApiCall call) reply;

  bool matches(ApiCall call) =>
      matchesPattern(method, pattern, call.method, call.path);
}

/// 可链式声明的假服务端。
///
/// ```dart
/// final api = FakeApi()
///   ..ok('GET', '/api/users', [{'id': 1, 'name': '张三'}])
///   ..fail('POST', '/api/ai/analyze', 502, '模型服务不可用');
/// ```
///
/// [fallback] 留给「整套路由已经有一份，只想改其中一条」的场合：登记表要的是
/// **有状态的**那一条（第一次失败、第二次成功，用来验「重试」真的重取了一次），
/// 而整套路由写成 `fieldHandler(...)` 这样的普通函数。给了 fallback，没被
/// [on]/[ok]/[fail] 命中的路径就交给它，调用记录照样由本类收着。
///
/// 每个界面、每条用例都该拿一个**新的**实例：调用记录是断言的一部分，
/// 混在一起就说不清「这一次点按发出了什么请求」。
class FakeApi {
  FakeApi({this.fallback});

  final ApiHandler? fallback;

  final List<ApiCall> calls = <ApiCall>[];
  final List<_Route> _routes = <_Route>[];

  FakeApi on(
    String method,
    String pattern,
    (int, Object) Function(ApiCall call) reply,
  ) {
    _routes.add(_Route(method, pattern, reply));
    return this;
  }

  FakeApi ok(String method, String pattern, Object? data) =>
      on(method, pattern, (_) => okJson(data));

  /// 固定失败的应答（例如部署目标上 AI 密钥未生效时的 502）。
  FakeApi fail(String method, String pattern, int status, String message) =>
      on(method, pattern, (_) => failJson(status, message));

  ApiHandler get handler => (method, path, body) {
        final call = ApiCall(method, path, body);
        calls.add(call);
        for (final route in _routes) {
          if (route.matches(call)) return route.reply(call);
        }
        final inherited = fallback;
        return inherited == null
            ? noRoute(path)
            : inherited(method, path, body);
      };

  /// 命中某个模板的调用次数。断言「有没有再取一次」就靠它。
  int count(String method, String pattern) => calls
      .where((call) => matchesPattern(method, pattern, call.method, call.path))
      .length;

  /// 最近一次命中某个模板的调用。
  ApiCall? lastCall(String method, String pattern) {
    for (final call in calls.reversed) {
      if (matchesPattern(method, pattern, call.method, call.path)) return call;
    }
    return null;
  }

  bool called(String method, String pattern) => count(method, pattern) > 0;
}

/// 在假 HTTP 的 zone 里跑一段用例。
///
/// Session 一构造就把 chopper 客户端建好，故必须在 zone 里构造 ——
/// 出了这个 zone 再建，请求会真的发出去。
Future<void> runWithApi(
  ApiHandler handler,
  Future<void> Function(Session session) body,
) async {
  await HttpOverrides.runZoned(() async {
    final session = Session();
    addTearDown(session.dispose);
    await body(session);
  }, createHttpClient: (_) => _FakeClient(handler));
}

/// 把一页挂到 SessionScope + MaterialApp 下，并等它稳定。
///
/// 每个控件都要在**干净初态**下点按，所以这个函数在一次用例里会被反复调用：
/// 重新 pumpWidget 会换掉整棵树，上一轮 push 出去的页面、弹出的对话框、
/// 留下的 SnackBar 计时器都随之消失。
Future<void> pumpPage(
  WidgetTester tester,
  Session session,
  Widget page, {
  Size size = const Size(1080, 2070),
  double devicePixelRatio = 3,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = devicePixelRatio;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    SessionScope(session: session, child: MaterialApp(home: page)),
  );
  await tester.pumpAndSettle();
}

/// 把整棵树拆掉（换成空盒子）。下一轮再 pumpPage 时就是新的一棵树。
///
/// 不能只 pop 路由：对话框、SnackBar、内部状态都得一起走。换根最省事，
/// 也顺手让上一轮挂着的计时器随 State 的 dispose 一起取消。
Future<void> resetTree(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
}

// ── 假 HTTP 本身 ────────────────────────────────────────────────

class _FakeClient implements HttpClient {
  _FakeClient(this.handler);

  final ApiHandler handler;

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async =>
      _FakeRequest(method, url, handler);

  /// 部署目标的证书固定客户端一建好就往上挂这个回调
  /// （见 lib/core/api/pinned_client_io.dart）。假 HTTP 不握手、不校验证书，
  /// 故收下即可 —— 这里没有 TLS，固定与否无从谈起。
  @override
  set badCertificateCallback(
    bool Function(X509Certificate cert, String host, int port)? callback,
  ) {}

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('${invocation.memberName} 未实现');
}

class _FakeRequest implements HttpClientRequest {
  _FakeRequest(this.method, this.uri, this.handler);

  @override
  final String method;
  @override
  final Uri uri;
  final ApiHandler handler;
  final _FakeHeaders _headers = _FakeHeaders();
  final List<int> _bytes = <int>[];

  @override
  bool followRedirects = true;
  @override
  int maxRedirects = 5;
  @override
  int contentLength = -1;
  @override
  bool persistentConnection = true;

  @override
  HttpHeaders get headers => _headers;

  @override
  Future<void> addStream(Stream<List<int>> stream) async {
    await stream.forEach(_bytes.addAll);
  }

  @override
  Future<HttpClientResponse> close() async {
    final (status, body) = handler(
      method,
      uri.path,
      utf8.decode(_bytes, allowMalformed: true),
    );
    return _FakeResponse(status, jsonEncode(body));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('${invocation.memberName} 未实现');
}

class _FakeResponse extends Stream<List<int>> implements HttpClientResponse {
  _FakeResponse(this.statusCode, this.body);

  final String body;

  @override
  final int statusCode;

  @override
  final HttpHeaders headers = _FakeHeaders();

  @override
  int get contentLength => -1;

  @override
  bool get isRedirect => false;

  @override
  List<RedirectInfo> get redirects => const <RedirectInfo>[];

  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;

  @override
  bool get persistentConnection => false;

  @override
  String get reasonPhrase => '';

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) =>
      Stream<List<int>>.value(utf8.encode(body)).listen(
        onData,
        onError: onError,
        onDone: onDone,
        cancelOnError: cancelOnError,
      );

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('${invocation.memberName} 未实现');
}

class _FakeHeaders implements HttpHeaders {
  final Map<String, List<String>> _values = {
    'content-type': <String>['application/json; charset=utf-8'],
  };

  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {
    _values[name.toLowerCase()] =
        value is List ? value.map((e) => '$e').toList() : <String>['$value'];
  }

  @override
  void forEach(void Function(String name, List<String> values) action) {
    _values.forEach(action);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('${invocation.memberName} 未实现');
}
