{{flutter_js}}
{{flutter_build_config}}

// ─────────────────────────────────────────────────────────────
// 管理端发布产物引导脚本（web/flutter_bootstrap.js）
//
// 1. release 单入口：只加载当前页面需要的引擎、字体与资源，
//    不预取任何登录后页面的业务数据。
// 2. 只用产物内置的 CanvasKit：config.renderer 固定为 "canvaskit"，
//    即使构建配置里存在其它渲染器产物，也不会下载当前浏览器未选用的引擎。
//    引擎与字体均随产物分发，不访问任何外部域名
//    （见 standard--self-contained-build）。
// 3. 不注册 Service Worker：静态资源按服务端 no-cache + ETag 重校验分发
//    （见 standard--backend-admin-web-hosting），避免 SW 让更新与回滚
//    必须依赖用户手动清缓存。
// 4. 首帧渲染后标记 window.__pandoraEntryReady，供
//    tool/browser_load_acceptance.dart 统计「浏览器可用时间」；
//    不用 curl 的 TTFB/HEAD 冒充可用时间。
//
// flutter_js 与 flutter_build_config 两个占位符由
// `flutter build web` 在构建时替换，缺失会导致产物无法启动。
// ─────────────────────────────────────────────────────────────

const pandoraWebConfig = {
    renderer: "canvaskit",
    // 构建后替换为内容哈希目录；稳定 bootstrap 地址不变。
    canvasKitBaseUrl: "canvaskit/",
    entrypointBaseUrl: "code/",
    // 构建后由 prepare_web_fonts.py 替换为本地内容版本分片目录。
    fontFallbackBaseUrl: "assets/fonts/",
};

// Capture the browser entry path before Flutter's path URL strategy or the
// router normalizes it to the deployment base. AdminApp uses this seed so a
// refresh on /admins/goals/archive keeps the requested target.
window.__pandoraInitialLocation =
    window.location.pathname + window.location.search;

// 原始 part 文件名 -> 独立内容哈希 URL；构建后由 version 后处理填充。
const pandoraDeferredParts = {};
const pandoraDeferredInflight = new Map();
const pandoraDeferredQueue = [];
const pandoraDeferredMaxInFlight = 2;
let pandoraDeferredActive = 0;
const pandoraDeferredNonce =
  (document.currentScript && document.currentScript.nonce) || "";

function pandoraDeferredStartNext() {
  while (pandoraDeferredActive < pandoraDeferredMaxInFlight && pandoraDeferredQueue.length > 0) {
    const queued = pandoraDeferredQueue.shift();
    const entry = queued.entry;
    if (entry.started || entry.finished) {
      continue;
    }
    entry.started = true;
    pandoraDeferredActive += 1;
    const script = entry.script;
    // `priority` is the SDK's raw `dart2js:priority`/loadLibrary hint. Only
    // browser-defined HTMLScriptElement.fetchPriority values are forwarded;
    // unknown values remain recorded on the entry but are not invented into
    // a numeric fetch strategy.
    if (["high", "low", "auto"].indexOf(entry.priority) >= 0) {
      script.fetchPriority = entry.priority;
    }
    script.onload = function () {
      pandoraDeferredActive -= 1;
      entry.finished = true;
      pandoraDeferredInflight.delete(queued.key);
      entry.callbacks.forEach(function (callback) { callback.ok(); });
      pandoraDeferredStartNext();
    };
    script.onerror = function () {
      pandoraDeferredActive -= 1;
      entry.finished = true;
      pandoraDeferredInflight.delete(queued.key);
      entry.callbacks.forEach(function (callback) { callback.fail(); });
      pandoraDeferredStartNext();
    };
    script.src = queued.key;
    document.head.appendChild(script);
  }
}

// 只接受本次构建 bootstrap 映射中的同源 part；保留 SDK 的
// dart2jsRetry=1/2/3 单一重试参数，不再叠加自动重试。
// 全部依赖 part 共用最多 2 个在途 script；同 URL 只下载一次。
self.dartDeferredLibraryLoader = function (uri, success, failure, loadId, priority) {
  let url;
  try {
    url = new URL(uri, document.baseURI);
  } catch (_) {
    failure();
    return;
  }
  const name = decodeURIComponent(url.pathname.substring(url.pathname.lastIndexOf("/") + 1));
  const mapped = pandoraDeferredParts[name];
  if (!mapped || url.origin !== window.location.origin || url.hash) {
    failure();
    return;
  }
  const keys = Array.from(url.searchParams.keys());
  if (keys.length > 1 || (keys.length === 1 && keys[0] !== "dart2jsRetry")) {
    failure();
    return;
  }
  if (keys.length === 1 && ["1", "2", "3"].indexOf(url.searchParams.get("dart2jsRetry")) < 0) {
    failure();
    return;
  }
  const target = new URL(mapped, document.baseURI);
  if (keys.length === 1) {
    target.searchParams.set("dart2jsRetry", url.searchParams.get("dart2jsRetry"));
  }
  const key = target.toString();
  let entry = pandoraDeferredInflight.get(key);
  if (entry) {
    if (entry.finished) {
      // A finished entry is removed from the map below; this only guards a
      // late callback arriving in the same turn.
      failure();
      return;
    }
    entry.callbacks.push({ ok: success, fail: failure });
    if (entry.priority !== "high" && ["high", "low", "auto"].indexOf(priority) >= 0) {
      entry.priority = priority;
      if (entry.script && !entry.finished) {
        entry.script.fetchPriority = priority;
      }
    }
    return;
  }
  const script = document.createElement("script");
  script.type = "application/javascript";
  script.async = true;
  if (pandoraDeferredNonce) {
    script.nonce = pandoraDeferredNonce;
  }
  entry = { script, callbacks: [{ ok: success, fail: failure }], started: false, finished: false, priority };
  pandoraDeferredInflight.set(key, entry);
  pandoraDeferredQueue.push({ key, entry });
  pandoraDeferredStartNext();
};

_flutter.loader.load({
  config: pandoraWebConfig,
  onEntrypointLoaded: async function (engineInitializer) {
    const appRunner = await engineInitializer.initializeEngine(pandoraWebConfig);
    await appRunner.runApp();
    requestAnimationFrame(function () {
      requestAnimationFrame(function () {
        window.__pandoraEntryReady = true;
        window.__pandoraEntryReadyAt = performance.now();
      });
    });
  },
});
