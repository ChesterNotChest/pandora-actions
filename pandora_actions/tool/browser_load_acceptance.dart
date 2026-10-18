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
  --login-url <URL>        未登录入口（必填）
  --page-url <URL>         已登录代表页面（必填；不允许只测空壳入口）
  --chrome <path>          Chrome/Chromium 可执行文件（必填）
  --image-version <tag>    被测镜像版本（必填，随报告归档）
  [--login-script <file>]  真实登录准备脚本（在登录页执行，驱动真实登录）。
                           代表页面（非 /login）没有它时**如实失败**，不会造登录。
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

Future<void> main(List<String> args) async {
  if (args.contains('--help') || args.contains('-h')) {
    stdout.writeln(_usage);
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
        await client.send('Network.clearBrowserCache');
        await client.send('Storage.clearDataForOrigin', <String, dynamic>{
          'origin': origin,
          'storageTypes': 'all',
        });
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
  final StreamController<Map<String, dynamic>> _events =
      StreamController<Map<String, dynamic>>.broadcast();
  int _nextId = 1;

  static Future<CdpClient> connect(String url) async {
    final socket = await WebSocket.connect(url);
    final client = CdpClient._(socket);
    socket.listen(
      (Object? data) {
        if (data is! String) {
          return;
        }
        final decoded = jsonDecode(data);
        if (decoded is! Map<String, dynamic>) {
          return;
        }
        final id = decoded['id'];
        if (id is int) {
          final completer = client._pending.remove(id);
          if (completer == null || completer.isCompleted) {
            return;
          }
          final error = decoded['error'];
          if (error != null) {
            completer.completeError(StateError('CDP 命令失败：$error'));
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
      },
      onError: (Object error) {
        for (final completer in client._pending.values) {
          if (!completer.isCompleted) {
            completer.completeError(error);
          }
        }
        client._pending.clear();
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
        throw StateError('CDP 命令超时：$method');
      },
    );
  }

  Stream<Map<String, dynamic>> get events => _events.stream;

  Future<void> close() async {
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
