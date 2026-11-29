import 'package:flutter_test/flutter_test.dart';

import '../../../tool/browser_load_acceptance.dart';

/// `tool/browser_load_acceptance.dart` 的纯判定逻辑测试。
///
/// 这些用例锁定父审查指出的风险：代表页面被守卫重定向到 `/login`
/// 仍冒充通过、只看根首帧就算页面可用、没有真实登录准备却造出"已登录"结果。
void main() {
  const loginUrl = 'https://host/admins/login';
  const pageUrl = 'https://host/admins/personnel';
  const loginPath = '/login';

  PageProbe probe({
    String? finalUrl = pageUrl,
    bool appReady = true,
    bool rendered = true,
    bool interactive = true,
    bool? pageMarkerPresent,
    int? localStorageEntries,
  }) => PageProbe(
    finalUrl: finalUrl,
    appReady: appReady,
    rendered: rendered,
    interactive: interactive,
    pageMarkerPresent: pageMarkerPresent,
    localStorageEntries: localStorageEntries,
  );

  List<String> run({
    String targetUrl = pageUrl,
    String cacheMode = 'cold',
    PageProbe? pageProbe,
    bool requiresAuthenticatedSession = true,
    bool loginPrepared = true,
    bool pageMarkerRequired = true,
    bool rootOnlyReadinessAllowed = false,
    bool hasPassingColdRun = true,
  }) => evaluateRun(
    label: '代表页面',
    cacheMode: cacheMode,
    targetUrl: targetUrl,
    loginPath: loginPath,
    probe: pageProbe ?? probe(pageMarkerPresent: true),
    requiresAuthenticatedSession: requiresAuthenticatedSession,
    loginPrepared: loginPrepared,
    pageMarkerRequired: pageMarkerRequired,
    rootOnlyReadinessAllowed: rootOnlyReadinessAllowed,
    hasPassingColdRun: hasPassingColdRun,
  );

  group('登录路由识别', () {
    test('忽略查询串与 hash，识别登录页本身、子路径与部署基础路径', () {
      expect(isLoginLocation(loginUrl, loginPath), isTrue);
      expect(
        isLoginLocation('https://host/admins/login?next=/x', loginPath),
        isTrue,
      );
      expect(
        isLoginLocation('https://host/admins/login/help', loginPath),
        isTrue,
      );
      // 部署在 /admins 基础路径下：应用内路由仍是 /login。
      expect(isLoginLocation('https://host/login', loginPath), isTrue);
      expect(isLoginLocation(pageUrl, loginPath), isFalse);
      expect(isLoginLocation('https://host/admins/logins', loginPath), isFalse);
    });

    test('地址规范化只比路径：忽略查询串与 hash，区分不同页面', () {
      expect(
        normalizeLocation('https://host/admins/personnel#top'),
        normalizeLocation('https://host/admins/personnel'),
      );
      expect(
        normalizeLocation('https://host/admins/personnel?page=2'),
        normalizeLocation('https://host/admins/personnel'),
      );
      expect(
        normalizeLocation('https://host/admins/personnel'),
        isNot(normalizeLocation('https://host/admins/system')),
      );
    });
  });

  group('单次运行判定', () {
    test('代表页面被重定向到登录页 → 失败（不能冒充已登录代表页）', () {
      final problems = run(
        pageProbe: probe(finalUrl: loginUrl, pageMarkerPresent: true),
      );

      expect(problems, isNotEmpty);
      expect(problems.any((p) => p.contains('重定向到登录页')), isTrue);
    });

    test('最终地址与目标不符（被守卫送到别处）→ 失败', () {
      final problems = run(
        pageProbe: probe(
          finalUrl: 'https://host/admins/system',
          pageMarkerPresent: true,
        ),
      );

      expect(problems.any((p) => p.contains('最终地址与目标不符')), isTrue);
    });

    test('目标本身就是登录页时不要求已登录会话', () {
      final problems = run(
        targetUrl: loginUrl,
        pageProbe: probe(finalUrl: loginUrl),
        requiresAuthenticatedSession: false,
        loginPrepared: false,
        pageMarkerRequired: false,
      );

      expect(problems, isEmpty);
    });

    test('没有真实登录准备 → 失败（不得造登录）', () {
      final problems = run(loginPrepared: false);

      expect(problems.any((p) => p.contains('没有真实登录准备机制')), isTrue);
    });

    test('缺少页面级就绪标记 → 失败（仅根首帧不代表页面可用）', () {
      final problems = run(pageProbe: probe(pageMarkerPresent: false));

      expect(problems.any((p) => p.contains('缺少页面级就绪标记')), isTrue);
    });

    test('未渲染 / 不可命中 / 根首帧未出现 → 各自失败', () {
      expect(
        run(pageProbe: probe(appReady: false, pageMarkerPresent: true))
            .any((p) => p.contains('根首帧标记未出现')),
        isTrue,
      );
      expect(
        run(pageProbe: probe(rendered: false, pageMarkerPresent: true))
            .any((p) => p.contains('视图未渲染')),
        isTrue,
      );
      expect(
        run(pageProbe: probe(interactive: false, pageMarkerPresent: true))
            .any((p) => p.contains('不可命中')),
        isTrue,
      );
    });

    test('冷加载清空存储后仍有本站条目 → 失败（登录条件可能残留）', () {
      final problems = run(
        pageProbe: probe(pageMarkerPresent: true, localStorageEntries: 3),
      );

      expect(problems.any((p) => p.contains('未真正清空本站存储')), isTrue);
    });

    test('冷加载清空存储后为 0 条 → 通过该检查', () {
      final problems = run(
        pageProbe: probe(pageMarkerPresent: true, localStorageEntries: 0),
      );

      expect(problems, isEmpty);
    });

    test('暖加载缺少成功的冷加载前置 → 失败（结果不可解释）', () {
      final problems = run(
        cacheMode: 'warm',
        hasPassingColdRun: false,
        pageProbe: probe(pageMarkerPresent: true),
      );

      expect(problems.any((p) => p.contains('暖加载缺少一次成功的冷加载')), isTrue);
    });

    test('显式仅根首帧：标记为未验证而不是通过', () {
      final problems = run(
        pageMarkerRequired: false,
        rootOnlyReadinessAllowed: true,
        pageProbe: probe(),
      );

      expect(problems, hasLength(1));
      expect(problems.single.startsWith(kUnverifiedPrefix), isTrue);
    });
  });

  group('汇总判定', () {
    AcceptanceDecision aggregate({
      bool authenticatedPageRequested = true,
      bool loginPreparationConfigured = true,
      bool pageMarkerConfigured = true,
      bool rootOnlyReadinessAllowed = false,
      List<List<String>> coldProblems = const <List<String>>[[]],
      List<List<String>> warmProblems = const <List<String>>[[]],
      List<List<String>> diagnosticProblems = const <List<String>>[[]],
      bool coldBudgetExceeded = false,
      bool warmReuseViolated = false,
    }) => evaluateAcceptance(
      authenticatedPageRequested: authenticatedPageRequested,
      loginPreparationConfigured: loginPreparationConfigured,
      pageMarkerConfigured: pageMarkerConfigured,
      rootOnlyReadinessAllowed: rootOnlyReadinessAllowed,
      coldRunProblems: coldProblems,
      warmRunProblems: warmProblems,
      diagnosticRunProblems: diagnosticProblems,
      coldBudgetExceeded: coldBudgetExceeded,
      warmReuseViolated: warmReuseViolated,
    );

    test('全部满足 → pass', () {
      final decision = aggregate();

      expect(decision.verdict, 'pass');
      expect(decision.passed, isTrue);
    });

    test('代表页面没有登录脚本 → fail（没有真实 API/凭据时如实失败）', () {
      final decision = aggregate(loginPreparationConfigured: false);

      expect(decision.verdict, 'fail');
      expect(decision.problems.any((p) => p.contains('不得造登录')), isTrue);
    });

    test('有登录脚本但没有页面标记且未显式降级 → fail', () {
      final decision = aggregate(pageMarkerConfigured: false);

      expect(decision.verdict, 'fail');
      expect(decision.problems.any((p) => p.contains('--page-marker')), isTrue);
    });

    test('显式仅根首帧 → inconclusive（不是 pass）', () {
      final decision = aggregate(
        pageMarkerConfigured: false,
        rootOnlyReadinessAllowed: true,
        coldProblems: const <List<String>>[
          <String>['[未验证] 代表页面 [cold] 显式允许仅根首帧判定'],
        ],
      );

      expect(decision.verdict, 'inconclusive');
      expect(decision.passed, isFalse);
      expect(decision.unverified, isNotEmpty);
      expect(decision.problems, isEmpty);
    });

    test('预算超限与暖加载未复用 → fail', () {
      expect(aggregate(coldBudgetExceeded: true).verdict, 'fail');
      expect(aggregate(warmReuseViolated: true).verdict, 'fail');
    });

    test('禁缓存诊断分组的异常只作警告，不改变结论', () {
      final decision = aggregate(
        diagnosticProblems: const <List<String>>[
          <String>['[诊断] 字体重新请求'],
        ],
      );

      expect(decision.verdict, 'pass');
      expect(decision.warnings, isNotEmpty);
      expect(decision.warnings.single.contains('不改变结论'), isTrue);
    });

    test('登录页本身不要求登录准备与页面标记', () {
      final decision = aggregate(
        authenticatedPageRequested: false,
        loginPreparationConfigured: false,
        pageMarkerConfigured: false,
      );

      expect(decision.verdict, 'pass');
    });
  });

  group('具名浏览器用例参数', () {
    test('开关与 usage 暴露的全部具名 case 都可识别', () {
      const expected = <String>{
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
      expect(kBrowserScenarioCases, expected);
      for (final name in expected) {
        expect(isKnownBrowserScenarioCase(name), isTrue, reason: name);
      }
      expect(isKnownBrowserScenarioCase('not-a-case'), isFalse);
    });

    test('需要真实登录的 case 不能误用无鉴权分支', () {
      for (final name in <String>[
        'preparationReusesInFlight',
        'preparationFailureAndResume',
        'workspacePreparationGate',
        'font_business_coverage',
        'adminFontBusinessCoverage',
        'deepLinkRetry',
        'warmContentCache',
      ]) {
        expect(browserScenarioRequiresRealLogin(name), isTrue, reason: name);
      }
      for (final name in <String>[
        'loginEntryResources',
        'backgroundStartsAfterReady',
        'preparationDownloadConcurrency',
        'deferredLoginResources',
        'allStaticImagesPrepared',
        'privateImageAuthorization',
        'privateAndMissingCache',
      ]) {
        expect(browserScenarioRequiresRealLogin(name), isFalse, reason: name);
      }
    });
  });
}
