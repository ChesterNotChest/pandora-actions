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
    // 构建后由 prepare_web_fonts.py 替换为本地内容版本分片目录。
    fontFallbackBaseUrl: "assets/fonts/",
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
