// 浏览器加载验收（冷/暖缓存）—— frontend--client-entrypoints。
//
// 用 Chrome DevTools Protocol 驱动真实浏览器，对**最终部署镜像**的
// 未登录入口与已登录代表页面分别测量：
//   · 冷加载：清空本站缓存与站点存储后导航，统计全部静态响应编码后正文；
//   · 暖加载：保留缓存再次导航，校验未变资源从缓存复用或 304（正文为零）；
//   · 禁缓存诊断：DevTools 等价设置（Network.setCacheDisabled），只作诊断，
//     不得据此判定暖加载失效。
// 同时记录镜像版本、浏览器版本、机器、视口、网络带宽/RTT、CPU 限速与缓存条件，
// 报告可用时间的中位数与最慢值、资源编码后大小、状态码与缓存来源；
// API 正文与 API 等待单独列出。
//
// 运行：
//   dart run tool/browser_load_acceptance.dart \
//     --login-url https://host/admins/login \
//     --page-url  https://host/admins/personnel \
//     --chrome "C:\Program Files\Google\Chrome\Application\chrome.exe" \
//     --image-version 2026.11.1-rc3 \
//     --runs 5 --viewport 1440x900 \
//     --down-kbps 20000 --up-kbps 10000 --latency-ms 40 --cpu-throttle 1 \
//     --out build/perf
//
// 退出码：0 通过；1 违反（超预算 / 暖加载重复传输 / 页面不可用）；2 用法错误。
//
// ⚠️ 缺少 --page-url 会直接失败：不允许只测空壳入口就宣称验收通过。
// ⚠️ curl 的 TTFB/HEAD/Range 或解码后大小不能替代本工具的浏览器可用时间与传输正文。

import 'dart:async';
import 'dart:convert';
import 'dart:io';

const int kBudgetBytes = 16 * 1024 * 1024; // 16 MiB，与规格一致

/// 已在工具中实现的真实浏览器具名用例。参数测试锁定该集合，避免把新增
/// case 只写进 usage/switch 却没有可执行入口。
const Set<String> kBrowserScenarioCases = <String>{
  'loginEntryResources',
  'backgroundStartsAfterReady',
  'preparationDownloadConcurrency',
  'preparationReusesInFlight',
  'preparationFailureAndResume',
  'workspacePreparationGate',
  'deferredLoginResources',
  'allStaticImagesPrepared',
  'privateImageAuthorization',
  'font_business_coverage',
  'adminFontBusinessCoverage',
  'deepLinkRetry',
  'warmContentCache',
  'privateAndMissingCache',
};

bool isKnownBrowserScenarioCase(String name) =>
    kBrowserScenarioCases.contains(name);

bool browserScenarioRequiresRealLogin(String name) =>
    name == 'preparationReusesInFlight' ||
    name == 'preparationFailureAndResume' ||
    name == 'workspacePreparationGate' ||
    name == 'font_business_coverage' ||
    name == 'adminFontBusinessCoverage' ||
    name == 'deepLinkRetry' ||
    name == 'warmContentCache';

/// 该条问题属于「未验证」：不算通过，也不当作失败，结论为 inconclusive。
const String kUnverifiedPrefix = '[未验证] ';

// ── 判定策略（纯函数，可单测）────────────────────────────────────

/// 一次加载运行里由浏览器实测得到的探针结果（不做推断）。
class PageProbe {
  const PageProbe({
    required this.finalUrl,
    required this.appReady,
    required this.rendered,
    required this.interactive,
    this.documentStatus,
    this.pageMarkerPresent,
    this.localStorageEntries,
  });

  /// 导航结束后的 `location.href`（真实最终地址）。
  final String? finalUrl;

  /// 根首帧标记（`window.__pandoraEntryReady`）。
  final bool appReady;

  /// Flutter 视图已渲染且有尺寸。
  final bool rendered;

  /// 视图中心可命中（首个正常页面操作可执行）。
  final bool interactive;

  final int? documentStatus;

  /// 页面级就绪标记（`--page-marker`）是否成立；未要求时为 null。
  final bool? pageMarkerPresent;

  /// 冷启动清空存储后该源的 localStorage 条目数；无法读取时为 null。
  final int? localStorageEntries;
}

/// 地址是否落在登录路由上。
///
/// 兼容部署基础路径：应用内路由是 `/login`，浏览器地址是 `/admins/login`，
/// 因此按路径段后缀匹配（查询串与 hash 忽略）。
bool isLoginLocation(String url, String loginPath) {
  final uri = Uri.tryParse(url);
  if (uri == null) {
    return false;
  }
  final path = uri.path.isEmpty ? '/' : uri.path;
  final normalized = loginPath.startsWith('/') ? loginPath : '/$loginPath';
  return path == normalized ||
      path.endsWith(normalized) ||
      path.contains('$normalized/');
}

/// 规范化地址以便比较重定向：只比路径（忽略基础路径以外的查询串与 hash）。
String normalizeLocation(String url) {
  final uri = Uri.tryParse(url);
  if (uri == null) {
    return url;
  }
  return uri.path.isEmpty ? '/' : uri.path;
}

/// 单次运行的判定：返回问题清单，空表示该次运行可信。
///
/// [requiresAuthenticatedSession] 为 true 时（代表页面），必须同时具备：
/// 真实登录准备、最终地址不是登录页、页面级就绪标记（或显式降级为未验证）。
List<String> evaluateRun({
  required String label,
  required String cacheMode,
  required String targetUrl,
  required String loginPath,
  required PageProbe probe,
  required bool requiresAuthenticatedSession,
  required bool loginPrepared,
  required bool pageMarkerRequired,
  required bool rootOnlyReadinessAllowed,
  required bool hasPassingColdRun,
}) {
  final problems = <String>[];
  final prefix = '$label [$cacheMode]';

  if (requiresAuthenticatedSession && !loginPrepared) {
    problems.add(
      '$prefix 代表页面需要已登录会话，但本次运行没有真实登录准备机制'
      '（--login-script 会驱动真实登录）：不得以空壳或登录页冒充已登录代表页',
    );
  }

  final finalUrl = probe.finalUrl;
  if (finalUrl == null || finalUrl.isEmpty) {
    problems.add('$prefix 无法读取最终地址（location.href）');
  } else {
    final onLogin = isLoginLocation(finalUrl, loginPath);
    if (requiresAuthenticatedSession && onLogin) {
      problems.add(
        '$prefix 被守卫重定向到登录页（$finalUrl）：未建立真实登录会话，'
        '本次结果不能计为已登录代表页',
      );
    } else if (!onLogin &&
        normalizeLocation(finalUrl) != normalizeLocation(targetUrl)) {
      problems.add('$prefix 最终地址与目标不符：$finalUrl（目标 $targetUrl）');
    }
  }

  if (!probe.appReady) {
    problems.add('$prefix 根首帧标记未出现（__pandoraEntryReady）');
  }
  if (!probe.rendered) {
    problems.add('$prefix Flutter 视图未渲染（无尺寸）');
  }
  if (!probe.interactive) {
    problems.add('$prefix 页面中心不可命中：首个正常页面操作无法执行');
  }
  if (requiresAuthenticatedSession && pageMarkerRequired) {
    if (probe.pageMarkerPresent != true) {
      problems.add('$prefix 缺少页面级就绪标记（--page-marker）：仅根首帧不代表该页面本身可用');
    }
  }

  if (cacheMode == 'cold' &&
      probe.localStorageEntries != null &&
      probe.localStorageEntries! > 0) {
    problems.add(
      '$prefix 冷加载前未真正清空本站存储（localStorage 仍有 '
      '${probe.localStorageEntries} 条）：登录条件可能残留',
    );
  }
  if (cacheMode == 'warm' && !hasPassingColdRun) {
    problems.add('$prefix 暖加载缺少一次成功的冷加载作为前置，结果不可解释');
  }

  // 仅根首帧可用的显式降级：记为未验证，不能当预算/可用性通过。
  if (requiresAuthenticatedSession &&
      rootOnlyReadinessAllowed &&
      !pageMarkerRequired &&
      probe.pageMarkerPresent == null) {
    problems.add(
      '$kUnverifiedPrefix$prefix 显式允许仅根首帧判定：'
      '该次结果不能计入通过，整次验收结论为未验证',
    );
  }

  return problems;
}

/// 汇总判定结果：问题判定通过与否，警告只作记录。
class AcceptanceDecision {
  const AcceptanceDecision({
    required this.problems,
    required this.warnings,
    required this.unverified,
  });

  final List<String> problems;
  final List<String> warnings;
  final List<String> unverified;

  bool get passed => problems.isEmpty && unverified.isEmpty;

  /// `pass` / `fail` / `inconclusive`。
  String get verdict {
    if (problems.isNotEmpty) {
      return 'fail';
    }
    if (unverified.isNotEmpty) {
      return 'inconclusive';
    }
    return 'pass';
  }
}

/// 汇总判定：所有运行的问题 + 全局前置条件。
AcceptanceDecision evaluateAcceptance({
  required bool authenticatedPageRequested,
  required bool loginPreparationConfigured,
  required bool pageMarkerConfigured,
  required bool rootOnlyReadinessAllowed,
  required List<List<String>> coldRunProblems,
  required List<List<String>> warmRunProblems,
  required List<List<String>> diagnosticRunProblems,
  required bool coldBudgetExceeded,
  required bool warmReuseViolated,
}) {
  final problems = <String>[];
  final warnings = <String>[];
  final unverified = <String>[];

  void absorb(List<String> runProblems) {
    for (final problem in runProblems) {
      if (problem.startsWith(kUnverifiedPrefix)) {
        unverified.add(problem);
      } else {
        problems.add(problem);
      }
    }
  }

  if (authenticatedPageRequested && !loginPreparationConfigured) {
    problems.add(
      '代表页面需要已登录会话，但未提供 --login-script：'
      '没有真实 API/凭据时必须如实失败，不得造登录或把登录页当代表页',
    );
  }
  if (authenticatedPageRequested &&
      loginPreparationConfigured &&
      !pageMarkerConfigured &&
      !rootOnlyReadinessAllowed) {
    problems.add(
      '代表页面缺少 --page-marker：无法证明该页面自身已渲染出内容；'
      '如确实只能判定根首帧，请显式加 --allow-root-only-readiness 并接受未验证结论',
    );
  }

  for (final run in coldRunProblems) {
    absorb(run);
  }
  for (final run in warmRunProblems) {
    absorb(run);
  }
  if (coldBudgetExceeded) {
    problems.add('冷加载静态正文超过 16 MiB 预算');
  }
  if (warmReuseViolated) {
    problems.add('暖加载存在未复用正文的静态资源（应 304 或缓存命中）');
  }
  // 诊断分组（DevTools 禁用缓存）只作诊断，不改变结论。
  for (final run in diagnosticRunProblems) {
    for (final problem in run) {
      warnings.add('禁缓存诊断分组（不改变结论）：$problem');
    }
  }
  return AcceptanceDecision(
    problems: problems,
    warnings: warnings,
    unverified: unverified,
  );
}

const String _usage = '''
用法：dart run tool/browser_load_acceptance.dart
  --scenario-case <case>   具名验收：loginEntryResources / backgroundStartsAfterReady /
                           preparationDownloadConcurrency / preparationReusesInFlight /
                           preparationFailureAndResume / workspacePreparationGate /
                           deferredLoginResources / allStaticImagesPrepared /
                           privateImageAuthorization / font_business_coverage /
                           adminFontBusinessCoverage / deepLinkRetry /
                           warmContentCache / privateAndMissingCache；
                           此时仍需 --login-url 与 --chrome；deepLinkRetry 另需
                           --page-url 与真实 --login-script
  [--font-reference-dir <dir>] 字体业务 case 的完整字体参考构建目录
  [--font-reference-url <url>] 完整字体参考构建的登录 URL（必须可真实登录）
  --login-url <URL>        未登录入口（必填）
  --page-url <URL>         已登录代表页面（必填；不允许只测空壳入口）
  --chrome <path>          Chrome/Chromium 可执行文件（必填）
  --image-version <tag>    被测镜像版本（必填，随报告归档）
  [--login-script <file>]  真实登录准备脚本（在登录页执行，驱动真实登录）。
                           代表页面（非 /login）没有它时**如实失败**，不会造登录。
  [--auth-file <json>]     隔离验收的 username/password JSON；仅用于需要真实登录的
                           具名 case，绝不写入报告。
  [--page-marker <js>]     页面级就绪表达式（在该页面求值为 true 才算页面可用）。
                           代表页面缺少它时失败；如确实只能看根首帧，
                           加 --allow-root-only-readiness 并把结论降级为未验证。
  [--login-path /login]    登录路由（识别"被守卫重定向到登录页"）
  [--runs 5]               每类加载的测量次数（至少 5）
  [--viewport 1440x900]
  [--down-kbps N] [--up-kbps N] [--latency-ms N]   网络条件（省略即不限速）
  [--cpu-throttle N]       CPU 限速倍数（1 = 不限速）
  [--api-prefix /api/]     API 路径前缀（可重复；API 正文单独统计）
  [--diagnostic-runs 1]    禁缓存诊断次数（单独分组，不改变结论）
  [--ready-timeout-ms 60000]
  [--label <名称>]         本次验收标签
  [--out build/perf]       报告输出目录

退出码：0 通过；1 失败；3 未验证（不得当作通过）；2 用法错误。
每次运行都会记录最终地址（location.href）：代表页面若与 /login 相同或被守卫
重定向到登录页，即判失败，不允许拿登录页冒充已登录代表页。
冷/诊断分组在清空本站存储后会核对 localStorage 条目数，避免登录条件残留。
''';

String? _namedArg(List<String> args, String name) {
  final index = args.indexOf(name);
  if (index < 0 || index + 1 >= args.length) {
    return null;
  }
  return args[index + 1];
}

Future<int> _runNamedCase(List<String> args, int scenarioIndex) async {
  final name = scenarioIndex + 1 < args.length ? args[scenarioIndex + 1] : null;
  final loginUrl = _namedArg(args, '--login-url');
  final pageUrl = _namedArg(args, '--page-url');
  final chrome = _namedArg(args, '--chrome');
  final authFilePath = _namedArg(args, '--auth-file');
  final fontReferenceDir = _namedArg(args, '--font-reference-dir');
  final fontReferenceUrl = _namedArg(args, '--font-reference-url');
  final loginPath = _namedArg(args, '--login-path') ?? '/login';
  final outDir = _namedArg(args, '--out') ?? 'build/perf';
  if (name == null ||
      loginUrl == null ||
      chrome == null ||
      !File(chrome).existsSync()) {
    stderr.writeln(
      '--scenario-case 需要 --scenario-case <case> --login-url <url> --chrome <path>',
    );
    return 2;
  }
  if (!isKnownBrowserScenarioCase(name)) {
    stderr.writeln('未知 --scenario-case：$name');
    return 2;
  }
  String? username;
  String? password;
  if (authFilePath != null) {
    final file = File(authFilePath);
    if (!file.existsSync()) {
      stderr.writeln('--auth-file 文件不存在：$authFilePath');
      return 2;
    }
    final decoded = jsonDecode(file.readAsStringSync());
    if (decoded is! Map) {
      stderr.writeln('--auth-file 必须是 JSON 对象');
      return 2;
    }
    username = decoded['username']?.toString();
    password = decoded['password']?.toString();
  }
  final origin = Uri.parse(loginUrl).origin;
  final session = await _ChromeSession.launch(chrome, width: 1440, height: 900);
  final client = await CdpClient.connect(session.browserWsUrl);
  late final Map<String, Object?> report;
  try {
    final page = await _NamedPage.open(client);
    try {
      switch (name) {
        case 'loginEntryResources':
          report = await _loginEntryResources(page, loginUrl);
        case 'backgroundStartsAfterReady':
          report = await _backgroundStartsAfterReady(page, loginUrl);
        case 'preparationDownloadConcurrency':
          report = await _preparationDownloadConcurrency(page, loginUrl);
        case 'preparationReusesInFlight':
          if (username == null || password == null) {
            stderr.writeln(
              'preparationReusesInFlight 需要真实 --auth-file（username/password）',
            );
            return 2;
          }
          report = await _preparationReusesInFlight(
            page,
            loginUrl: loginUrl,
            username: username,
            password: password,
            loginPath: loginPath,
          );
        case 'preparationFailureAndResume':
          if (username == null || password == null) {
            stderr.writeln(
              'preparationFailureAndResume 需要真实 --auth-file（username/password）',
            );
            return 2;
          }
          report = await _preparationFailureAndResume(
            page,
            loginUrl: loginUrl,
            username: username,
            password: password,
            loginPath: loginPath,
          );
        case 'workspacePreparationGate':
          if (pageUrl == null || username == null || password == null) {
            stderr.writeln(
              'workspacePreparationGate 需要 --page-url 与真实 --auth-file',
            );
            return 2;
          }
          report = await _workspacePreparationGate(
            page,
            loginUrl: loginUrl,
            pageUrl: pageUrl,
            username: username,
            password: password,
            loginPath: loginPath,
          );
        case 'deferredLoginResources':
          report = await _deferredLoginResources(page, loginUrl);
        case 'allStaticImagesPrepared':
          report = await _allStaticImagesPrepared(page, loginUrl);
        case 'privateImageAuthorization':
          report = await _privateImageAuthorization(page, loginUrl);
        case 'font_business_coverage':
        case 'adminFontBusinessCoverage':
          if (username == null || password == null) {
            stderr.writeln('adminFontBusinessCoverage 需要真实 --auth-file');
            return 2;
          }
          report = await _adminFontBusinessCoverage(
            page,
            loginUrl: loginUrl,
            pageUrl: pageUrl ?? '${_adminBaseUrl(loginUrl)}personnel',
            username: username,
            password: password,
            loginPath: loginPath,
            referenceDir: fontReferenceDir,
            referenceUrl: fontReferenceUrl,
            outDir: outDir,
          );
        case 'deepLinkRetry':
          if (pageUrl == null || username == null || password == null) {
            stderr.writeln(
              'deepLinkRetry 需要 --page-url 与真实 --auth-file（username/password）；'
              '不得以伪登录或登录页冒充已登录深链验收',
            );
            return 2;
          }
          report = await _deepLinkRetry(
            page,
            loginUrl: loginUrl,
            pageUrl: pageUrl,
            username: username,
            password: password,
            loginPath: loginPath,
          );
        case 'warmContentCache':
          if (username == null || password == null) {
            stderr.writeln('warmContentCache 需要真实 --auth-file');
            return 2;
          }
          report = await _warmContentCacheAuthenticated(
            page,
            loginUrl: loginUrl,
            username: username,
            password: password,
            loginPath: loginPath,
          );
        case 'privateAndMissingCache':
          report = await _privateAndMissingCache(page, origin);
        default:
          stderr.writeln('未知 --scenario-case：$name');
          return 2;
      }
    } finally {
      await page.close();
    }
  } finally {
    await client.close();
    await session.dispose();
  }

  final directory = Directory(outDir)..createSync(recursive: true);
  final stamp = DateTime.now()
      .toIso8601String()
      .replaceAll(':', '')
      .replaceAll('-', '')
      .split('.')
      .first;
  report['case'] = name;
  report['measuredAt'] = DateTime.now().toIso8601String();
  final json = File('${directory.path}/browser-case-$name-$stamp.json');
  json.writeAsStringSync(const JsonEncoder.withIndent('  ').convert(report));
  stdout.writeln(const JsonEncoder.withIndent('  ').convert(report));
  stdout.writeln('JSON：${json.path}');
  final problems = (report['problems'] as List?) ?? const <Object>[];
  return problems.isEmpty ? 0 : 1;
}

const String _preparationStateProbe = r'''
JSON.stringify({
  loginReadyAt: window.__adminLoginReadyAt || null,
  preparationStartedAt: window.__adminPreparationStartedAt || null,
  workspaceReady: window.__adminWorkspaceReady === true,
  workspaceReadyAt: window.__adminWorkspaceReadyAt || null,
  state: window.__adminPreparationState || null,
  phase: window.__adminPreparationPhase || null,
  phaseLog: window.__adminPreparationPhaseLog || "",
  initialLocation: window.__adminInitialLocation || null,
  href: window.location.href
})
''';

class _PreparationObservation {
  const _PreparationObservation({
    required this.loginReadyAt,
    required this.workspaceReadyAt,
    required this.state,
    required this.beforeLoginReady,
    required this.afterLoginReady,
    required this.problems,
  });

  final double? loginReadyAt;
  final double? workspaceReadyAt;
  final Map<String, Object?> state;
  final List<_ObservedRequest> beforeLoginReady;
  final List<_ObservedRequest> afterLoginReady;
  final List<String> problems;
}

Future<_PreparationObservation> _observePreparation(
  _NamedPage page,
  String loginUrl,
) async {
  await page.clearCache();
  await page.navigate(loginUrl);
  final loginState = await _waitForPreparation(page, workspace: false);
  final loginReadyAt = (loginState['loginReadyAt'] as num?)?.toDouble();
  final problems = <String>[];
  if (loginReadyAt == null) {
    problems.add('登录可用帧标记未出现（__adminLoginReadyAt）');
  }
  final workspaceState = await _waitForPreparation(page, workspace: true);
  final workspaceReadyAt = (workspaceState['workspaceReadyAt'] as num?)
      ?.toDouble();
  if (workspaceState['workspaceReady'] != true) {
    problems.add('登录后未在超时内完成全量准备（__adminWorkspaceReady）');
  }
  final cutoff = loginReadyAt ?? double.infinity;
  final before = page.observed
      .where((request) => request.startedAt != null)
      .where((request) => request.startedMs <= cutoff)
      .toList(growable: false);
  final after = page.observed
      .where((request) => request.startedAt != null)
      .where((request) => request.startedMs > cutoff)
      .toList(growable: false);
  return _PreparationObservation(
    loginReadyAt: loginReadyAt,
    workspaceReadyAt: workspaceReadyAt,
    state: workspaceState,
    beforeLoginReady: before,
    afterLoginReady: after,
    problems: problems,
  );
}

Future<Map<String, Object?>> _waitForPreparation(
  _NamedPage page, {
  required bool workspace,
}) async {
  final stopwatch = Stopwatch()..start();
  var state = <String, Object?>{};
  while (stopwatch.elapsedMilliseconds < 60000) {
    state = await page.evaluate(_preparationStateProbe);
    if (workspace && state['workspaceReady'] == true) return state;
    if (!workspace && state['loginReadyAt'] != null) return state;
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
  return state;
}

String _requestPath(String url) => Uri.tryParse(url)?.path ?? url;

bool _isPart(String url) => _requestPath(url).endsWith('.part.js');

bool _isRuntimeManifest(String url) =>
    _requestPath(url).endsWith('/admin-web-runtime.json');

bool _isFontShard(String url) {
  final path = _requestPath(url);
  return path.contains('/assets/fonts/') && path.contains('/shards/');
}

bool _isStaticAsset(String url) {
  final path = _requestPath(url);
  return path.endsWith('.png') ||
      path.endsWith('.jpg') ||
      path.endsWith('.jpeg') ||
      path.endsWith('.webp') ||
      path.endsWith('.svg') ||
      path.endsWith('.ico') ||
      path.endsWith('.frag');
}

bool _isBusinessApi(String url) => _requestPath(url).contains('/api/');

Future<Map<String, Object?>> _fetchJson(String url) async {
  final client = HttpClient();
  try {
    final request = await client.getUrl(Uri.parse(url));
    final response = await request.close();
    final body = await response.transform(utf8.decoder).join();
    if (response.statusCode != 200) {
      throw StateError('GET $url returned ${response.statusCode}');
    }
    final decoded = jsonDecode(body);
    if (decoded is! Map) {
      throw StateError('GET $url did not return a JSON object');
    }
    return Map<String, Object?>.from(decoded);
  } finally {
    client.close(force: true);
  }
}

// ignore: unused_element
Future<bool> _loginAndWait(
  _NamedPage page, {
  required String loginUrl,
  required String username,
  required String password,
  required String loginPath,
}) async {
  await page.navigate(loginUrl);
  if (!await page.fillLogin(username, password)) return false;
  await Future<void>.delayed(const Duration(milliseconds: 250));
  if (!await page.submitLogin()) return false;
  return _waitUntilPageLeftLogin(page, loginPath);
}

class _ConcurrencyEvent {
  const _ConcurrencyEvent(this.atMs, this.delta);

  final double atMs;
  final int delta;
}

int _maxConcurrent(
  Iterable<_ObservedRequest> requests, {
  required double startMs,
  required double endMs,
}) {
  final events = <_ConcurrencyEvent>[];
  for (final request in requests) {
    if (request.startedAt == null) continue;
    final start = request.startedMs;
    if (start < startMs || start > endMs) continue;
    final finish = request.finishedAt == null
        ? endMs
        : request.finishedMs.clamp(start, endMs);
    if (finish < start) continue;
    events
      ..add(_ConcurrencyEvent(start, 1))
      ..add(_ConcurrencyEvent(finish, -1));
  }
  events.sort((a, b) {
    final byTime = a.atMs.compareTo(b.atMs);
    if (byTime != 0) return byTime;
    // A request ending at the same instant as another starts is not overlap.
    return a.delta.compareTo(b.delta);
  });
  var active = 0;
  var maximum = 0;
  for (final event in events) {
    active += event.delta;
    if (active > maximum) maximum = active;
  }
  return maximum;
}

List<String> _phaseSequence(String phaseLog) => phaseLog
    .split(';')
    .where((entry) => entry.trim().isNotEmpty)
    .map((entry) => entry.split('@').first)
    .toList(growable: false);

Future<Map<String, Object?>> _loginEntryResources(
  _NamedPage page,
  String loginUrl,
) async {
  final observation = await _observePreparation(page, loginUrl);
  final problems = <String>[...observation.problems];
  final firstScreen = observation.beforeLoginReady;
  final after = observation.afterLoginReady;
  final firstScreenPaths = firstScreen.map(
    (request) => _requestPath(request.url),
  );

  final forbidden = <String>[
    if (firstScreen.any((request) => _isPart(request.url))) 'deferred part',
    if (firstScreen.any((request) => _isRuntimeManifest(request.url)))
      'runtime manifest',
    if (firstScreenPaths.any((path) => path.contains('/assets/shaders/')))
      'shader',
    if (firstScreenPaths.any((path) => path == '/admins/main.dart.js'))
      'legacy root main',
  ];
  if (forbidden.isNotEmpty) {
    problems.add('登录可用前请求了非首屏资源：${forbidden.join(', ')}');
  }

  final versionedEngines = <String>{};
  for (final path in firstScreenPaths) {
    if (path.contains('/canvaskit/')) {
      final rest = path.split('/canvaskit/').last.split('/').first;
      if (RegExp(r'^[0-9a-f]{64}$').hasMatch(rest)) {
        versionedEngines.add(rest);
      }
    }
  }
  if (versionedEngines.length != 1) {
    problems.add('登录可用前应只选一套版本化 CanvasKit，实际=${versionedEngines.length}');
  }

  final partUrls = after
      .where((request) => _isPart(request.url))
      .map((request) => request.url)
      .toSet();
  if (partUrls.length < 7) {
    problems.add('登录可用后自动准备的业务 part 不足 7 个，实际=${partUrls.length}');
  }
  if (!after.any((request) => _isRuntimeManifest(request.url))) {
    problems.add('登录可用后未自动请求 admin-web-runtime.json');
  }
  if (!after.any((request) => _isFontShard(request.url))) {
    problems.add('登录可用后未自动下载完整字体分片');
  }
  if (after.any((request) => _isBusinessApi(request.url))) {
    problems.add('后台全量准备请求了业务 API（疑似隐藏页数据）');
  }
  if (observation.state['state'] != 'ready') {
    problems.add('全量准备状态不是 ready：${observation.state['state']}');
  }

  final failures = page.responses
      .where((response) => (response['status'] as int? ?? 0) >= 400)
      .map((response) => '${response['status']} ${response['url']}')
      .toList();
  if (failures.isNotEmpty) {
    problems.add('登录准备存在错误响应：${failures.join(', ')}');
  }

  return <String, Object?>{
    'verdict': problems.isEmpty ? 'pass' : 'fail',
    'problems': problems,
    'loginReadyAt': observation.loginReadyAt,
    'workspaceReadyAt': observation.workspaceReadyAt,
    'preparationState': observation.state,
    'requestCount': page.requests.length,
    'versionedEngineGroups': versionedEngines.toList(),
    'firstScreenRequests': firstScreen.map((request) => request.url).toList(),
    'postLoginRequests': after.map((request) => request.url).toList(),
    'businessParts': partUrls.toList()..sort(),
    'requests': page.requests,
  };
}

Future<Map<String, Object?>> _backgroundStartsAfterReady(
  _NamedPage page,
  String loginUrl,
) async {
  final observation = await _observePreparation(page, loginUrl);
  final problems = <String>[...observation.problems];
  final before = observation.beforeLoginReady;
  final after = observation.afterLoginReady;
  if (before.any(
    (request) => _isPart(request.url) || _isRuntimeManifest(request.url),
  )) {
    problems.add('登录可用前已开始全量业务 part/runtime 下载');
  }
  if (!after.any((request) => _isPart(request.url))) {
    problems.add('登录可用后没有自动开始业务 part 加载');
  }
  if (!after.any((request) => _isRuntimeManifest(request.url))) {
    problems.add('登录可用后没有自动开始运行时清单下载');
  }
  if (!after.any((request) => _isFontShard(request.url))) {
    problems.add('登录可用后没有自动开始完整字体下载');
  }
  if (observation.state['state'] != 'ready') {
    problems.add('后台准备未完成或状态异常：${observation.state['state']}');
  }
  return <String, Object?>{
    'verdict': problems.isEmpty ? 'pass' : 'fail',
    'problems': problems,
    'loginReadyAt': observation.loginReadyAt,
    'workspaceReadyAt': observation.workspaceReadyAt,
    'preparationStartedAt': observation.state['preparationStartedAt'],
    'preparationState': observation.state,
    'beforeLoginReadyRequests': before.map((request) => request.url).toList(),
    'afterLoginReadyRequests': after.map((request) => request.url).toList(),
  };
}

Future<Map<String, Object?>> _deepLinkRetry(
  _NamedPage page, {
  required String loginUrl,
  required String pageUrl,
  required String username,
  required String password,
  required String loginPath,
}) async {
  final problems = <String>[];
  await page.clearCache();
  await page.navigate(loginUrl);
  if (!await page.fillLogin(username, password)) {
    problems.add('登录页未找到可填写的账号/密码输入');
  }
  await Future<void>.delayed(const Duration(milliseconds: 250));
  if (!await page.submitLogin()) {
    problems.add('登录页未找到可点击的“登录”语义按钮');
  }
  final leftLogin = await _waitUntilPageLeftLogin(page, loginPath);
  if (!leftLogin) {
    problems.add('真实登录后仍停留在登录页');
  }
  // Let the authenticated runtime/session settle before opening a fresh
  // archive document; otherwise the new document can race session restore.
  await Future<void>.delayed(const Duration(milliseconds: 1000));
  final authenticatedHref = (await page.evaluate(
    _readyProbe,
  ))['href']?.toString();
  if (authenticatedHref == null ||
      isLoginLocation(authenticatedHref, loginPath)) {
    problems.add('登录后未能建立稳定的已登录文档');
  }

  await page.clearCache();
  await page.failNextRequest('admin-web-runtime.json');
  await page.navigate(pageUrl);
  final failedState = await _waitForPreparationState(
    page,
    targetState: 'failed',
    timeoutMs: 20000,
  );
  if (failedState['state'] != 'failed') {
    problems.add('注入运行时清单失败后未进入 failed 关口状态');
  }
  final failedHref = failedState['href']?.toString() ?? '';
  if (Uri.tryParse(failedHref)?.path != Uri.tryParse(pageUrl)?.path) {
    problems.add('准备失败时深链目标已丢失：$failedHref');
  }
  final retryClicked = await page.clickSemantics('重试');
  if (!retryClicked) {
    problems.add('准备失败后未找到可点击的“重试”语义按钮');
  }
  final state = await _waitForPreparation(page, workspace: true);
  if (state['workspaceReady'] != true) {
    problems.add('用户重试后全量准备仍未 ready');
  }
  final href = state['href']?.toString() ?? '';
  if (Uri.tryParse(href)?.path != Uri.tryParse(pageUrl)?.path) {
    problems.add('用户重试后深链目标丢失：最终 $href');
  }
  final paths = page.requests.map(_requestPath).toList(growable: false);
  if (paths.any((path) => path.startsWith('/admins/goals/web-fonts.json'))) {
    problems.add('字体清单按路由目录解析：/admins/goals/web-fonts.json');
  }
  if (paths.any(
    (path) => path.startsWith('/admins/goals/admin-web-runtime.json'),
  )) {
    problems.add('运行时清单按路由目录解析：/admins/goals/admin-web-runtime.json');
  }
  if (!paths.contains('/admins/web-fonts.json')) {
    problems.add('深链刷新未从文档 base 请求 /admins/web-fonts.json');
  }
  if (!paths.contains('/admins/admin-web-runtime.json')) {
    problems.add('深链刷新未从文档 base 请求 /admins/admin-web-runtime.json');
  }
  return <String, Object?>{
    'verdict': problems.isEmpty ? 'pass' : 'fail',
    'problems': problems,
    'failedState': failedState,
    'loginReadyAt': state['loginReadyAt'],
    'workspaceReadyAt': state['workspaceReadyAt'],
    'preparationState': state,
    'finalUrl': href,
    'retryClicked': retryClicked,
    'requests': page.requests,
  };
}

Future<Map<String, Object?>> _waitForPreparationState(
  _NamedPage page, {
  required String targetState,
  required int timeoutMs,
}) async {
  final stopwatch = Stopwatch()..start();
  var state = <String, Object?>{};
  while (stopwatch.elapsedMilliseconds < timeoutMs) {
    state = await page.evaluate(_preparationStateProbe);
    if (state['state'] == targetState) return state;
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
  return state;
}

Future<bool> _waitUntilPageLeftLogin(_NamedPage page, String loginPath) async {
  final stopwatch = Stopwatch()..start();
  while (stopwatch.elapsedMilliseconds < 60000) {
    final probe = await page.evaluate(_readyProbe);
    final href = probe['href']?.toString();
    if (href != null && !isLoginLocation(href, loginPath)) return true;
    await Future<void>.delayed(const Duration(milliseconds: 200));
  }
  return false;
}

Future<Map<String, Object?>> _preparationDownloadConcurrency(
  _NamedPage page,
  String loginUrl,
) async {
  final observation = await _observePreparation(page, loginUrl);
  final problems = <String>[...observation.problems];
  final start = observation.loginReadyAt;
  final end =
      observation.workspaceReadyAt ??
      DateTime.now().millisecondsSinceEpoch.toDouble();
  final after = observation.afterLoginReady;
  final fontRequests = after
      .where((request) => _isFontShard(request.url))
      .toList();
  final staticRequests = after
      .where((request) => _isStaticAsset(request.url))
      .toList();
  final partRequests = after.where((request) => _isPart(request.url)).toList();
  if (start == null) {
    problems.add('缺少登录可用时间，无法统计准备窗口');
  } else {
    if (fontRequests.isEmpty) problems.add('准备窗口内没有字体分片请求');
    if (staticRequests.isEmpty) problems.add('准备窗口内没有静态资源请求');
    if (partRequests.isEmpty) problems.add('准备窗口内没有业务 part 请求');
    final all = <_ObservedRequest>[
      ...fontRequests,
      ...staticRequests,
      ...partRequests,
    ];
    final peak = _maxConcurrent(all, startMs: start, endMs: end);
    if (peak > 2) {
      problems.add('后台准备实际在途请求峰值为 $peak，超过 2');
    }
    final phases = _phaseSequence(
      observation.state['phaseLog']?.toString() ?? '',
    );
    for (final phase in <String>['fonts', 'static', 'code', 'ready']) {
      if (!phases.contains(phase)) {
        problems.add('准备阶段缺少 $phase 转换标记');
      }
    }
    final ordered = <String>[];
    for (final phase in phases) {
      if (ordered.isEmpty || ordered.last != phase) ordered.add(phase);
    }
    final expectedIndex = <String, int>{
      'fonts': 0,
      'static': 1,
      'code': 2,
      'ready': 3,
    };
    var lastIndex = -1;
    for (final phase in ordered) {
      final index = expectedIndex[phase];
      if (index == null) continue;
      if (index < lastIndex) {
        problems.add('准备阶段顺序倒退：$ordered');
        break;
      }
      lastIndex = index;
    }
    return <String, Object?>{
      'verdict': problems.isEmpty ? 'pass' : 'fail',
      'problems': problems,
      'loginReadyAt': observation.loginReadyAt,
      'workspaceReadyAt': observation.workspaceReadyAt,
      'windowMs': end - start,
      'phaseSequence': ordered,
      'fontRequestCount': fontRequests.length,
      'staticRequestCount': staticRequests.length,
      'partRequestCount': partRequests.length,
      'maxInFlight': peak,
      'fontRequests': fontRequests.map((request) => request.url).toList(),
      'staticRequests': staticRequests.map((request) => request.url).toList(),
      'partRequests': partRequests.map((request) => request.url).toList(),
    };
  }
  return <String, Object?>{
    'verdict': 'fail',
    'problems': problems,
    'loginReadyAt': observation.loginReadyAt,
    'workspaceReadyAt': observation.workspaceReadyAt,
    'phaseSequence': _phaseSequence(
      observation.state['phaseLog']?.toString() ?? '',
    ),
  };
}

Future<Map<String, Object?>> _warmContentCacheAuthenticated(
  _NamedPage page, {
  required String loginUrl,
  required String username,
  required String password,
  required String loginPath,
}) async {
  final problems = <String>[];
  await page.clearCache();
  await page.navigate(loginUrl);
  if (!await page.fillLogin(username, password)) {
    problems.add('暖缓存冷加载前无法填写登录表单');
  }
  await Future<void>.delayed(const Duration(milliseconds: 250));
  await page.submitLogin();
  if (!await _waitUntilPageLeftLogin(page, loginPath)) {
    problems.add('暖缓存冷加载前真实登录失败');
  }
  final firstState = await _waitForPreparation(page, workspace: true);
  final immutable = page.requests
      .where(
        (url) =>
            (url.contains('/admins/code/') ||
                url.contains('/admins/canvaskit/') ||
                (url.contains('/assets/fonts/') &&
                    (url.contains('/shards/') ||
                        url.endsWith('/NotoSansSC.woff2')))) &&
            !url.contains('admin-web-runtime.json'),
      )
      .toSet();
  final responseStart = page.responses.length;
  final beforeReloadOrigin = (await page.evaluate(
    '(function(){return JSON.stringify({origin: performance.timeOrigin});})()',
  ))['origin'];
  await page.reload();
  final stopwatch = Stopwatch()..start();
  var warmState = <String, Object?>{};
  var newOrigin = beforeReloadOrigin;
  while (stopwatch.elapsedMilliseconds < 60000) {
    newOrigin = (await page.evaluate(
      '(function(){return JSON.stringify({origin: performance.timeOrigin});})()',
    ))['origin'];
    warmState = await page.evaluate(_preparationStateProbe);
    if (newOrigin != beforeReloadOrigin &&
        warmState['workspaceReady'] == true) {
      break;
    }
    await Future<void>.delayed(const Duration(milliseconds: 200));
  }
  if (newOrigin == beforeReloadOrigin) {
    problems.add('普通刷新没有产生新的浏览器文档');
  }
  if (warmState['workspaceReady'] != true) {
    problems.add('暖缓存新文档未重新完成代码加载和字库注册');
  }
  final phases = _phaseSequence(warmState['phaseLog']?.toString() ?? '');
  for (final phase in <String>['fonts', 'static', 'code', 'ready']) {
    if (!phases.contains(phase)) {
      problems.add('暖缓存新文档准备阶段缺少 $phase');
    }
  }
  final warmResponses = page.responses
      .skip(responseStart)
      .where((response) => immutable.contains(response['url']))
      .toList(growable: false);
  for (final url in immutable) {
    final response = warmResponses
        .where((item) => item['url'] == url)
        .lastOrNull;
    if (response == null) {
      problems.add('暖缓存缺少响应：$url');
      continue;
    }
    final cached =
        response['fromDiskCache'] == true ||
        response['fromMemoryCache'] == true ||
        page.servedFromCache.contains(url);
    if (!cached) {
      problems.add('暖缓存未复用正文：$url');
    }
  }
  return <String, Object?>{
    'verdict': problems.isEmpty ? 'pass' : 'fail',
    'problems': problems,
    'coldState': firstState,
    'warmState': warmState,
    'immutableCount': immutable.length,
    'immutableUrls': immutable.toList()..sort(),
    'newDocument': newOrigin != beforeReloadOrigin,
    'warmResponses': warmResponses,
  };
}

// ignore: unused_element
Future<Map<String, Object?>> _warmContentCache(
  _NamedPage page,
  String loginUrl,
) async {
  final problems = <String>[];
  await page.clearCache();
  await page.navigate(loginUrl);
  final first = page.requests;
  final immutable = <String>{
    for (final url in first)
      if (RegExp(r'/admins/(?:code|canvaskit|assets/fonts/web-)/')
              .hasMatch(url) &&
          !url.contains('/admin-web-runtime.json'))
        url,
  };
  final mainUrl = first
      .where((url) => url.contains('/code/') && url.endsWith('/main.dart.js'))
      .firstOrNull;
  final engineUrls = first.where((url) => url.contains('/canvaskit/')).toList();
  if (mainUrl == null || engineUrls.isEmpty) {
    problems.add('暖缓存冷加载未取得 hashed main/CanvasKit');
  }
  await page.navigate(loginUrl);
  final warmResponses = page.responses
      .where((response) => immutable.contains(response['url']))
      .toList();
  for (final url in immutable) {
    final response = warmResponses
        .where((item) => item['url'] == url)
        .lastOrNull;
    if (response == null) {
      problems.add('暖缓存缺少响应：$url');
      continue;
    }
    if (response['status'] != 200 ||
        (response['fromDiskCache'] != true &&
            response['fromMemoryCache'] != true &&
            !page.servedFromCache.contains(url))) {
      problems.add(
        '暖缓存未命中 immutable：$url (status=${response['status']}, '
        'disk=${response['fromDiskCache']}, '
        'memory=${response['fromMemoryCache']}, '
        'servedFromCache=${page.servedFromCache.contains(url)})',
      );
    }
  }
  return <String, Object?>{
    'verdict': problems.isEmpty ? 'pass' : 'fail',
    'problems': problems,
    'immutableUrls': immutable.toList(),
    'warmResponses': warmResponses,
  };
}

Future<Map<String, Object?>> _privateAndMissingCache(
  _NamedPage page,
  String origin,
) async {
  final problems = <String>[];
  await page.navigate('$origin/admins/');
  final missingUrl = '$origin/admins/code/${'0' * 64}/missing.part.js';
  final privateUrl = '$origin/admins/api/avatars/u1.png';
  await page.navigate(privateUrl, waitForReady: false);
  final private = page.lastResponseFor(privateUrl);
  await page.navigate(missingUrl, waitForReady: false);
  final missing = page.lastResponseFor(missingUrl);
  for (final entry in <String, Map<String, Object?>?>{
    'private': private,
    'missing': missing,
  }.entries) {
    final response = entry.value;
    if (response == null) {
      problems.add('${entry.key} 无响应');
      continue;
    }
    if (response['status'] != 404) {
      problems.add('${entry.key} 应为 404，实际 ${response['status']}');
    }
    final headers = (response['headers'] as Map?) ?? const {};
    final cache = headers['cache-control'] ?? headers['Cache-Control'];
    if (cache != 'no-store') {
      problems.add('${entry.key} 必须 no-store，实际 $cache');
    }
  }
  return <String, Object?>{
    'verdict': problems.isEmpty ? 'pass' : 'fail',
    'problems': problems,
    'private': private,
    'missing': missing,
  };
}

String _adminBaseUrl(String loginUrl) {
  final uri = Uri.parse(loginUrl);
  var path = uri.path;
  if (path.endsWith('/login')) {
    path = path.substring(0, path.length - '/login'.length);
  }
  if (!path.endsWith('/')) path = '$path/';
  return uri.replace(path: path, query: null, fragment: null).toString();
}

List<Map<String, Object?>> _manifestAssets(Map<String, Object?> manifest) {
  final raw = manifest['assets'];
  if (raw is! List) return const <Map<String, Object?>>[];
  return raw
      .whereType<Map>()
      .map((item) {
        return <String, Object?>{
          for (final entry in item.entries) entry.key.toString(): entry.value,
        };
      })
      .toList(growable: false);
}

String _manifestAssetUrl(String baseUrl, Object? path) =>
    Uri.parse(baseUrl).resolve(path?.toString() ?? '').toString();

Future<Map<String, Object?>> _preparationReusesInFlight(
  _NamedPage page, {
  required String loginUrl,
  required String username,
  required String password,
  required String loginPath,
}) async {
  final problems = <String>[];
  await page.clearCache();
  await page.setNetworkConditions(
    offline: false,
    latencyMs: 50,
    downloadBytesPerSecond: 1250000,
    uploadBytesPerSecond: 250000,
  );
  await page.navigate(loginUrl);
  final initial = await _waitForPreparation(page, workspace: false);
  final startedAt = initial['preparationStartedAt'];
  if (initial['loginReadyAt'] == null) {
    problems.add('登录可用帧标记未出现，无法区分首屏前后');
  }
  // First submit deliberately fails. The same document then retries with the
  // same background preparation Future; the slow network keeps preparation in
  // flight while both auth attempts happen.
  if (!await page.fillLogin(username, '${password}_wrong')) {
    problems.add('无法填写真实登录表单');
  }
  await Future<void>.delayed(const Duration(milliseconds: 200));
  if (!await page.submitLogin()) {
    problems.add('未找到可点击的登录按钮');
  }
  await Future<void>.delayed(const Duration(milliseconds: 1200));
  final afterFailure = await page.evaluate(_readyProbe);
  final remainedOnLogin = isLoginLocation(
    afterFailure['href']?.toString() ?? '',
    loginPath,
  );
  if (!remainedOnLogin) {
    problems.add('故意失败的登录没有停留在登录页，后续复用断言不可解释');
  }
  if (!await page.fillLogin(username, password)) {
    problems.add('登录失败后无法用真实键盘重新填写账号/密码');
  }
  await Future<void>.delayed(const Duration(milliseconds: 250));
  if (!await page.submitLogin()) {
    problems.add('登录失败后未找到可点击的登录按钮');
  }
  if (!await _waitUntilPageLeftLogin(page, loginPath)) {
    problems.add('真实登录失败后再次提交仍未进入管理端');
  }
  final readyState = await _waitForPreparation(page, workspace: true);
  final workspaceReadyAt = (readyState['workspaceReadyAt'] as num?)?.toDouble();
  final authRequests = page.observed
      .where(
        (request) =>
            _requestPath(request.url).contains('/api/admin/auth/login') &&
            request.status != null,
      )
      .toList(growable: false);
  final successfulAuth = authRequests
      .where((request) => request.status == 200)
      .firstOrNull;
  if (successfulAuth == null) {
    problems.add('没有观察到成功的 /api/admin/auth/login 200 响应');
  } else if (workspaceReadyAt != null &&
      successfulAuth.startedMs >= workspaceReadyAt) {
    problems.add('鉴权请求直到全量准备完成后才开始，未与后台准备并行');
  }
  if (readyState['workspaceReady'] != true) {
    problems.add('同一文档重试后全量准备仍未 ready');
  }
  if (readyState['preparationStartedAt'] != startedAt) {
    problems.add('登录失败重试后准备任务被重建（startedAt 已变化）');
  }
  final runtimeRequests = page.requests.where(_isRuntimeManifest).toList();
  if (runtimeRequests.length != 1) {
    problems.add('同版本运行时清单被重复请求：${runtimeRequests.length} 次');
  }
  final shardUrls = page.requests.where(_isFontShard).toList();
  if (shardUrls.length != shardUrls.toSet().length) {
    problems.add('有字体分片被重复下载');
  }
  final base = _adminBaseUrl(loginUrl);
  Map<String, Object?> manifest;
  try {
    manifest = await _fetchJson('${base}admin-web-runtime.json');
  } catch (error) {
    problems.add('无法读取运行时清单：$error');
    manifest = const <String, Object?>{};
  }
  final expectedShards = page.requests
      .where((url) => url.contains('/shards/full-'))
      .toSet()
      .length;
  if (expectedShards < 16) {
    problems.add('准备阶段只请求了 $expectedShards 个规范字体分片，少于 16');
  }
  final expectedParts = _manifestAssets(manifest)
      .where(
        (asset) =>
            asset['category'] == 'code' &&
            asset['path'].toString().endsWith('.part.js'),
      )
      .map((asset) => _manifestAssetUrl(base, asset['path']))
      .toSet();
  final missingParts = expectedParts
      .where((url) => !page.requests.contains(url))
      .toList();
  if (missingParts.isNotEmpty) {
    problems.add('准备完成但缺少 ${missingParts.length} 个业务 part');
  }
  return <String, Object?>{
    'verdict': problems.isEmpty ? 'pass' : 'fail',
    'problems': problems,
    'preparationStartedAt': startedAt,
    'loginReadyAt': initial['loginReadyAt'],
    'workspaceReadyAt': workspaceReadyAt,
    'failedLoginStayedOnLogin': remainedOnLogin,
    'authAttempts': authRequests.length,
    'successfulAuthStartedAt': successfulAuth?.startedMs,
    'runtimeManifestRequests': runtimeRequests.length,
    'fontShardRequests': shardUrls.length,
    'expectedPartCount': expectedParts.length,
    'finalState': readyState,
  };
}

Future<Map<String, Object?>> _preparationFailureAndResume(
  _NamedPage page, {
  required String loginUrl,
  required String username,
  required String password,
  required String loginPath,
}) async {
  final problems = <String>[];
  await page.clearCache();
  await page.addInitScript('''
(function () {
  try {
    var connection = navigator.connection || {};
    Object.defineProperty(connection, 'saveData', {
      configurable: true,
      get: function () { return true; }
    });
    Object.defineProperty(navigator, 'connection', {
      configurable: true,
      value: connection
    });
  } catch (error) {
    window.__saveDataInjectionError = String(error);
  }
})();
''');
  await page.navigate(loginUrl);
  final initial = await _waitForPreparation(page, workspace: false);
  final saveDataProbe = await page.evaluate(
    "(function(){return JSON.stringify({saveData: !!(navigator.connection&&navigator.connection.saveData), error: window.__saveDataInjectionError || null});})()",
  );
  if (saveDataProbe['saveData'] != true) {
    problems.add('浏览器 saveData 注入未生效：$saveDataProbe');
  }
  if (initial['loginReadyAt'] == null) {
    problems.add('登录可用帧标记未出现');
  }
  await Future<void>.delayed(const Duration(milliseconds: 1500));
  final pausedShards = page.requests.where(_isFontShard).length;
  if (pausedShards != 0) {
    problems.add('省流模式下准入前仍下载了 $pausedShards 个字体分片，未暂停后台准备');
  }
  await page.fillLogin(username, password);
  await Future<void>.delayed(const Duration(milliseconds: 250));
  await page.failNextRequest('admin-web-runtime.json');
  await page.submitLogin();
  if (!await _waitUntilPageLeftLogin(page, loginPath)) {
    problems.add('省流/暂停期间登录不可用或未完成');
  }
  final failed = await _waitForPreparationState(
    page,
    targetState: 'failed',
    timeoutMs: 30000,
  );
  if (failed['state'] != 'failed') {
    problems.add('必需运行时清单失败后没有进入 failed 状态');
  }
  final failureText = await page.waitForSemanticText(
    '准备工作区失败',
    timeoutMs: 5000,
  );
  if (!failureText) {
    problems.add('失败态没有向用户显示“准备工作区失败”');
  }
  final retryClicked = await page.clickSemantics('重试');
  if (!retryClicked) {
    problems.add('失败态没有可点击的重试按钮');
  }
  final ready = await _waitForPreparation(page, workspace: true);
  if (ready['workspaceReady'] != true) {
    problems.add('省流模式下准入后重试仍未完成必需准备');
  }
  final shardUrls = page.requests.where(_isFontShard).toList();
  if (shardUrls.length != shardUrls.toSet().length) {
    problems.add('重试时重复下载了已成功的字体分片');
  }
  final firstShardAt = page.observed
      .where((request) => _isFontShard(request.url))
      .map((request) => request.startedMs)
      .firstOrNull;
  if (firstShardAt != null &&
      (initial['loginReadyAt'] as num?) != null &&
      firstShardAt < (initial['loginReadyAt'] as num).toDouble()) {
    problems.add('字体分片在登录可用前开始下载');
  }
  return <String, Object?>{
    'verdict': problems.isEmpty ? 'pass' : 'fail',
    'problems': problems,
    'saveDataPausedBeforeAdmission': pausedShards == 0,
    'saveDataProbe': saveDataProbe,
    'failedState': failed,
    'failedMessageVisible': failureText,
    'retryClicked': retryClicked,
    'readyState': ready,
    'fontShardRequests': shardUrls.length,
    'uniqueFontShards': shardUrls.toSet().length,
  };
}

Future<Map<String, Object?>> _workspacePreparationGate(
  _NamedPage page, {
  required String loginUrl,
  required String pageUrl,
  required String username,
  required String password,
  required String loginPath,
}) async {
  final problems = <String>[];
  await page.clearCache();
  await page.delayNextRequest('full-00.woff2', const Duration(seconds: 4));
  await page.delayNextRequest(
    'admin-web-runtime.json',
    const Duration(seconds: 4),
  );
  await page.delayNextRequest(
    'main.dart.js_1.part.js',
    const Duration(seconds: 4),
  );
  await page.navigate(loginUrl);
  await page.ensureSemantics();
  await _waitForPreparation(page, workspace: false);
  if (!await page.fillLogin(username, password)) {
    problems.add('无法填写真实登录表单');
  }
  await Future<void>.delayed(const Duration(milliseconds: 250));
  await page.submitLogin();
  if (!await _waitUntilPageLeftLogin(page, loginPath)) {
    problems.add('真实登录未进入管理端');
  }
  final phasesWithGate = <String>{};
  final stopwatch = Stopwatch()..start();
  var readyAt = 0.0;
  var gateShown = false;
  var businessApiBeforeReady = false;
  while (stopwatch.elapsedMilliseconds < 45000) {
    final state = await page.evaluate(_preparationStateProbe);
    final text = await page.semanticsText();
    if (text.contains('正在准备工作区')) {
      gateShown = true;
      final phase = state['phase']?.toString() ?? '';
      if (phase.isNotEmpty) phasesWithGate.add(phase);
    }
    if (state['workspaceReady'] != true &&
        page.requests.any(
          (url) =>
              _requestPath(url).contains('/api/users/active-count') ||
              _requestPath(url).contains('/api/departments/count'),
        )) {
      businessApiBeforeReady = true;
    }
    if (state['workspaceReady'] == true) {
      readyAt = (state['workspaceReadyAt'] as num?)?.toDouble() ?? 0;
      break;
    }
    await Future<void>.delayed(const Duration(milliseconds: 250));
  }
  if (!gateShown) {
    problems.add('准备期间没有出现“正在准备工作区”语义内容');
  }
  for (final phase in <String>['fonts', 'static', 'code']) {
    if (!phasesWithGate.contains(phase)) {
      problems.add('未在 $phase 阶段观察到准备关口过渡页');
    }
  }
  if (businessApiBeforeReady) {
    problems.add('准备关口 ready 前请求了首页业务数据');
  }
  if (readyAt == 0) {
    problems.add('45 秒内未完成全量准备');
  }
  final businessApiAt = page.observed
      .where(
        (request) =>
            _requestPath(request.url).contains('/api/users/active-count'),
      )
      .map((request) => request.startedMs)
      .where((at) => readyAt > 0 && at >= readyAt)
      .firstOrNull;
  final readyToBusinessMs = businessApiAt == null
      ? null
      : businessApiAt - readyAt;
  if (businessApiAt == null) {
    problems.add('ready 后没有观察到真实首页业务请求');
  } else if (readyToBusinessMs! > 3000) {
    problems.add(
      'ready 到真实业务请求耗时 ${readyToBusinessMs.toStringAsFixed(0)}ms，存在固定等待',
    );
  }
  await page.navigate(pageUrl);
  await _waitForPreparation(page, workspace: true);
  final finalHref =
      (await page.evaluate(_readyProbe))['href']?.toString() ?? '';
  if (Uri.tryParse(finalHref)?.path != Uri.tryParse(pageUrl)?.path) {
    problems.add('准备完成后未进入原目标：$finalHref');
  }
  // Session expiry must not show protected content even though static bytes are
  // already prepared.
  await page.clearSiteData(Uri.parse(loginUrl).origin);
  await page.navigate(pageUrl);
  await Future<void>.delayed(const Duration(seconds: 4));
  final expiredHref =
      (await page.evaluate(_readyProbe))['href']?.toString() ?? '';
  if (!isLoginLocation(expiredHref, loginPath)) {
    problems.add('会话失效后仍停留在受保护地址：$expiredHref');
  }
  return <String, Object?>{
    'verdict': problems.isEmpty ? 'pass' : 'fail',
    'problems': problems,
    'phasesWithGate': phasesWithGate.toList()..sort(),
    'gateShown': gateShown,
    'readyAt': readyAt == 0 ? null : readyAt,
    'readyToBusinessMs': readyToBusinessMs,
    'businessApiBeforeReady': businessApiBeforeReady,
    'expiredHref': expiredHref,
  };
}

Future<Map<String, Object?>> _deferredLoginResources(
  _NamedPage page,
  String loginUrl,
) async {
  final problems = <String>[];
  await page.clearCache();
  await page.navigate(loginUrl);
  await page.ensureSemantics();
  await _waitForPreparation(page, workspace: false);
  final partsBeforeReady = page.requests.where(_isPart).toList();
  if (partsBeforeReady.isNotEmpty) {
    problems.add('登录可用前已请求 ${partsBeforeReady.length} 个业务 part');
  }
  final state = await _waitForPreparation(page, workspace: true);
  if (state['workspaceReady'] != true) {
    problems.add('登录后未完成全部业务代码加载');
  }
  final base = _adminBaseUrl(loginUrl);
  Map<String, Object?> manifest;
  try {
    manifest = await _fetchJson('${base}admin-web-runtime.json');
  } catch (error) {
    problems.add('无法读取运行时清单：$error');
    manifest = const <String, Object?>{};
  }
  final expectedParts = _manifestAssets(manifest)
      .where(
        (asset) =>
            asset['category'] == 'code' &&
            asset['path'].toString().endsWith('.part.js'),
      )
      .map((asset) => _manifestAssetUrl(base, asset['path']))
      .toSet();
  final missing = expectedParts
      .where((url) => !page.requests.contains(url))
      .toList();
  if (missing.isNotEmpty) {
    problems.add('登录后未自动加载全部业务 part，缺少 ${missing.length} 个');
  }
  if (page.requests.any(_isBusinessApi)) {
    problems.add('应用启动阶段请求了业务 API（疑似隐藏页数据）');
  }
  return <String, Object?>{
    'verdict': problems.isEmpty ? 'pass' : 'fail',
    'problems': problems,
    'partsBeforeLoginReady': partsBeforeReady.length,
    'expectedPartCount': expectedParts.length,
    'loadedPartCount': expectedParts
        .where((url) => page.requests.contains(url))
        .length,
    'businessApiRequests': page.requests.where(_isBusinessApi).toList(),
    'finalState': state,
  };
}

Future<Map<String, Object?>> _allStaticImagesPrepared(
  _NamedPage page,
  String loginUrl,
) async {
  final problems = <String>[];
  await page.clearCache();
  await page.navigate(loginUrl);
  await _waitForPreparation(page, workspace: false);
  final state = await _waitForPreparation(page, workspace: true);
  final base = _adminBaseUrl(loginUrl);
  Map<String, Object?> manifest;
  try {
    manifest = await _fetchJson('${base}admin-web-runtime.json');
  } catch (error) {
    problems.add('无法读取运行时清单：$error');
    manifest = const <String, Object?>{};
  }
  final images = _manifestAssets(manifest)
      .where((asset) {
        final path = asset['path']?.toString() ?? '';
        return asset['category'] == 'image' &&
            RegExp(r'\.(png|jpe?g|webp|svg|ico)$').hasMatch(path);
      })
      .toList(growable: false);
  if (images.isEmpty) {
    problems.add('运行时清单没有静态图片，无法证明全量图片准备');
  }
  for (final image in images) {
    final url = _manifestAssetUrl(base, image['path']);
    final response = page.responses
        .where((item) => item['url'] == url)
        .lastOrNull;
    if (response == null) {
      problems.add('准备完成前未请求静态图片：$url');
    } else if (response['status'] != 200) {
      problems.add('静态图片 $url 状态 ${response['status']}');
    }
  }
  if (state['workspaceReady'] != true) {
    problems.add('静态图片准备未纳入统一 ready');
  }
  return <String, Object?>{
    'verdict': problems.isEmpty ? 'pass' : 'fail',
    'problems': problems,
    'imageCount': images.length,
    'images': images.map((asset) => asset['path']).toList(),
    'finalState': state,
  };
}

Future<Map<String, Object?>> _privateImageAuthorization(
  _NamedPage page,
  String loginUrl,
) async {
  final problems = <String>[];
  await page.clearCache();
  await page.navigate(loginUrl);
  await _waitForPreparation(page, workspace: false);
  final state = await _waitForPreparation(page, workspace: true);
  final base = _adminBaseUrl(loginUrl);
  Map<String, Object?> manifest;
  try {
    manifest = await _fetchJson('${base}admin-web-runtime.json');
  } catch (error) {
    problems.add('无法读取运行时清单：$error');
    manifest = const <String, Object?>{};
  }
  final assets = _manifestAssets(manifest);
  if (assets.any((asset) => asset['path'].toString().contains('/api/'))) {
    problems.add('运行时清单包含业务 API 资源');
  }
  if (assets.any((asset) => asset['path'].toString().contains('avatar'))) {
    problems.add('运行时清单包含私有头像');
  }
  if (page.requests.any(
    (url) =>
        _requestPath(url).contains('/api/users') ||
        _requestPath(url).contains('/api/avatars'),
  )) {
    problems.add('未登录准备阶段枚举了人员或头像 API');
  }
  final origin = Uri.parse(loginUrl).origin;
  final privateUrl = '$origin/admins/api/avatars/u1.png';
  await page.navigate(privateUrl, waitForReady: false);
  final private = page.lastResponseFor(privateUrl);
  if (private == null) {
    problems.add('私有头像请求没有响应');
  } else {
    final status = private['status'] as int? ?? 0;
    if (!<int>[401, 403, 404].contains(status)) {
      problems.add('未登录私有头像应被拒绝，实际 $status');
    }
    final headers = (private['headers'] as Map?) ?? const {};
    final cache = headers['cache-control'] ?? headers['Cache-Control'];
    if (cache != 'no-store') {
      problems.add('私有头像缓存策略不是 no-store：$cache');
    }
  }
  if (state['workspaceReady'] != true) {
    problems.add('静态准备未完成，无法建立对照');
  }
  return <String, Object?>{
    'verdict': problems.isEmpty ? 'pass' : 'fail',
    'problems': problems,
    'privateResponse': private,
    'manifestAssetCount': assets.length,
    'finalState': state,
  };
}

Future<Map<String, Object?>> _adminFontBusinessCoverage(
  _NamedPage page, {
  required String loginUrl,
  required String pageUrl,
  required String username,
  required String password,
  required String loginPath,
  String? referenceDir,
  String? referenceUrl,
  required String outDir,
}) async {
  void progress(String message) =>
      stderr.writeln('[font_business_coverage] $message');
  final problems = <String>[];
  Map<String, double> glyphClip(Map<String, double> rect) {
    final double x = (rect['x']! - 16).clamp(0, 1439).toDouble();
    final double y = (rect['y']! - 10).clamp(0, 899).toDouble();
    return <String, double>{
      'x': x,
      'y': y,
      'width': (rect['width']! + 32).clamp(32, 1440 - x).toDouble(),
      'height': (rect['height']! + 20).clamp(20, 900 - y).toDouble(),
    };
  }

  await page.clearCache();
  await page.navigate(loginUrl);
  progress('登录页已加载');
  if (!await page.fillLogin(username, password)) {
    problems.add('真实登录表单无法填写');
  }
  await Future<void>.delayed(const Duration(milliseconds: 250));
  await page.submitLogin();
  if (!await _waitUntilPageLeftLogin(page, loginPath)) {
    problems.add('真实登录未进入管理端');
  }
  final state = await _waitForPreparation(page, workspace: true);
  progress('工作区 ready=${state['workspaceReady']}');
  if (state['workspaceReady'] != true) {
    problems.add('工作区关口未 ready，不能开始业务字体验收');
  }
  final shardsBefore = page.requests.where(_isFontShard).toSet().length;
  final base = _adminBaseUrl(loginUrl);
  final personnelUrl = Uri.parse(base).resolve('personnel').toString();
  await page.navigate(personnelUrl);
  await page.ensureSemantics();
  await _waitForPreparation(page, workspace: true);
  if (!await page.waitForSemanticText('人员管理', timeoutMs: 20000)) {
    problems.add('人员页未真实渲染');
  }
  final rare = '㐀测试';
  await page.ensureSemantics();
  await page.insertText('搜索人员', '㐀');
  final searchState = await page.inputState('搜索人员');
  final searchFilled = (searchState['inputs'] as List? ?? const <Object?>[])
      .whereType<Map>()
      .any((item) => (item['valueLength'] as num?)?.toInt() == 1);
  if (!searchFilled) {
    problems.add('人员搜索 TextField 无法通过真实键盘输入 U+3400');
  }
  final rareVisible = await page.waitForSemanticText(rare, timeoutMs: 15000);
  if (!rareVisible) {
    problems.add('人员搜索未显示含 U+3400 的真实业务数据「$rare」');
  }
  final beforeDetailState = await page.inputState('搜索人员');
  final focusedBeforeDetail =
      (beforeDetailState['inputs'] as List? ?? const <Object?>[])
          .whereType<Map>()
          .any((item) => item['active'] == true && item['valueLength'] == 1);
  if (!focusedBeforeDetail) {
    problems.add('人员搜索 TextField 在详情打开前未保持焦点');
  }
  final detailClicked =
      await page.clickSemantics('查看') || await page.clickAnySemantics(rare);
  if (!detailClicked) {
    problems.add('无法打开含 U+3400 的人员详情');
  }
  final detailOpen =
      await page.waitForSemanticText('关闭', timeoutMs: 15000) ||
      await page.waitForSemanticText('人员详情', timeoutMs: 5000) ||
      await page.waitForSemanticText('编辑人员资料', timeoutMs: 5000);
  if (!detailOpen) {
    problems.add('人员详情没有可见的打开证据（关闭/人员详情/编辑人员资料）');
  }
  String? currentShot;
  Map<String, double>? currentRect;
  String? currentGlyphShot;
  Map<String, double>? currentGlyphRect;
  if (detailOpen) {
    // 等详情真实数据（身份证号等字段）进入语义树后再截图，避免把加载态
    // 与参考构建的已完成态做像素对照。
    await page.waitForSemanticText('身份证号', timeoutMs: 15000);
    await Future<void>.delayed(const Duration(milliseconds: 500));
    final closeRect = await page.semanticsRect('关闭');
    if (closeRect == null) {
      problems.add('详情中找不到可裁剪的关闭按钮区域');
    } else {
      currentRect = <String, double>{
        'x': (closeRect['x']! - 760).clamp(0, 1440).toDouble(),
        'y': (closeRect['y']! - 520).clamp(0, 900).toDouble(),
        'width': 860,
        'height': 650,
      };
      currentShot = await page.captureScreenshot(currentRect);
    }
    final rareRect = await page.semanticsRectExact(rare);
    if (rareRect != null) {
      currentGlyphRect = glyphClip(rareRect);
      currentGlyphShot = await page.captureScreenshot(currentGlyphRect);
    }
  }
  final closeClicked =
      await page.clickSemantics('关闭') ||
      await page.clickSemantics('取消') ||
      await page.clickSemantics('返回');
  if (!closeClicked) {
    problems.add('人员详情没有可点击的关闭/取消/返回按钮');
  }
  await Future<void>.delayed(const Duration(milliseconds: 500));
  final afterCloseText = await page.semanticsText();
  if (!afterCloseText.contains(rare)) {
    problems.add('关闭详情后原人员搜索结果丢失');
  }
  if (!await page.focusTextInput('搜索人员')) {
    problems.add('关闭详情后无法重新聚焦原人员搜索控件');
  }
  final restoredState = await page.inputState('搜索人员');
  final restoredField = (restoredState['inputs'] as List? ?? const <Object?>[])
      .whereType<Map>()
      .where((item) => item['active'] == true)
      .firstOrNull;
  if (restoredField == null ||
      (restoredField['valueLength'] as num?)?.toInt() != 1 ||
      (restoredField['selectionStart'] as num?)?.toInt() != 1 ||
      (restoredField['selectionEnd'] as num?)?.toInt() != 1) {
    problems.add('关闭详情后同一 TextField 的 value/selection/focus 未保持');
  }
  // IME composing/commit against the same controller.
  await page.evaluate(
    "(function(){if(document.activeElement&&document.activeElement.select)document.activeElement.select();return JSON.stringify({ok:true});})()",
  );
  await page._client.send('Input.imeSetComposition', <String, dynamic>{
    'text': '㐀',
    'selectionStart': 1,
    'selectionEnd': 1,
  }, page._sessionId);
  await page._client.send('Input.insertText', <String, dynamic>{
    'text': '㐀',
  }, page._sessionId);
  await Future<void>.delayed(const Duration(milliseconds: 300));
  final imeState = await page.inputState('搜索人员');
  final imeField = (imeState['inputs'] as List? ?? const <Object?>[])
      .whereType<Map>()
      .where((item) => item['active'] == true)
      .firstOrNull;
  if (imeField == null || (imeField['valueLength'] as num?)?.toInt() != 1) {
    problems.add('IME composing/commit 后同一 TextField 的值不正确');
  }

  final orgUrl = Uri.parse(base).resolve('org').toString();
  await page.navigate(orgUrl);
  progress('人员详情与搜索字段状态已检查，进入组织查找');
  await page.ensureSemantics();
  await _waitForPreparation(page, workspace: true);
  if (!await page.waitForSemanticText('组织架构', timeoutMs: 20000)) {
    problems.add('组织页未真实渲染');
  }
  final orgPageShot = await page.captureScreenshot(<String, double>{
    'x': 0,
    'y': 0,
    'width': 1440,
    'height': 900,
  });
  if (orgPageShot != null) {
    Directory(outDir).createSync(recursive: true);
    File('$outDir/font-org-page.png')
        .writeAsBytesSync(base64Decode(orgPageShot));
  }
  String? orgFilterLabel;
  var orgLabels = const <String>[];
  final orgWait = Stopwatch()..start();
  while (orgWait.elapsedMilliseconds < 15000 && orgFilterLabel == null) {
    orgLabels = await page.visibleInputLabels();
    orgFilterLabel =
        orgLabels.where((label) => label.contains('筛选')).firstOrNull ??
        orgLabels.firstOrNull;
    if (orgFilterLabel == null) {
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }
  }
  final orgFilterFilled =
      orgFilterLabel != null && await page.insertText(orgFilterLabel, '㐀');
  final orgInputState = orgFilterLabel == null
      ? const <String, Object?>{}
      : await page.inputState(orgFilterLabel);
  final orgLabelledHeld =
      (orgInputState['inputs'] as List? ?? const <Object?>[])
          .whereType<Map>()
          .any((item) => (item['valueLength'] as num?)?.toInt() == 1);
  final orgEditingState = await page.activeEditingState();
  final orgValueHeld =
      orgLabelledHeld ||
      (orgEditingState['editing'] == true &&
          orgEditingState['value'] == '㐀' &&
          orgEditingState['inViewport'] == true);
  if (!orgValueHeld) {
    problems.add(
      '组织查找输入无法输入并保持 U+3400'
      '（label=$orgFilterLabel，可见=$orgLabels，'
      'labeled=$orgInputState，active=$orgEditingState）',
    );
  }

  bool? tooltipShown;
  bool? sharedPeopleOpened;
  bool? sharedPeopleValueHeld;
  // 清掉 U+3400 组织筛选后再查找部门，避免把过滤空态误判成没有组织数据。
  final orgCleared = await page.clearActiveEditing();
  if (!orgCleared) {
    problems.add('组织查找输入无法通过真实键盘清空');
  }
  final departmentLoaded =
      await page.waitForSemanticText('未任命负责人', timeoutMs: 30000) ||
      await page.waitForSemanticText('负责人：', timeoutMs: 10000);
  final orgDirectoryEmpty = await page.hasSemanticTextExact('当前没有部门');
  var departmentClicked =
      departmentLoaded &&
      (await page.clickSemantics('未任命负责人') ||
          await page.clickSemantics('负责人：'));
  if (!departmentClicked && departmentLoaded) {
    // 部门卡片由整张卡片承载点击；真实指针落在部门名称行（1440x900 固定
    // 验收视口）以完成选择，随后仍以详情按钮出现作为成功证据。
    await page.clickPoint(<String, Object?>{'x': 350, 'y': 370});
    await Future<void>.delayed(const Duration(milliseconds: 600));
    departmentClicked = await page.waitForSemanticText(
      '添加部门成员',
      timeoutMs: 5000,
    );
  }
  final departmentShot = await page.captureScreenshot(<String, double>{
    'x': 0,
    'y': 0,
    'width': 1440,
    'height': 900,
  });
  if (departmentShot != null) {
    Directory(outDir).createSync(recursive: true);
    File('$outDir/font-org-department.png')
        .writeAsBytesSync(base64Decode(departmentShot));
  }
  if (!departmentClicked) {
    problems.add(
      orgDirectoryEmpty
          ? '组织页真实数据为空（当前没有部门），无法验收 Tooltip/共享人员页'
          : '组织页没有可打开的真实部门详情，无法验收 Tooltip/共享人员页',
    );
  } else {
    await page.waitForSemanticText('添加部门成员', timeoutMs: 10000);
    final tooltipHovered = await page.hoverSemantics('刷新组织架构');
    tooltipShown =
        tooltipHovered &&
        await page.waitForSemanticTextExact('刷新', timeoutMs: 4000);
    if (tooltipShown != true) {
      problems.add('部门详情的真实 Tooltip 未出现');
    }
    final addMemberClicked = await page.clickSemantics('添加部门成员');
    final memberDialogOpen =
        addMemberClicked &&
        await page.waitForSemanticText('选择职工', timeoutMs: 10000);
    if (!memberDialogOpen) {
      problems.add('部门详情无法打开“添加部门成员”以进入共享人员页');
    } else {
      final pickerClicked = await page.clickSemantics('选择职工');
      sharedPeopleOpened =
          pickerClicked &&
          await page.waitForSemanticText('搜索姓名或账号', timeoutMs: 10000);
      if (sharedPeopleOpened != true) {
        problems.add('“选择职工”未打开共享人员查找页');
      } else {
        final inserted = await page.insertText('搜索姓名或账号', '㐀');
        final sharedState = await page.activeEditingState();
        sharedPeopleValueHeld =
            inserted &&
            sharedState['editing'] == true &&
            sharedState['value'] == '㐀' &&
            sharedState['selectionStart'] == 1 &&
            sharedState['selectionEnd'] == 1 &&
            sharedState['inViewport'] == true;
        if (sharedPeopleValueHeld != true) {
          problems.add('共享人员查找页的 TextField 未保持 U+3400 value/selection');
        }
        await page.clickSemantics('返回');
        await Future<void>.delayed(const Duration(milliseconds: 500));
      }
    }
  }
  progress(
    '组织查找/共享人员/Tooltip 已检查 '
    '(tooltip=$tooltipShown shared=$sharedPeopleOpened/$sharedPeopleValueHeld)',
  );

  final auditUrl = Uri.parse(base).resolve('audit').toString();
  await page.navigate(auditUrl);
  progress('组织查找输入状态已检查，进入审计长文');
  await page.ensureSemantics();
  await _waitForPreparation(page, workspace: true);
  final auditText = await page.semanticsText();
  if (!auditText.contains('系统日志') && !auditText.contains('操作统计')) {
    problems.add('系统日志页未真实渲染');
  }
  if (auditText.length < 300) {
    problems.add('系统日志长文本内容不足，无法证明审计长文本字形覆盖');
  }

  bool? referenceFullCropPixelEqual;
  bool? referencePixelEqual;
  if (referenceUrl == null) {
    problems.add('未提供 --font-reference-url，无法完成完整字体参考构建截图裁剪对照');
  } else {
    progress('审计长文已检查，开始完整字体参考构建对照');
    final referencePage = await _NamedPage.open(page._client);
    try {
      final refLogin = referenceUrl;
      if (!await _loginAndWait(
        referencePage,
        loginUrl: refLogin,
        username: username,
        password: password,
        loginPath: loginPath,
      )) {
        problems.add('参考构建真实登录失败');
      }
      final refState = await _waitForPreparation(
        referencePage,
        workspace: true,
      );
      if (refState['workspaceReady'] != true) {
        problems.add('参考构建工作区未 ready');
      }
      final refBase = _adminBaseUrl(refLogin);
      final refPersonnel = Uri.parse(refBase).resolve('personnel').toString();
      await referencePage.navigate(refPersonnel);
      await referencePage.ensureSemantics();
      await _waitForPreparation(referencePage, workspace: true);
      await referencePage.insertText('搜索人员', '㐀');
      final refRare = await referencePage.waitForSemanticText(
        rare,
        timeoutMs: 20000,
      );
      if (!refRare) {
        problems.add('参考构建未显示含 U+3400 的人员');
      }
      final refDetailClicked =
          await referencePage.clickSemantics('查看') ||
          await referencePage.clickAnySemantics(rare);
      final refDetailOpen =
          await referencePage.waitForSemanticText('关闭', timeoutMs: 15000) ||
          await referencePage.waitForSemanticText('人员详情', timeoutMs: 5000) ||
          await referencePage.waitForSemanticText('编辑人员资料', timeoutMs: 5000);
      if (!refDetailClicked || !refDetailOpen) {
        problems.add('参考构建未能打开同一人员详情');
      }
      await referencePage.waitForSemanticText('身份证号', timeoutMs: 15000);
      await Future<void>.delayed(const Duration(milliseconds: 500));
      final refCloseRect = await referencePage.semanticsRect('关闭');
      final refRect = refCloseRect == null
          ? null
          : <String, double>{
              'x': (refCloseRect['x']! - 760).clamp(0, 1440).toDouble(),
              'y': (refCloseRect['y']! - 520).clamp(0, 900).toDouble(),
              'width': 860,
              'height': 650,
            };
      final refShot = refRect == null
          ? null
          : await referencePage.captureScreenshot(refRect);
      final refRareRect = await referencePage.semanticsRectExact(rare);
      final refGlyphRect = refRareRect == null ? null : glyphClip(refRareRect);
      final refGlyphShot = refGlyphRect == null
          ? null
          : await referencePage.captureScreenshot(refGlyphRect);
      Directory(outDir).createSync(recursive: true);
      if (currentShot != null) {
        File('$outDir/font-current.png')
            .writeAsBytesSync(base64Decode(currentShot));
      }
      if (refShot != null) {
        File('$outDir/font-reference.png')
            .writeAsBytesSync(base64Decode(refShot));
      }
      if (currentGlyphShot != null) {
        File('$outDir/font-current-glyph.png')
            .writeAsBytesSync(base64Decode(currentGlyphShot));
      }
      if (refGlyphShot != null) {
        File('$outDir/font-reference-glyph.png')
            .writeAsBytesSync(base64Decode(refGlyphShot));
      }
      if (currentShot == null || refShot == null) {
        problems.add('当前构建或参考构建缺少可比较的详情截图');
      } else {
        referenceFullCropPixelEqual = currentShot == refShot;
      }
      if (currentGlyphShot == null || refGlyphShot == null) {
        problems.add('当前构建或参考构建缺少含目标姓名的字形裁剪');
      } else {
        referencePixelEqual = currentGlyphShot == refGlyphShot;
        if (referencePixelEqual != true) {
          problems.add('目标姓名与姓名字段在参考构建/当前构建的字形像素不一致');
        }
      }
    } finally {
      await referencePage.close();
    }
    progress('参考构建对照完成');
  }

  final shardsAfter = page.requests.where(_isFontShard).toSet().length;
  if (shardsAfter != shardsBefore) {
    problems.add('业务页面交互期间新增了规范字体分片下载');
  }
  return <String, Object?>{
    'verdict': problems.isEmpty ? 'pass' : 'fail',
    'problems': problems,
    'workspaceReadyAt': state['workspaceReadyAt'],
    'rareUserVisible': rareVisible,
    'detailOpen': detailOpen,
    'searchFieldFocusedBeforeDetail': focusedBeforeDetail,
    'searchFieldRestored': restoredField != null,
    'imeFieldValuePreserved': imeField != null,
    'orgFilterFilled': orgFilterFilled,
    'orgValueHeld': orgValueHeld,
    'tooltipShown': tooltipShown,
    'sharedPeopleOpened': sharedPeopleOpened,
    'sharedPeopleValueHeld': sharedPeopleValueHeld,
    'orgDirectoryEmpty': orgDirectoryEmpty,
    'auditTextLength': auditText.length,
    'canonicalShardsBeforeBusiness': shardsBefore,
    'canonicalShardsAfterBusiness': shardsAfter,
    'referenceDir': referenceDir,
    'referenceUrl': referenceUrl,
    'fontReferenceCompared':
        referenceUrl != null &&
        currentGlyphShot != null &&
        referencePixelEqual != null,
    'referencePixelEqualScope': 'target-name-glyphs',
    'referencePixelEqual': referencePixelEqual,
    'referenceFullCropPixelEqual': referenceFullCropPixelEqual,
    'referenceGlyphCropSize': currentGlyphRect == null
        ? null
        : '${currentGlyphRect['width']}x${currentGlyphRect['height']}',
    'currentCropSize': currentRect == null
        ? null
        : '${currentRect['width']}x${currentRect['height']}',
  };
}

class _ObservedRequest {
  _ObservedRequest({required this.url, this.startedAt, this.startedWallAt});

  final String url;
  final double? startedAt;
  final double? startedWallAt;
  double? finishedAt;
  int? status;
  String? failure;

  double get startedMs =>
      startedWallAt != null ? startedWallAt! * 1000 : (startedAt ?? 0) * 1000;

  double get finishedMs {
    if (startedAt == null || finishedAt == null) return startedMs;
    return startedMs + (finishedAt! - startedAt!) * 1000;
  }
}

class _NamedPage {
  _NamedPage._(this._client, this._sessionId, this._targetId);

  final CdpClient _client;
  final String _sessionId;
  final String _targetId;
  final List<String> requests = <String>[];
  final List<Map<String, Object?>> responses = <Map<String, Object?>>[];
  final List<_ObservedRequest> observed = <_ObservedRequest>[];
  final Map<String, String> _urlsByRequestId = <String, String>{};
  final Map<String, _ObservedRequest> _observedByRequestId =
      <String, _ObservedRequest>{};
  final Set<String> servedFromCache = <String>{};
  String? _failNextUrlPart;
  final Map<String, Duration> _delays = <String, Duration>{};
  StreamSubscription<Map<String, dynamic>>? _subscription;

  static Future<_NamedPage> open(CdpClient client) async {
    final target = await client.send('Target.createTarget', <String, dynamic>{
      'url': 'about:blank',
    });
    final targetId = (target['result'] as Map?)?['targetId'] as String?;
    if (targetId == null) throw StateError('无法创建浏览器标签页');
    final attach = await client.send('Target.attachToTarget', <String, dynamic>{
      'targetId': targetId,
      'flatten': true,
    });
    final sessionId = (attach['result'] as Map?)?['sessionId'] as String?;
    if (sessionId == null) throw StateError('无法附加浏览器标签页');
    final page = _NamedPage._(client, sessionId, targetId);
    await client.send('Page.enable', <String, dynamic>{}, sessionId);
    await client.send('Network.enable', <String, dynamic>{}, sessionId);
    await client.send('Network.setCacheDisabled', <String, dynamic>{
      'cacheDisabled': false,
    }, sessionId);
    await client.send('Runtime.enable', <String, dynamic>{}, sessionId);
    page._subscription = client.events.listen((event) {
      if (event['sessionId'] != sessionId) return;
      final method = event['method'];
      final params = event['params'];
      if (params is! Map) return;
      if (method == 'Network.requestWillBeSent') {
        final request = params['request'];
        if (request is Map && request['url'] is String) {
          final url = request['url'] as String;
          page.requests.add(url);
          final requestId = params['requestId'];
          if (requestId is String) page._urlsByRequestId[requestId] = url;
          final observed = _ObservedRequest(
            url: url,
            startedAt: (params['timestamp'] as num?)?.toDouble(),
            startedWallAt: (params['wallTime'] as num?)?.toDouble(),
          );
          page.observed.add(observed);
          if (requestId is String) {
            page._observedByRequestId[requestId] = observed;
          }
        }
      } else if (method == 'Fetch.requestPaused') {
        final request = params['request'];
        final requestId = params['requestId'];
        final url = request is Map ? request['url']?.toString() : null;
        if (requestId is String && url != null) {
          String? delayedPart;
          for (final part in page._delays.keys) {
            if (url.contains(part)) {
              delayedPart = part;
              break;
            }
          }
          if (delayedPart != null) {
            final delay = page._delays.remove(delayedPart)!;
            unawaited(
              Future<void>.delayed(delay).then(
                (_) => page._client
                    .send('Fetch.continueRequest', <String, dynamic>{
                      'requestId': requestId,
                    }, sessionId)
                    .catchError((_) => <String, dynamic>{}),
              ),
            );
          } else if (page._failNextUrlPart != null &&
              url.contains(page._failNextUrlPart!)) {
            page._failNextUrlPart = null;
            unawaited(
              page._client
                  .send('Fetch.failRequest', <String, dynamic>{
                    'requestId': requestId,
                    'errorReason': 'Failed',
                  }, sessionId)
                  .catchError((_) => <String, dynamic>{}),
            );
          } else {
            unawaited(
              page._client
                  .send('Fetch.continueRequest', <String, dynamic>{
                    'requestId': requestId,
                  }, sessionId)
                  .catchError((_) => <String, dynamic>{}),
            );
          }
        }
      } else if (method == 'Network.requestServedFromCache') {
        final requestId = params['requestId'];
        if (requestId is String) {
          final url = page._urlsByRequestId[requestId];
          if (url != null) page.servedFromCache.add(url);
        }
      } else if (method == 'Network.responseReceived') {
        final response = params['response'];
        final requestId = params['requestId'];
        if (requestId is String) {
          page._observedByRequestId[requestId]?.status =
              (response is Map ? response['status'] as num? : null)?.toInt();
        }
        if (response is Map) {
          page.responses.add(<String, Object?>{
            'url': response['url'],
            'status': response['status'],
            'headers': response['headers'],
            'fromDiskCache': response['fromDiskCache'],
            'fromMemoryCache': response['fromMemoryCache'],
          });
        }
      } else if (method == 'Network.loadingFinished') {
        final requestId = params['requestId'];
        if (requestId is String) {
          page._observedByRequestId[requestId]?.finishedAt =
              (params['timestamp'] as num?)?.toDouble();
        }
      } else if (method == 'Network.loadingFailed') {
        final requestId = params['requestId'];
        if (requestId is String) {
          final record = page._observedByRequestId[requestId];
          record
            ?..finishedAt = (params['timestamp'] as num?)?.toDouble()
            ..failure = params['errorText']?.toString();
        }
      }
    });
    return page;
  }

  Future<void> clearCache() async {
    await _client.send(
      'Network.clearBrowserCache',
      <String, dynamic>{},
      _sessionId,
    );
  }

  Future<void> clearCookies() async {
    await _client.send(
      'Network.clearBrowserCookies',
      <String, dynamic>{},
      _sessionId,
    );
  }

  Future<void> clearSiteData(String origin) async {
    await _client.send('Storage.clearDataForOrigin', <String, dynamic>{
      'origin': origin,
      'storageTypes':
          'local_storage,indexeddb,service_workers,cache_storage,cookies',
    }, _sessionId);
  }

  Future<void> setNetworkConditions({
    required bool offline,
    required int latencyMs,
    required int downloadBytesPerSecond,
    required int uploadBytesPerSecond,
  }) async {
    await _client.send('Network.emulateNetworkConditions', <String, dynamic>{
      'offline': offline,
      'latency': latencyMs,
      'downloadThroughput': downloadBytesPerSecond,
      'uploadThroughput': uploadBytesPerSecond,
    }, _sessionId);
  }

  /// Inject a browser-only test condition before the next document starts.
  Future<void> addInitScript(String source) async {
    await _client.send(
      'Page.addScriptToEvaluateOnNewDocument',
      <String, dynamic>{'source': source},
      _sessionId,
    );
  }

  Future<void> delayNextRequest(String urlPart, Duration delay) async {
    _delays[urlPart] = delay;
    await _client.send('Fetch.enable', <String, dynamic>{
      'patterns': <Object>[
        <String, Object>{'urlPattern': '*', 'requestStage': 'Request'},
      ],
    }, _sessionId);
  }

  Future<Map<String, double>?> semanticsRect(String text) async {
    final result = await evaluate('''(function () {
  var nodes = Array.from(document.querySelectorAll('flt-semantics')).filter(function (node) {
    var value = ((node.getAttribute('aria-label') || '') + ' ' + (node.textContent || '')).trim();
    var r = node.getBoundingClientRect();
    return r.width > 0 && r.height > 0 && value.indexOf(${jsonEncode(text)}) >= 0;
  });
  nodes.sort(function (a, b) { return (a.textContent || '').length - (b.textContent || '').length; });
  var node = nodes[0];
  if (!node) return JSON.stringify({found: false});
  node.scrollIntoView({block: 'center', inline: 'center'});
  var r = node.getBoundingClientRect();
  return JSON.stringify({found: true, x: r.left, y: r.top, width: r.width, height: r.height});
})()''');
    if (result['found'] != true) return null;
    return <String, double>{
      'x': (result['x'] as num).toDouble(),
      'y': (result['y'] as num).toDouble(),
      'width': (result['width'] as num).toDouble(),
      'height': (result['height'] as num).toDouble(),
    };
  }

  /// 取当前视口内文本与 [text] 完全一致的、面积最小的语义节点。
  ///
  /// 详情打开后同一姓名可能同时出现在被遮住的列表行和详情字段中；上层容器
  /// 也可能包含这段文字。只有精确匹配的最小节点能保证裁出的像素区域真的
  /// 落在目标姓名上，而不是电话、状态或空白容器。
  Future<Map<String, double>?> semanticsRectExact(String text) async {
    final result = await evaluate('''(function () {
  var expected = ${jsonEncode(text)};
  var nodes = Array.from(document.querySelectorAll('flt-semantics')).filter(function (node) {
    var aria = (node.getAttribute('aria-label') || '').trim();
    var value = (node.textContent || '').trim();
    var nested = window.getComputedStyle(node).display !== 'none' &&
      Array.from(node.children).length === 0;
    var r = node.getBoundingClientRect();
    return r.width > 0 && r.height > 0 &&
      r.top >= 0 && r.left >= 0 && r.bottom <= window.innerHeight &&
      r.right <= window.innerWidth &&
      (aria === expected || value === expected || (nested && value.indexOf(expected) >= 0));
  });
  nodes.sort(function (a, b) {
    var ra = a.getBoundingClientRect();
    var rb = b.getBoundingClientRect();
    return ra.width * ra.height - rb.width * rb.height;
  });
  var node = nodes[0];
  if (!node) return JSON.stringify({found: false});
  var r = node.getBoundingClientRect();
  return JSON.stringify({found: true, x: r.left, y: r.top, width: r.width, height: r.height});
})()''');
    if (result['found'] != true) return null;
    return <String, double>{
      'x': (result['x'] as num).toDouble(),
      'y': (result['y'] as num).toDouble(),
      'width': (result['width'] as num).toDouble(),
      'height': (result['height'] as num).toDouble(),
    };
  }

  Future<String?> captureScreenshot(Map<String, double> clip) async {
    final response = await _client.send(
      'Page.captureScreenshot',
      <String, dynamic>{
        'format': 'png',
        'clip': <String, dynamic>{
          'x': clip['x'],
          'y': clip['y'],
          'width': clip['width'],
          'height': clip['height'],
          'scale': 1,
        },
        'captureBeyondViewport': false,
      },
      _sessionId,
    );
    return (response['result'] as Map?)?['data']?.toString();
  }

  Future<String> semanticsText() async {
    final result = await evaluate('''(function () {
  var values = Array.from(document.querySelectorAll('flt-semantics')).map(function (node) {
    return ((node.getAttribute('aria-label') || '') + ' ' + (node.textContent || '')).trim();
  }).filter(function (value) { return value.length > 0; });
  return JSON.stringify({text: values.join('\\n')});
})()''');
    return result['text']?.toString() ?? '';
  }

  Future<bool> waitForSemanticText(
    String needle, {
    int timeoutMs = 20000,
  }) async {
    final stopwatch = Stopwatch()..start();
    while (stopwatch.elapsedMilliseconds < timeoutMs) {
      if ((await semanticsText()).contains(needle)) return true;
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
    return false;
  }

  /// 语义节点文本或 aria-label 是否与 [text] 完全一致。
  Future<bool> hasSemanticTextExact(String text) async {
    final result = await evaluate('''(function () {
  var expected = ${jsonEncode(text)};
  return JSON.stringify({
    found: Array.from(document.querySelectorAll('flt-semantics')).some(function (node) {
      var r = node.getBoundingClientRect();
      if (r.width <= 0 || r.height <= 0) return false;
      return (node.getAttribute('aria-label') || '').trim() === expected ||
        (node.textContent || '').trim() === expected;
    })
  });
})()''');
    return result['found'] == true;
  }

  Future<bool> waitForSemanticTextExact(
    String text, {
    int timeoutMs = 5000,
  }) async {
    final stopwatch = Stopwatch()..start();
    while (stopwatch.elapsedMilliseconds < timeoutMs) {
      if (await hasSemanticTextExact(text)) return true;
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    return false;
  }

  int requestCount(String fragment) =>
      requests.where((url) => url.contains(fragment)).length;

  Future<void> navigate(String url, {bool waitForReady = true}) async {
    final expectedPath = Uri.tryParse(url)?.path;
    await _client.send('Page.navigate', <String, dynamic>{
      'url': url,
    }, _sessionId);
    if (waitForReady) {
      // The old document can still answer `_readyProbe` for a short while after
      // Page.navigate. Wait until the committed location is the requested deep
      // link before trusting any app marker from that page.
      final stopwatch = Stopwatch()..start();
      while (stopwatch.elapsedMilliseconds < 60000 && expectedPath != null) {
        final probe = await evaluate(_readyProbe);
        if (Uri.tryParse(probe['href']?.toString() ?? '')?.path ==
            expectedPath) {
          break;
        }
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      await _waitForReady(_client, _sessionId, 60000);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    } else {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
  }

  Future<void> reload() async {
    final start = responses.length;
    await _client.send('Page.reload', <String, dynamic>{
      'ignoreCache': false,
    }, _sessionId);
    await _waitForReady(_client, _sessionId, 60000);
    await Future<void>.delayed(const Duration(milliseconds: 800));
    if (responses.length == start) {
      // keep explicit empty evidence rather than assuming a cache hit
    }
  }

  Map<String, Object?>? lastResponseFor(String url) {
    for (final response in responses.reversed) {
      if (response['url'] == url) return response;
    }
    return null;
  }

  Future<Map<String, Object?>> evaluate(String expression) =>
      _evaluate(_client, _sessionId, expression);

  Future<void> failNextRequest(String urlPart) async {
    _failNextUrlPart = urlPart;
    await _client.send('Fetch.enable', <String, dynamic>{
      'patterns': <Object>[
        <String, Object>{'urlPattern': '*', 'requestStage': 'Request'},
      ],
    }, _sessionId);
  }

  /// Flutter only builds the semantics DOM (and therefore the real form
  /// inputs) after the 1x1 accessibility placeholder is activated. Activate
  /// it with DOM click because it is intentionally outside the viewport, then
  /// let the semantics tree settle.
  Future<void> ensureSemantics() async {
    await evaluate(
      "(function(){var p=document.querySelector('flt-semantics-placeholder');if(p)p.click();return JSON.stringify({ok:true});})()",
    );
    await Future<void>.delayed(const Duration(milliseconds: 1200));
  }

  /// Focus a visible semantics text input through a real pointer event.
  ///
  /// Flutter mirrors the editing control into `<flt-text-editing-host>`; the
  /// original semantics input can also remain in the DOM. Only a visible,
  /// exact `aria-label` input is selected, and only the last match (the active
  /// editing host) is clicked.
  Future<bool> focusTextInput(String ariaLabel) async {
    final result = await evaluate('''(function () {
  var nodes = Array.from(document.querySelectorAll('input, textarea')).filter(function (el) {
    if ((el.getAttribute('aria-label') || '') !== ${jsonEncode(ariaLabel)}) return false;
    var r = el.getBoundingClientRect();
    return r.width > 0 && r.height > 0;
  });
  var node = nodes.pop();
  if (!node) return JSON.stringify({found: false});
  node.scrollIntoView({block: 'center', inline: 'center'});
  var rect = node.getBoundingClientRect();
  return JSON.stringify({
    found: true,
    x: rect.left + rect.width / 2,
    y: rect.top + rect.height / 2,
    type: node.type
  });
})()''');
    if (result['found'] != true) return false;
    await clickPoint(result);
    await Future<void>.delayed(const Duration(milliseconds: 120));
    return true;
  }

  /// Insert text through Chrome's native input pipeline after selecting the
  /// current value. JavaScript `HTMLInputElement.value` setters do not update
  /// Flutter's TextEditingController and previously left login fields empty.
  ///
  /// After input Flutter may drop the semantics `aria-label` (for example with
  /// `FloatingLabelBehavior.never`), so the post-check also accepts the active
  /// editing host when it holds exactly the committed text.
  Future<bool> insertText(String ariaLabel, String text) async {
    if (!await focusTextInput(ariaLabel)) return false;
    await evaluate(
      "(function(){if(document.activeElement&&document.activeElement.select)document.activeElement.select();return JSON.stringify({ok:true});})()",
    );
    await _client.send('Input.insertText', <String, dynamic>{
      'text': text,
    }, _sessionId);
    await Future<void>.delayed(const Duration(milliseconds: 180));
    final state = await inputState(ariaLabel);
    final inputs = (state['inputs'] as List?) ?? const <Object?>[];
    if (inputs.any(
      (item) =>
          item is Map &&
          item['active'] == true &&
          (item['valueLength'] as num?)?.toInt() == text.length,
    )) {
      return true;
    }
    final active = await activeEditingState();
    return active['editing'] == true && active['value'] == text;
  }

  Future<Map<String, Object?>> inputState(String ariaLabel) =>
      evaluate('''(function () {
  var inputs = Array.from(document.querySelectorAll('input, textarea')).filter(function (el) {
    return (el.getAttribute('aria-label') || '') === ${jsonEncode(ariaLabel)};
  });
  return JSON.stringify({
    inputs: inputs.map(function (el) {
      var r = el.getBoundingClientRect();
      return {
        type: el.type,
        active: el === document.activeElement,
        valueLength: (el.value || '').length,
        visible: r.width > 0 && r.height > 0,
        selectionStart: el.selectionStart,
        selectionEnd: el.selectionEnd
      };
    })
  });
})()''');

  /// Read the real focused editing host rather than matching a stale label.
  ///
  /// Flutter can move focus into its editing host after the semantics input is
  /// rebuilt; the host may keep the value/selection while losing the original
  /// `aria-label`. Coordinates and viewport are returned so callers can prove
  /// the field is actually visible and editable, not an offscreen mirror.
  Future<Map<String, Object?>> activeEditingState() =>
      evaluate('''(function () {
  var el = document.activeElement;
  var editing = !!el && (el.tagName === 'INPUT' || el.tagName === 'TEXTAREA');
  if (!editing) return JSON.stringify({editing: false});
  var r = el.getBoundingClientRect();
  return JSON.stringify({
    editing: true,
    type: el.type,
    label: el.getAttribute('aria-label') || '',
    value: el.value || '',
    valueLength: (el.value || '').length,
    selectionStart: el.selectionStart,
    selectionEnd: el.selectionEnd,
    x: r.left,
    y: r.top,
    width: r.width,
    height: r.height,
    inViewport: r.left >= 0 && r.top >= 0 &&
      r.right <= window.innerWidth && r.bottom <= window.innerHeight
  });
})()''');

  /// Clear the focused editing host through real keyboard events so the
  /// Flutter TextEditingController and the DOM mirror stay in sync.
  Future<bool> clearActiveEditing() async {
    final before = await activeEditingState();
    if (before['editing'] != true) return false;
    await evaluate(
      "(function(){if(document.activeElement&&document.activeElement.select)document.activeElement.select();return JSON.stringify({ok:true});})()",
    );
    for (final type in <String>['keyDown', 'keyUp']) {
      await _client.send('Input.dispatchKeyEvent', <String, dynamic>{
        'type': type,
        'key': 'Backspace',
        'code': 'Backspace',
        'windowsVirtualKeyCode': 8,
        'nativeVirtualKeyCode': 8,
      }, _sessionId);
    }
    await Future<void>.delayed(const Duration(milliseconds: 300));
    final after = await activeEditingState();
    return after['editing'] == true && after['value'] == '';
  }

  /// Fill both login inputs but do not submit. Submission is a separate real
  /// pointer click so the browser sends /api/admin/auth/login normally.
  Future<bool> fillLogin(String username, String password) async {
    await ensureSemantics();
    for (var attempt = 0; attempt < 8; attempt++) {
      final account = await insertText('账号', username);
      final secret = await insertText('密码', password);
      if (account && secret) return true;
      await Future<void>.delayed(const Duration(milliseconds: 400));
    }
    return false;
  }

  Future<bool> submitLogin() => clickSemantics('登录');

  Future<void> clickPoint(Map<String, Object?> point) async {
    final x = (point['x'] as num?)?.toDouble();
    final y = (point['y'] as num?)?.toDouble();
    if (x == null || y == null) return;
    for (final type in <String>['mousePressed', 'mouseReleased']) {
      await _client.send('Input.dispatchMouseEvent', <String, dynamic>{
        'type': type,
        'x': x,
        'y': y,
        'button': 'left',
        'buttons': 1,
        'clickCount': 1,
      }, _sessionId);
    }
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }

  /// Move the real pointer over a visible semantics node so Flutter shows its
  /// tooltip through the normal hover path.
  Future<bool> hoverSemantics(String text) async {
    final rect = await semanticsRect(text);
    if (rect == null) return false;
    await _client.send('Input.dispatchMouseEvent', <String, dynamic>{
      'type': 'mouseMoved',
      'x': rect['x']! + rect['width']! / 2,
      'y': rect['y']! + rect['height']! / 2,
      'buttons': 0,
    }, _sessionId);
    await Future<void>.delayed(const Duration(milliseconds: 900));
    return true;
  }

  Future<bool> clickSemantics(String text) async {
    await ensureSemantics();
    final expression =
        '''(function () {
  var nodes = Array.from(document.querySelectorAll('flt-semantics[role=button], button, [role=button]'));
  if (!nodes.length) {
    nodes = Array.from(document.querySelectorAll('flt-semantics'));
  }
  function score(candidate) {
    var aria = (candidate.getAttribute('aria-label') || '').trim();
    var value = (candidate.textContent || '').trim();
    if (aria === ${jsonEncode(text)}) return 3;
    var lines = value.split(/\\s*\\n\\s*/).filter(function (line) { return line.length > 0; });
    if (value === ${jsonEncode(text)} || lines.indexOf(${jsonEncode(text)}) >= 0) return 2;
    if ((aria + ' ' + value).indexOf(${jsonEncode(text)}) >= 0) return 1;
    return 0;
  }
  var best = null;
  var bestScore = 0;
  nodes.forEach(function (candidate) {
    var s = score(candidate);
    var r = candidate.getBoundingClientRect();
    if (s > bestScore && r.width > 0 && r.height > 0) {
      best = candidate;
      bestScore = s;
    }
  });
  if (!best) return JSON.stringify({found: false});
  best.scrollIntoView({block: 'center', inline: 'center'});
  var rect = best.getBoundingClientRect();
  return JSON.stringify({found: true, score: bestScore, x: rect.left + rect.width / 2, y: rect.top + rect.height / 2});
})()''';
    final result = await evaluate(expression);
    if (result['found'] != true) return false;
    await clickPoint(result);
    return true;
  }

  /// Click the smallest semantics node containing [text], including list rows
  /// that are not exposed with an explicit button role.
  Future<bool> clickAnySemantics(String text) async {
    await ensureSemantics();
    final result = await evaluate('''(function () {
  var nodes = Array.from(document.querySelectorAll('flt-semantics')).filter(function (node) {
    var value = ((node.getAttribute('aria-label') || '') + ' ' + (node.textContent || '')).trim();
    var r = node.getBoundingClientRect();
    return r.width > 0 && r.height > 0 && value.indexOf(${jsonEncode(text)}) >= 0;
  });
  nodes.sort(function (a, b) {
    return (a.textContent || '').length - (b.textContent || '').length;
  });
  var node = nodes[0];
  if (!node) return JSON.stringify({found: false});
  node.scrollIntoView({block: 'center', inline: 'center'});
  var rect = node.getBoundingClientRect();
  return JSON.stringify({found: true, x: rect.left + rect.width / 2, y: rect.top + rect.height / 2});
})()''');
    if (result['found'] != true) return false;
    await clickPoint(result);
    return true;
  }

  Future<String?> firstVisibleInputLabel() async {
    final labels = await visibleInputLabels();
    return labels.firstOrNull;
  }

  Future<List<String>> visibleInputLabels() async {
    final result = await evaluate('''(function () {
  var labels = Array.from(document.querySelectorAll('input, textarea')).filter(function (el) {
    var r = el.getBoundingClientRect();
    return r.width > 0 && r.height > 0 && el.type !== 'password';
  }).map(function (el) { return el.getAttribute('aria-label') || ''; });
  return JSON.stringify({labels: labels.filter(function (value) { return value.length > 0; })});
})()''');
    final raw = result['labels'];
    if (raw is! List) return const <String>[];
    return raw.map((item) => item.toString()).toList(growable: false);
  }

  Future<void> close() async {
    await _subscription?.cancel();
    await _client.send('Target.closeTarget', <String, dynamic>{
      'targetId': _targetId,
    });
  }
}

Future<void> main(List<String> args) async {
  if (args.contains('--help') || args.contains('-h')) {
    stdout.writeln(_usage);
    return;
  }
  final scenarioIndex = args.indexOf('--scenario-case');
  if (scenarioIndex >= 0) {
    exitCode = await _runNamedCase(args, scenarioIndex);
    return;
  }
  final options = _Options.parse(args);
  if (options == null) {
    exitCode = 2;
    return;
  }
  if (options.runs < 5) {
    stderr.writeln('--runs 至少为 5（规格要求冷、暖各至少五次）');
    exitCode = 2;
    return;
  }
  if (!File(options.chrome).existsSync()) {
    stderr.writeln('找不到浏览器可执行文件：${options.chrome}');
    exitCode = 2;
    return;
  }

  final origin = Uri.parse(options.loginUrl).origin;
  _ChromeSession session;
  CdpClient client;
  try {
    session = await _ChromeSession.launch(
      options.chrome,
      width: options.viewportWidth,
      height: options.viewportHeight,
    );
    client = await CdpClient.connect(session.browserWsUrl);
  } on Object catch (error) {
    stderr.writeln('无法启动浏览器调试会话：$error');
    exitCode = 2;
    return;
  }
  final problems = <String>[];
  final warnings = <String>[];
  final unverified = <String>[];
  final report = <String, Object?>{};
  try {
    final version = await client.send('Browser.getVersion');
    final browserVersion =
        ((version['result'] as Map?)?['product'] as String?) ?? 'unknown';

    report['conditions'] = <String, Object?>{
      'imageVersion': options.imageVersion,
      'label': options.label,
      'browser': options.chrome,
      'browserVersion': browserVersion,
      'machine': Platform.operatingSystem,
      'machineVersion': Platform.operatingSystemVersion,
      'cpuCores': Platform.numberOfProcessors,
      'viewport': '${options.viewportWidth}x${options.viewportHeight}',
      'network': options.networkDescription,
      'cpuThrottle': options.cpuThrottle,
      'cacheConditions': <String, Object?>{
        'cold': '清空浏览器缓存 + 清空站点存储 + 正常缓存策略',
        'warm': '保留缓存再次导航（同一浏览器配置）',
        'diagnostic': 'Network.setCacheDisabled(true)，仅诊断，不代表暖加载',
      },
      'runs': options.runs,
      'diagnosticRuns': options.diagnosticRuns,
      'budgetBytes': kBudgetBytes,
      'measuredAt': DateTime.now().toIso8601String(),
      'apiPrefixes': options.apiPrefixes,
      'tool': 'tool/browser_load_acceptance.dart',
      'loginPath': options.loginPath,
      'loginPreparation': options.loginScriptSource == null
          ? '未提供 --login-script：代表页面不会建立真实会话（会如实失败）'
          : '--login-script：清空存储后驱动真实登录，再测量代表页面',
      'pageMarker': options.pageMarkerExpression ?? '未提供 --page-marker',
      'rootOnlyReadinessAllowed': options.rootOnlyReadinessAllowed,
    };

    final pages = <String, Map<String, Object?>>{};
    for (final page in <_PageTarget>[
      _PageTarget('登录页', options.loginUrl),
      _PageTarget('代表页面', options.pageUrl),
    ]) {
      final result = await _measurePage(
        client: client,
        page: page,
        options: options,
        origin: origin,
        problems: problems,
        warnings: warnings,
        unverified: unverified,
      );
      pages[page.label] = result;
    }
    report['pages'] = pages;
    report['problems'] = problems;
    report['warnings'] = warnings;
    report['verdict'] = problems.isNotEmpty
        ? 'fail'
        : (unverified.isNotEmpty ? 'inconclusive' : 'pass');
    report['unverified'] = unverified;
  } finally {
    await client.close();
    await session.dispose();
  }

  final outDir = Directory(options.outDir);
  outDir.createSync(recursive: true);
  final stamp = DateTime.now()
      .toIso8601String()
      .replaceAll(':', '')
      .replaceAll('-', '')
      .split('.')
      .first;
  final jsonFile = File('${outDir.path}/browser-load-$stamp.json');
  jsonFile.writeAsStringSync(
    const JsonEncoder.withIndent('  ').convert(report),
  );
  final markdownFile = File('${outDir.path}/browser-load-$stamp.md');
  markdownFile.writeAsStringSync(_renderMarkdown(report));

  stdout.writeln('== 浏览器加载验收 ==');
  stdout.writeln(_renderConsoleSummary(report));
  stdout.writeln('JSON：${jsonFile.path}');
  stdout.writeln('Markdown：${markdownFile.path}');
  // 退出码：0 通过；1 失败；3 未验证（不得被 CI 当成通过）。
  final verdict = report['verdict'];
  if (verdict == 'fail') {
    exitCode = 1;
  } else if (verdict != 'pass') {
    stdout.writeln('结论：未验证（inconclusive）—— 不得作为预算/可用性通过。');
    exitCode = 3;
  }
}

Future<Map<String, Object?>> _measurePage({
  required CdpClient client,
  required _PageTarget page,
  required _Options options,
  required String origin,
  required List<String> problems,
  required List<String> warnings,
  required List<String> unverified,
}) async {
  final runs = <Map<String, Object?>>[];
  var measurement = 0;

  // 代表页面（非登录页）必须证明存在真实登录会话与页面自身可用的证据。
  final requiresAuthenticatedSession = !isLoginLocation(
    page.url,
    options.loginPath,
  );
  final coldProblems = <List<String>>[];
  final warmProblems = <List<String>>[];
  final diagnosticProblems = <List<String>>[];
  var coldBudgetExceeded = false;
  var warmReuseViolated = false;
  var hasPassingColdRun = false;

  Future<Map<String, Object?>> runOnce(String cacheMode) async {
    measurement++;
    final target = await client.send('Target.createTarget', <String, dynamic>{
      'url': 'about:blank',
    });
    final targetId = (target['result'] as Map?)?['targetId'] as String?;
    if (targetId == null) {
      throw StateError('无法创建浏览器标签页：$target');
    }
    final attach = await client.send('Target.attachToTarget', <String, dynamic>{
      'targetId': targetId,
      'flatten': true,
    });
    final sessionId = (attach['result'] as Map?)?['sessionId'] as String?;
    if (sessionId == null) {
      throw StateError('无法附加到浏览器标签页：$attach');
    }

    try {
      await client.send('Page.enable', <String, dynamic>{}, sessionId);
      await client.send('Network.enable', <String, dynamic>{}, sessionId);
      await client.send('Runtime.enable', <String, dynamic>{}, sessionId);
      if (options.viewportWidth > 0) {
        await client.send(
          'Emulation.setDeviceMetricsOverride',
          <String, dynamic>{
            'width': options.viewportWidth,
            'height': options.viewportHeight,
            'deviceScaleFactor': 1,
            'mobile': false,
          },
          sessionId,
        );
      }
      if (options.cpuThrottle > 1) {
        await client.send('Emulation.setCPUThrottlingRate', <String, dynamic>{
          'rate': options.cpuThrottle,
        }, sessionId);
      }
      if (options.hasNetworkThrottle) {
        await client.send('Network.emulateNetworkConditions', <String, dynamic>{
          'offline': false,
          'latency': options.latencyMs,
          'downloadThroughput': options.downloadBytesPerSecond,
          'uploadThroughput': options.uploadBytesPerSecond,
        }, sessionId);
      }

      await client.send('Network.setCacheDisabled', <String, dynamic>{
        'cacheDisabled': cacheMode == 'diagnostic',
      }, sessionId);

      // 冷加载与诊断分组：清空缓存与本站存储，并**核对**清空效果，
      // 避免"清了缓存但登录条件还在"被当成冷启动。
      int? storageEntries;
      if (cacheMode != 'warm') {
        await client.send(
          'Network.clearBrowserCache',
          <String, dynamic>{},
          sessionId,
        );
        await client.send('Storage.clearDataForOrigin', <String, dynamic>{
          'origin': origin,
          'storageTypes':
              'local_storage,indexeddb,service_workers,cache_storage',
        }, sessionId);
        storageEntries = await _localStorageItemCount(
          client,
          sessionId,
          origin,
        );
      }

      // 真实登录准备：清空之后、测量之前，用 --login-script 驱动真实登录。
      // 没有脚本时不造登录（本轮 API 暂定时代表页面会如实失败）。
      var loginPrepared = false;
      var loginPreparationFailed = false;
      if (requiresAuthenticatedSession &&
          cacheMode != 'warm' &&
          options.loginScriptSource != null) {
        await client.send('Page.navigate', <String, dynamic>{
          'url': options.loginUrl,
        }, sessionId);
        await _waitForReady(client, sessionId, options.readyTimeoutMs);
        await _evaluate(client, sessionId, options.loginScriptSource!);
        loginPrepared = await _waitUntilLeftLogin(client, sessionId, options);
        loginPreparationFailed = !loginPrepared;
      } else if (requiresAuthenticatedSession && cacheMode == 'warm') {
        // 暖加载沿用成功的冷加载建立的会话（下面按 hasPassingColdRun 判定）。
        loginPrepared = hasPassingColdRun;
      }

      final collector = _RunCollector(apiPrefixes: options.apiPrefixes);
      final subscription = client.events.listen((event) {
        if (event['sessionId'] != sessionId) {
          return;
        }
        collector.handle(event);
      });

      final stopwatch = Stopwatch()..start();
      await client.send('Page.navigate', <String, dynamic>{
        'url': page.url,
      }, sessionId);

      double? availableMs;
      Map<String, Object?> probe = const <String, Object?>{};
      while (stopwatch.elapsedMilliseconds < options.readyTimeoutMs) {
        probe = await _evaluate(client, sessionId, _readyProbe);
        final ready = probe['ready'] == true;
        final rendered = probe['view'] == true && (probe['w'] as num? ?? 0) > 0;
        if (ready && rendered) {
          availableMs = stopwatch.elapsedMilliseconds.toDouble();
          break;
        }
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }

      // 页面级就绪标记：证明该页面自身内容已渲染，而不只是根首帧。
      bool? pageMarkerPresent;
      if (options.pageMarkerExpression != null) {
        pageMarkerPresent = await _evaluateBool(
          client,
          sessionId,
          options.pageMarkerExpression!,
        );
      }

      // 统计窗口：可用后再等网络静默，确保重传/失败后重试的正文也计入。
      await collector.waitForIdle(
        timeout: const Duration(seconds: 20),
        idle: const Duration(milliseconds: 800),
      );
      await subscription.cancel();

      final staticBytes = collector.staticBytes;
      final apiBytes = collector.apiBytes;
      final documentStatus = collector.documentStatus;

      if (cacheMode == 'cold' && staticBytes > kBudgetBytes) {
        coldBudgetExceeded = true;
      }
      if (cacheMode == 'warm' && collector.repeatedStaticBodies.isNotEmpty) {
        warmReuseViolated = true;
      }

      final pageProbe = PageProbe(
        finalUrl: probe['href']?.toString(),
        appReady: probe['ready'] == true,
        rendered: probe['view'] == true && (probe['w'] as num? ?? 0) > 0,
        interactive: probe['hit'] == true,
        documentStatus: documentStatus,
        pageMarkerPresent: pageMarkerPresent,
        localStorageEntries: storageEntries,
      );
      final runProblems = evaluateRun(
        label: page.label,
        cacheMode: cacheMode,
        targetUrl: page.url,
        loginPath: options.loginPath,
        probe: pageProbe,
        requiresAuthenticatedSession: requiresAuthenticatedSession,
        loginPrepared: !requiresAuthenticatedSession || loginPrepared,
        pageMarkerRequired:
            requiresAuthenticatedSession &&
            options.pageMarkerExpression != null,
        rootOnlyReadinessAllowed: options.rootOnlyReadinessAllowed,
        hasPassingColdRun: cacheMode == 'warm' ? hasPassingColdRun : true,
      );

      if (availableMs == null) {
        runProblems.add(
          '${page.label} [$cacheMode] 在 ${options.readyTimeoutMs}ms 内未达到可用状态'
          '（标记=${probe['ready']}，渲染=${probe['view']}，尺寸=${probe['w']}x${probe['h']}）',
        );
      }
      if (loginPreparationFailed) {
        runProblems.add(
          '${page.label} [$cacheMode] 登录准备未生效：执行 --login-script 后'
          '仍停留在登录页，未建立真实会话',
        );
      }
      if (cacheMode == 'warm') {
        final reused = collector.repeatedStaticBodies;
        if (reused.isNotEmpty) {
          runProblems.add(
            '${page.label} 暖加载存在未复用正文的静态资源（应 304 或缓存命中）：'
            '${reused.take(8).join(', ')}${reused.length > 8 ? ' 等' : ''}',
          );
        }
      }
      if (cacheMode == 'cold' && runProblems.isEmpty) {
        hasPassingColdRun = true;
      }

      return <String, Object?>{
        'index': measurement,
        'cacheMode': cacheMode,
        'finalUrl': pageProbe.finalUrl,
        'loginPrepared': loginPrepared,
        'localStorageEntries': storageEntries,
        'pageMarkerPresent': pageMarkerPresent,
        'problems': runProblems,
        'staticEncodedBytes': staticBytes,
        'apiEncodedBytes': apiBytes,
        'apiRequestCount': collector.apiRequestCount,
        'apiWaitMs': collector.apiWaitMs,
        'availableMs': availableMs,
        'documentStatus': documentStatus,
        'probe': probe,
        'requests': collector.requests
            .map((record) => record.toJson())
            .toList(growable: false),
      };
    } finally {
      await client.send('Target.closeTarget', <String, dynamic>{
        'targetId': targetId,
      });
    }
  }

  for (var i = 0; i < options.runs; i++) {
    final run = await runOnce('cold');
    coldProblems.add((run['problems'] as List).cast<String>());
    runs.add(run);
  }
  for (var i = 0; i < options.runs; i++) {
    final run = await runOnce('warm');
    warmProblems.add((run['problems'] as List).cast<String>());
    runs.add(run);
  }
  for (var i = 0; i < options.diagnosticRuns; i++) {
    final run = await runOnce('diagnostic');
    diagnosticProblems.add((run['problems'] as List).cast<String>());
    runs.add(run);
  }

  // 汇总判定：代表页面必须有真实登录准备与页面级可用证据，否则如实失败。
  final decision = evaluateAcceptance(
    authenticatedPageRequested: requiresAuthenticatedSession,
    loginPreparationConfigured: options.loginScriptSource != null,
    pageMarkerConfigured: options.pageMarkerExpression != null,
    rootOnlyReadinessAllowed: options.rootOnlyReadinessAllowed,
    coldRunProblems: coldProblems,
    warmRunProblems: warmProblems,
    diagnosticRunProblems: diagnosticProblems,
    coldBudgetExceeded: coldBudgetExceeded,
    warmReuseViolated: warmReuseViolated,
  );
  problems.addAll(decision.problems);
  warnings.addAll(decision.warnings);
  if (decision.unverified.isNotEmpty) {
    warnings.addAll(decision.unverified);
    unverified.addAll(decision.unverified);
  }

  List<Map<String, Object?>> of(String mode) =>
      runs.where((run) => run['cacheMode'] == mode).toList(growable: false);
  List<double> availableOf(String mode) =>
      of(mode)
          .map((run) => run['availableMs'])
          .whereType<num>()
          .map((value) => value.toDouble())
          .toList(growable: false);
  List<int> staticOf(String mode) =>
      of(mode)
          .map((run) => run['staticEncodedBytes'])
          .whereType<num>()
          .map((value) => value.toInt())
          .toList(growable: false);

  double? median(List<double> values) {
    if (values.isEmpty) {
      return null;
    }
    final sorted = List<double>.from(values)..sort();
    final middle = sorted.length ~/ 2;
    if (sorted.length.isOdd) {
      return sorted[middle];
    }
    return (sorted[middle - 1] + sorted[middle]) / 2;
  }

  return <String, Object?>{
    'url': page.url,
    'requiresAuthenticatedSession': requiresAuthenticatedSession,
    'loginPreparationConfigured': options.loginScriptSource != null,
    'pageMarkerConfigured': options.pageMarkerExpression != null,
    'runProblems': <String>[
      ...coldProblems.expand((run) => run),
      ...warmProblems.expand((run) => run),
      ...diagnosticProblems.expand((run) => run),
    ],
    'runs': runs,
    'cold': <String, Object?>{
      'availableMedianMs': median(availableOf('cold')),
      'availableSlowestMs': availableOf('cold').isEmpty
          ? null
          : availableOf('cold').reduce((a, b) => a > b ? a : b),
      'staticMaxBytes': staticOf('cold').isEmpty
          ? null
          : staticOf('cold').reduce((a, b) => a > b ? a : b),
    },
    'warm': <String, Object?>{
      'availableMedianMs': median(availableOf('warm')),
      'availableSlowestMs': availableOf('warm').isEmpty
          ? null
          : availableOf('warm').reduce((a, b) => a > b ? a : b),
      'staticMaxBytes': staticOf('warm').isEmpty
          ? null
          : staticOf('warm').reduce((a, b) => a > b ? a : b),
    },
    'diagnostic': <String, Object?>{
      'availableMedianMs': median(availableOf('diagnostic')),
      'note': 'DevTools 禁用缓存的诊断分组，不代表暖加载失效',
    },
  };
}

const String _readyProbe = r'''
(function () {
  var el = document.querySelector('flt-glass-pane, flutter-view, flt-scene-host, flt-semantics-host');
  var rect = el ? el.getBoundingClientRect() : null;
  var w = rect ? Math.round(rect.width) : 0;
  var h = rect ? Math.round(rect.height) : 0;
  var hit = false;
  if (el && w > 0 && h > 0) {
    var t = document.elementFromPoint(Math.round(rect.left + w / 2), Math.round(rect.top + h / 2));
    hit = !!t;
  }
  return JSON.stringify({
    ready: window.__pandoraEntryReady === true,
    readyAt: window.__pandoraEntryReadyAt || null,
    href: window.location.href,
    view: !!el,
    w: w,
    h: h,
    hit: hit
  });
})()
''';

/// 读取表达式结果并按 bool 解释（页面级就绪标记用）。
Future<bool> _evaluateBool(
  CdpClient client,
  String sessionId,
  String expression,
) async {
  try {
    final response = await client.send('Runtime.evaluate', <String, dynamic>{
      'expression': expression,
      'returnByValue': true,
      'awaitPromise': true,
    }, sessionId);
    final result = response['result'];
    if (result is! Map) {
      return false;
    }
    return (result['result'] as Map?)?['value'] == true;
  } on Object {
    return false;
  }
}

/// 等待根首帧标记出现（登录准备阶段用，不计入测量）。
Future<void> _waitForReady(
  CdpClient client,
  String sessionId,
  int timeoutMs,
) async {
  final stopwatch = Stopwatch()..start();
  while (stopwatch.elapsedMilliseconds < timeoutMs) {
    final probe = await _evaluate(client, sessionId, _readyProbe);
    if (probe['ready'] == true && probe['view'] == true) {
      return;
    }
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
}

/// 登录准备是否生效：地址离开登录路由。
Future<bool> _waitUntilLeftLogin(
  CdpClient client,
  String sessionId,
  _Options options,
) async {
  final stopwatch = Stopwatch()..start();
  while (stopwatch.elapsedMilliseconds < options.readyTimeoutMs) {
    final probe = await _evaluate(client, sessionId, _readyProbe);
    final href = probe['href']?.toString();
    if (href != null && !isLoginLocation(href, options.loginPath)) {
      return true;
    }
    await Future<void>.delayed(const Duration(milliseconds: 200));
  }
  return false;
}

/// 清空本站存储后的核对：读取该源 localStorage 的条目数（读不到返回 null）。
Future<int?> _localStorageItemCount(
  CdpClient client,
  String sessionId,
  String origin,
) async {
  try {
    final response = await client.send(
      'DOMStorage.getDOMStorageItems',
      <String, dynamic>{
        'storageId': <String, dynamic>{
          'securityOrigin': origin,
          'isLocalStorage': true,
        },
      },
      sessionId,
    );
    final items = (response['result'] as Map?)?['entries'];
    if (items is List) {
      return items.length;
    }
    return null;
  } on Object {
    return null;
  }
}

Future<Map<String, Object?>> _evaluate(
  CdpClient client,
  String sessionId,
  String expression,
) async {
  try {
    final response = await client.send('Runtime.evaluate', <String, dynamic>{
      'expression': expression,
      'returnByValue': true,
      'awaitPromise': false,
    }, sessionId);
    final result = response['result'];
    if (result is! Map) {
      return const <String, Object?>{};
    }
    final value = (result['result'] as Map?)?['value'];
    if (value is! String) {
      return const <String, Object?>{};
    }
    final decoded = jsonDecode(value);
    if (decoded is Map<String, dynamic>) {
      return decoded;
    }
    return const <String, Object?>{};
  } on Object {
    return const <String, Object?>{};
  }
}

class _PageTarget {
  const _PageTarget(this.label, this.url);

  final String label;
  final String url;
}

class _RequestRecord {
  _RequestRecord({required this.requestId, required this.url});

  final String requestId;
  final String url;
  String? type;
  int? status;
  String? mimeType;
  bool fromDiskCache = false;
  bool fromServiceWorker = false;
  bool fromPrefetchCache = false;
  double? startedAt;
  double? finishedAt;
  int? encodedBytes;
  String? failure;

  bool get isStatic => !url.startsWith('data:') && !url.startsWith('blob:');

  double get durationMs => (startedAt == null || finishedAt == null)
      ? 0
      : (finishedAt! - startedAt!) * 1000;

  Map<String, Object?> toJson() => <String, Object?>{
    'url': url,
    'type': type,
    'status': status,
    'mimeType': mimeType,
    'fromDiskCache': fromDiskCache,
    'fromServiceWorker': fromServiceWorker,
    'fromPrefetchCache': fromPrefetchCache,
    'encodedBytes': encodedBytes ?? 0,
    'durationMs': durationMs,
    'failure': failure,
  };
}

class _RunCollector {
  _RunCollector({required this.apiPrefixes});

  final List<String> apiPrefixes;
  final Map<String, _RequestRecord> _byId = <String, _RequestRecord>{};
  int _inFlight = 0;
  DateTime _lastActivity = DateTime.now();

  bool _isApi(String url) {
    final path = Uri.tryParse(url)?.path ?? url;
    return apiPrefixes.any(path.startsWith);
  }

  void handle(Map<String, dynamic> event) {
    final method = event['method'] as String?;
    final params = event['params'];
    if (method == null || params is! Map) {
      return;
    }
    switch (method) {
      case 'Network.requestWillBeSent':
        {
          final requestId = params['requestId'] as String?;
          final request = params['request'];
          final url = request is Map ? request['url']?.toString() : null;
          if (requestId == null || url == null) {
            return;
          }
          _inFlight++;
          _lastActivity = DateTime.now();
          _byId[requestId] = _RequestRecord(requestId: requestId, url: url)
            ..type = params['type']?.toString()
            ..startedAt = (params['timestamp'] as num?)?.toDouble();
        }
      case 'Network.responseReceived':
        {
          final requestId = params['requestId'] as String?;
          final response = params['response'];
          if (requestId == null || response is! Map) {
            return;
          }
          final record = _byId[requestId];
          if (record == null) {
            return;
          }
          record
            ..status = (response['status'] as num?)?.toInt()
            ..mimeType = response['mimeType']?.toString()
            ..fromDiskCache = response['fromDiskCache'] == true
            ..fromServiceWorker = response['fromServiceWorker'] == true
            ..fromPrefetchCache = response['fromPrefetchCache'] == true;
          _lastActivity = DateTime.now();
        }
      case 'Network.loadingFinished':
        {
          final requestId = params['requestId'] as String?;
          if (requestId == null) {
            return;
          }
          _inFlight = _inFlight > 0 ? _inFlight - 1 : 0;
          final record = _byId[requestId];
          if (record != null) {
            record
              ..encodedBytes = (params['encodedDataLength'] as num?)?.toInt()
              ..finishedAt = (params['timestamp'] as num?)?.toDouble();
          }
          _lastActivity = DateTime.now();
        }
      case 'Network.loadingFailed':
        {
          final requestId = params['requestId'] as String?;
          if (requestId == null) {
            return;
          }
          _inFlight = _inFlight > 0 ? _inFlight - 1 : 0;
          _byId[requestId]?.failure = params['errorText']?.toString();
          _lastActivity = DateTime.now();
        }
    }
  }

  Future<void> waitForIdle({
    required Duration timeout,
    required Duration idle,
  }) async {
    final deadline = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(deadline)) {
      if (_inFlight <= 0 && DateTime.now().difference(_lastActivity) >= idle) {
        return;
      }
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
  }

  Iterable<_RequestRecord> get requests => _byId.values;

  int get staticBytes => _byId.values
      .where((record) => record.isStatic && !_isApi(record.url))
      .fold<int>(0, (sum, record) => sum + (record.encodedBytes ?? 0));

  int get apiBytes => _byId.values
      .where((record) => _isApi(record.url))
      .fold<int>(0, (sum, record) => sum + (record.encodedBytes ?? 0));

  int get apiRequestCount =>
      _byId.values.where((record) => _isApi(record.url)).length;

  double get apiWaitMs => _byId.values
      .where((record) => _isApi(record.url))
      .fold<double>(0, (sum, record) => sum + record.durationMs);

  int? get documentStatus => _byId.values
      .where((record) => record.type == 'Document')
      .map((record) => record.status)
      .whereType<int>()
      .fold<int?>(null, (previous, status) => previous ?? status);

  /// 暖加载中仍然传输了正文的静态资源（应为 304 或缓存命中）。
  List<String> get repeatedStaticBodies => _byId.values
      .where(
        (record) =>
            record.isStatic &&
            !_isApi(record.url) &&
            (record.encodedBytes ?? 0) > 0,
      )
      .map(
        (record) =>
            '${record.status ?? '-'} ${record.encodedBytes}B ${record.url}',
      )
      .toList(growable: false);
}

class CdpClient {
  CdpClient._(this._socket);

  final WebSocket _socket;
  final Map<int, Completer<Map<String, dynamic>>> _pending =
      <int, Completer<Map<String, dynamic>>>{};
  final Map<int, String> _pendingMethods = <int, String>{};
  final StreamController<Map<String, dynamic>> _events =
      StreamController<Map<String, dynamic>>.broadcast();
  int _nextId = 1;
  bool _closed = false;

  static Future<CdpClient> connect(String url) async {
    final socket = await WebSocket.connect(url);
    final client = CdpClient._(socket);
    socket.listen(
      (Object? data) {
        if (client._closed || data is! String) {
          return;
        }
        final decoded = jsonDecode(data);
        if (decoded is! Map<String, dynamic>) {
          return;
        }
        final id = decoded['id'];
        if (id is int) {
          final completer = client._pending.remove(id);
          final method = client._pendingMethods.remove(id) ?? '?';
          if (completer == null || completer.isCompleted) {
            return;
          }
          final error = decoded['error'];
          if (error != null) {
            completer.completeError(StateError('CDP 命令失败（$method）：$error'));
          } else {
            completer.complete(decoded);
          }
          return;
        }
        client._events.add(decoded);
      },
      onDone: () {
        for (final completer in client._pending.values) {
          if (!completer.isCompleted) {
            completer.completeError(StateError('CDP 连接已关闭'));
          }
        }
        client._pending.clear();
        client._pendingMethods.clear();
      },
      onError: (Object error) {
        for (final completer in client._pending.values) {
          if (!completer.isCompleted) {
            completer.completeError(error);
          }
        }
        client._pending.clear();
        client._pendingMethods.clear();
      },
    );
    return client;
  }

  Future<Map<String, dynamic>> send(
    String method, [
    Map<String, dynamic>? params,
    String? sessionId,
  ]) {
    final id = _nextId++;
    final completer = Completer<Map<String, dynamic>>();
    _pending[id] = completer;
    _pendingMethods[id] = method;
    _socket.add(
      jsonEncode(<String, dynamic>{
        'id': id,
        'method': method,
        'params': ?params,
        'sessionId': ?sessionId,
      }),
    );
    return completer.future.timeout(
      const Duration(seconds: 60),
      onTimeout: () {
        _pending.remove(id);
        _pendingMethods.remove(id);
        throw StateError('CDP 命令超时：$method');
      },
    );
  }

  Stream<Map<String, dynamic>> get events => _events.stream;

  Future<void> close() async {
    _closed = true;
    _pendingMethods.clear();
    await _socket.close();
    await _events.close();
  }
}

class _ChromeSession {
  _ChromeSession({
    required this.process,
    required this.userDataDir,
    required this.browserWsUrl,
  });

  final Process process;
  final Directory userDataDir;
  final String browserWsUrl;

  static Future<_ChromeSession> launch(
    String executable, {
    required int width,
    required int height,
  }) async {
    final userDataDir = Directory.systemTemp.createTempSync('pandora-cdp-');
    final process = await Process.start(
      executable,
      <String>[
        '--headless=new',
        '--remote-debugging-port=0',
        '--user-data-dir=${userDataDir.path}',
        '--no-first-run',
        '--no-default-browser-check',
        '--disable-extensions',
        '--disable-background-networking',
        '--disable-sync',
        '--disable-default-apps',
        '--hide-scrollbars',
        '--window-size=$width,$height',
        'about:blank',
      ],
      // detached：不占用管道，也不依赖父进程的 stdio。
      mode: ProcessStartMode.detached,
    );

    final portFile = File(
      '${userDataDir.path}${Platform.pathSeparator}DevToolsActivePort',
    );
    final deadline = DateTime.now().add(const Duration(seconds: 45));
    while (!portFile.existsSync()) {
      if (DateTime.now().isAfter(deadline)) {
        throw StateError('Chrome 未在 45 秒内写出调试端口文件');
      }
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
    List<String> lines = const <String>[];
    while (DateTime.now().isBefore(deadline)) {
      try {
        lines = portFile.readAsLinesSync();
      } on Object {
        lines = const <String>[];
      }
      if (lines.length >= 2 && lines[1].trim().isNotEmpty) {
        break;
      }
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
    if (lines.length < 2) {
      throw StateError('调试端口文件内容不完整：${portFile.path}');
    }
    final port = lines[0].trim();
    final path = lines[1].trim();
    return _ChromeSession(
      process: process,
      userDataDir: userDataDir,
      browserWsUrl: 'ws://127.0.0.1:$port$path',
    );
  }

  Future<void> dispose() async {
    try {
      Process.killPid(process.pid, ProcessSignal.sigterm);
    } on Object {
      // 进程可能已退出。
    }
    await Future<void>.delayed(const Duration(milliseconds: 500));
    try {
      if (userDataDir.existsSync()) {
        userDataDir.deleteSync(recursive: true);
      }
    } on Object {
      // 浏览器仍持有文件时保留临时目录，不影响结论。
    }
  }
}

class _Options {
  _Options({
    required this.loginUrl,
    required this.pageUrl,
    required this.chrome,
    required this.imageVersion,
    required this.outDir,
    required this.runs,
    required this.diagnosticRuns,
    required this.viewportWidth,
    required this.viewportHeight,
    required this.downloadBytesPerSecond,
    required this.uploadBytesPerSecond,
    required this.latencyMs,
    required this.hasNetworkThrottle,
    required this.cpuThrottle,
    required this.apiPrefixes,
    required this.readyTimeoutMs,
    required this.label,
    required this.loginPath,
    required this.loginScriptSource,
    required this.pageMarkerExpression,
    required this.rootOnlyReadinessAllowed,
  });

  /// 登录路由（用于识别"被守卫重定向到登录页"）。
  final String loginPath;

  /// 真实登录准备脚本内容（`--login-script` 文件）；null 表示没有真实登录机制。
  final String? loginScriptSource;

  /// 页面级就绪标记表达式（`--page-marker`）；null 表示未要求。
  final String? pageMarkerExpression;

  /// 显式允许"仅根首帧"判定：结果只能是未验证，不能算通过。
  final bool rootOnlyReadinessAllowed;

  final String loginUrl;
  final String pageUrl;
  final String chrome;
  final String imageVersion;
  final String outDir;
  final int runs;
  final int diagnosticRuns;
  final int viewportWidth;
  final int viewportHeight;
  final int downloadBytesPerSecond;
  final int uploadBytesPerSecond;
  final int latencyMs;
  final bool hasNetworkThrottle;
  final double cpuThrottle;
  final List<String> apiPrefixes;
  final int readyTimeoutMs;
  final String? label;

  String get networkDescription => hasNetworkThrottle
      ? 'download ${downloadBytesPerSecond * 8 ~/ 1000} kbps / '
            'upload ${uploadBytesPerSecond * 8 ~/ 1000} kbps / '
            'RTT ${latencyMs}ms'
      : '未限速（本机网络）';

  static _Options? parse(List<String> args) {
    String? loginUrl;
    String? pageUrl;
    String? chrome;
    String? imageVersion;
    var outDir = 'build/perf';
    var runs = 5;
    var diagnosticRuns = 1;
    var viewportWidth = 1440;
    var viewportHeight = 900;
    var downloadKbps = 0;
    var uploadKbps = 0;
    var latencyMs = 0;
    var hasNetworkThrottle = false;
    var cpuThrottle = 1.0;
    var readyTimeoutMs = 60000;
    String? label;
    var loginPath = '/login';
    String? loginScriptPath;
    String? pageMarker;
    var rootOnlyReadinessAllowed = false;
    final apiPrefixes = <String>['/api/'];

    for (var i = 0; i < args.length; i++) {
      final arg = args[i];
      String? valueOf(String name) {
        if (arg == name) {
          if (i + 1 >= args.length) {
            stderr.writeln('参数 $name 缺少取值');
            return null;
          }
          return args[++i];
        }
        if (arg.startsWith('$name=')) {
          return arg.substring(name.length + 1);
        }
        return null;
      }

      int? intOf(String name) {
        final value = valueOf(name);
        if (value == null) {
          return null;
        }
        final parsed = int.tryParse(value);
        if (parsed == null) {
          stderr.writeln('$name 需要整数，收到：$value');
        }
        return parsed;
      }

      final loginValue = valueOf('--login-url');
      if (loginValue != null) {
        loginUrl = loginValue;
        continue;
      }
      final loginPathValue = valueOf('--login-path');
      if (loginPathValue != null) {
        loginPath = loginPathValue;
        continue;
      }
      final loginScriptValue = valueOf('--login-script');
      if (loginScriptValue != null) {
        loginScriptPath = loginScriptValue;
        continue;
      }
      final pageMarkerValue = valueOf('--page-marker');
      if (pageMarkerValue != null) {
        pageMarker = pageMarkerValue;
        continue;
      }
      if (arg == '--allow-root-only-readiness') {
        rootOnlyReadinessAllowed = true;
        continue;
      }
      final pageValue = valueOf('--page-url');
      if (pageValue != null) {
        pageUrl = pageValue;
        continue;
      }
      final chromeValue = valueOf('--chrome');
      if (chromeValue != null) {
        chrome = chromeValue;
        continue;
      }
      final imageValue = valueOf('--image-version');
      if (imageValue != null) {
        imageVersion = imageValue;
        continue;
      }
      final outValue = valueOf('--out');
      if (outValue != null) {
        outDir = outValue;
        continue;
      }
      final runsValue = intOf('--runs');
      if (runsValue != null) {
        runs = runsValue;
        continue;
      }
      final diagnosticValue = intOf('--diagnostic-runs');
      if (diagnosticValue != null) {
        diagnosticRuns = diagnosticValue;
        continue;
      }
      final viewportValue = valueOf('--viewport');
      if (viewportValue != null) {
        final parts = viewportValue.toLowerCase().split('x');
        if (parts.length != 2 ||
            int.tryParse(parts[0]) == null ||
            int.tryParse(parts[1]) == null) {
          stderr.writeln('--viewport 需要形如 1440x900');
          return null;
        }
        viewportWidth = int.parse(parts[0]);
        viewportHeight = int.parse(parts[1]);
        continue;
      }
      final downValue = intOf('--down-kbps');
      if (downValue != null) {
        downloadKbps = downValue;
        hasNetworkThrottle = true;
        continue;
      }
      final upValue = intOf('--up-kbps');
      if (upValue != null) {
        uploadKbps = upValue;
        hasNetworkThrottle = true;
        continue;
      }
      final latencyValue = intOf('--latency-ms');
      if (latencyValue != null) {
        latencyMs = latencyValue;
        hasNetworkThrottle = true;
        continue;
      }
      final cpuValue = valueOf('--cpu-throttle');
      if (cpuValue != null) {
        final parsed = double.tryParse(cpuValue);
        if (parsed == null || parsed < 1) {
          stderr.writeln('--cpu-throttle 需要 ≥1 的数值');
          return null;
        }
        cpuThrottle = parsed;
        continue;
      }
      final prefixValue = valueOf('--api-prefix');
      if (prefixValue != null) {
        apiPrefixes
          ..clear()
          ..add(prefixValue);
        continue;
      }
      final timeoutValue = intOf('--ready-timeout-ms');
      if (timeoutValue != null) {
        readyTimeoutMs = timeoutValue;
        continue;
      }
      final labelValue = valueOf('--label');
      if (labelValue != null) {
        label = labelValue;
        continue;
      }
      stderr.writeln('未知参数：$arg');
      return null;
    }

    if (loginUrl == null ||
        pageUrl == null ||
        chrome == null ||
        imageVersion == null) {
      stderr.writeln(
        '缺少必填参数（--login-url / --page-url / --chrome / --image-version）',
      );
      stderr.writeln(_usage);
      return null;
    }
    if (loginScriptPath != null && !File(loginScriptPath).existsSync()) {
      stderr.writeln('--login-script 文件不存在：$loginScriptPath');
      return null;
    }
    if (uploadKbps == 0 && downloadKbps > 0) {
      final quarter = downloadKbps ~/ 4;
      uploadKbps = quarter < 1 ? 1 : quarter;
    }

    return _Options(
      loginUrl: loginUrl,
      pageUrl: pageUrl,
      chrome: chrome,
      imageVersion: imageVersion,
      outDir: outDir,
      runs: runs,
      diagnosticRuns: diagnosticRuns,
      viewportWidth: viewportWidth,
      viewportHeight: viewportHeight,
      downloadBytesPerSecond: downloadKbps * 1000 ~/ 8,
      uploadBytesPerSecond: uploadKbps * 1000 ~/ 8,
      latencyMs: latencyMs,
      hasNetworkThrottle: hasNetworkThrottle,
      cpuThrottle: cpuThrottle,
      apiPrefixes: apiPrefixes,
      readyTimeoutMs: readyTimeoutMs,
      label: label,
      loginPath: loginPath,
      loginScriptSource: _readLoginScript(loginScriptPath),
      pageMarkerExpression: pageMarker,
      rootOnlyReadinessAllowed: rootOnlyReadinessAllowed,
    );
  }

  /// 读取 `--login-script` 文件内容；文件缺失则用法错误。
  static String? _readLoginScript(String? path) {
    if (path == null) {
      return null;
    }
    final file = File(path);
    if (!file.existsSync()) {
      stderr.writeln('--login-script 文件不存在：$path');
      return null;
    }
    return file.readAsStringSync();
  }
}

String _renderConsoleSummary(Map<String, Object?> report) {
  final buffer = StringBuffer();
  final conditions = report['conditions'] as Map<String, Object?>? ?? const {};
  buffer.writeln(
    '镜像 ${conditions['imageVersion']} / 浏览器 ${conditions['browserVersion']} / '
    '${conditions['machine']} / 视口 ${conditions['viewport']} / '
    '网络 ${conditions['network']} / CPU 限速 ${conditions['cpuThrottle']}',
  );
  final pages = report['pages'] as Map<String, Object?>? ?? const {};
  for (final entry in pages.entries) {
    final page = entry.value as Map<String, Object?>;
    final cold = page['cold'] as Map<String, Object?>? ?? const {};
    final warm = page['warm'] as Map<String, Object?>? ?? const {};
    buffer.writeln(
      '· ${entry.key} ${page['url']}：'
      '冷 中位数 ${_ms(cold['availableMedianMs'])} / 最慢 ${_ms(cold['availableSlowestMs'])} / '
      '静态正文最大 ${cold['staticMaxBytes']} 字节；'
      '暖 中位数 ${_ms(warm['availableMedianMs'])}',
    );
  }
  final problems = report['problems'] as List<Object?>? ?? const <Object?>[];
  final warnings = report['warnings'] as List<Object?>? ?? const <Object?>[];
  if (problems.isEmpty && warnings.isEmpty) {
    buffer.writeln('结果：通过（代表页面已记录最终地址与页面级可用证据）');
  } else if (problems.isEmpty) {
    buffer.writeln('结果：${report['verdict']}（无失败项，但存在警告/未验证项）');
    for (final warning in warnings) {
      buffer.writeln('  ! $warning');
    }
  } else {
    buffer.writeln('结果：发现 ${problems.length} 处问题');
    for (final problem in problems) {
      buffer.writeln('  ✗ $problem');
    }
  }
  return buffer.toString();
}

String _ms(Object? value) =>
    value is num ? '${value.toStringAsFixed(0)}ms' : '不可用';

String _renderMarkdown(Map<String, Object?> report) {
  final buffer = StringBuffer();
  final conditions = report['conditions'] as Map<String, Object?>? ?? const {};
  buffer.writeln('# 浏览器加载验收报告（冷/暖缓存）');
  buffer.writeln();
  buffer.writeln('## 测量条件');
  buffer.writeln();
  buffer.writeln('| 项目 | 取值 |');
  buffer.writeln('|---|---|');
  for (final entry in conditions.entries) {
    if (entry.key == 'cacheConditions') {
      continue;
    }
    buffer.writeln('| ${entry.key} | ${entry.value} |');
  }
  final cacheConditions =
      conditions['cacheConditions'] as Map<String, Object?>? ?? const {};
  for (final entry in cacheConditions.entries) {
    buffer.writeln('| 缓存条件·${entry.key} | ${entry.value} |');
  }
  buffer.writeln();

  final pages = report['pages'] as Map<String, Object?>? ?? const {};
  for (final entry in pages.entries) {
    final page = entry.value as Map<String, Object?>;
    buffer.writeln('## ${entry.key}：${page['url']}');
    buffer.writeln();
    final cold = page['cold'] as Map<String, Object?>? ?? const {};
    final warm = page['warm'] as Map<String, Object?>? ?? const {};
    final diagnostic = page['diagnostic'] as Map<String, Object?>? ?? const {};
    buffer.writeln('| 分组 | 可用时间中位数 | 最慢 | 静态正文最大值 |');
    buffer.writeln('|---|---|---|---|');
    buffer.writeln(
      '| 冷加载 | ${_ms(cold['availableMedianMs'])} | ${_ms(cold['availableSlowestMs'])} | '
      '${cold['staticMaxBytes'] ?? '-'} 字节 |',
    );
    buffer.writeln(
      '| 暖加载 | ${_ms(warm['availableMedianMs'])} | ${_ms(warm['availableSlowestMs'])} | '
      '${warm['staticMaxBytes'] ?? '-'} 字节 |',
    );
    buffer.writeln(
      '| 禁缓存诊断 | ${_ms(diagnostic['availableMedianMs'])} | - | - |',
    );
    buffer.writeln();

    final runs = page['runs'] as List<Object?>? ?? const <Object?>[];
    buffer.writeln('### 每次运行');
    buffer.writeln();
    buffer.writeln(
      '| # | 缓存条件 | 可用时间 | 静态正文 | API 正文 | API 次数 | API 等待 | 文档状态 |',
    );
    buffer.writeln('|---|---|---|---|---|---|---|---|');
    for (final run in runs) {
      final item = run as Map<String, Object?>;
      buffer.writeln(
        '| ${item['index']} | ${item['cacheMode']} | ${_ms(item['availableMs'])} | '
        '${item['staticEncodedBytes']} | ${item['apiEncodedBytes']} | '
        '${item['apiRequestCount']} | ${(item['apiWaitMs'] as num?)?.toStringAsFixed(0) ?? '-'}ms | '
        '${item['documentStatus'] ?? '-'} |',
      );
    }
    buffer.writeln();

    final firstRun = runs.isEmpty ? null : runs.first as Map<String, Object?>;
    final requests =
        firstRun?['requests'] as List<Object?>? ?? const <Object?>[];
    buffer.writeln('### 资源清单（首次运行，含状态码与缓存来源）');
    buffer.writeln();
    buffer.writeln('| 状态 | 编码后字节 | 缓存来源 | 类型 | URL |');
    buffer.writeln('|---|---|---|---|---|');
    for (final request in requests) {
      final item = request as Map<String, Object?>;
      final source = item['fromServiceWorker'] == true
          ? 'service-worker'
          : (item['fromDiskCache'] == true ? 'disk-cache' : 'network');
      buffer.writeln(
        '| ${item['status'] ?? item['failure'] ?? '-'} | ${item['encodedBytes']} | '
        '$source | ${item['type'] ?? '-'} | ${item['url']} |',
      );
    }
    buffer.writeln();
  }

  final problems = report['problems'] as List<Object?>? ?? const <Object?>[];
  buffer.writeln('## 结论');
  buffer.writeln();
  buffer.writeln('- 判定：${report['verdict']}');
  if (problems.isEmpty) {
    buffer.writeln('- 未发现超预算或暖加载重复传输。');
  } else {
    for (final problem in problems) {
      buffer.writeln('- ✗ $problem');
    }
  }
  buffer.writeln();
  buffer.writeln(
    '> 说明：可用时间由页面首帧标记与渲染探针测得，不使用 curl TTFB/HEAD/Range；'
    'API 正文与等待单独统计，不计入静态预算。',
  );
  return buffer.toString();
}
