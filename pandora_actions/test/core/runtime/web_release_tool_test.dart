import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart' as crypto;

import 'package:flutter_test/flutter_test.dart';

import '../../../tool/check_web_release.dart';

const engineVersion =
    'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
const engineBase = 'canvaskit/$engineVersion/';
const codeBase =
    'code/bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb/';

/// `tool/check_web_release.dart` 的行为测试。
///
/// 这些用例锁定的正是父验收指出的误报类别：
/// - 惰性 gstatic 字符串不等于外部请求；
/// - 互斥引擎变体不能相加（同一浏览器只取一个变体）；
/// - 静态数字要区分上界/下界，16 MiB 门禁只在真的超预算时判 fail；
/// - gzip 变体要求只针对 ≥16 KiB 的可压缩类型，PNG 不算缺陷。
void main() {
  Directory fixture(Map<String, List<int>> files) {
    final dir = Directory.systemTemp.createTempSync('web-release-audit-');
    addTearDown(() {
      if (dir.existsSync()) {
        dir.deleteSync(recursive: true);
      }
    });
    files.forEach((rel, bytes) {
      final file = File('${dir.path}/$rel');
      file.parent.createSync(recursive: true);
      file.writeAsBytesSync(bytes);
    });
    return dir;
  }

  List<int> bytes(int size) => List<int>.filled(size, 0x41);
  List<int> text(String value) => utf8.encode(value);

  void put(Map<String, List<int>> files, String rel, int size, {int? gz}) {
    files[rel] = bytes(size);
    if (gz != null) {
      files['$rel.gz'] = bytes(gz);
    }
  }

  const defaultBuildConfig =
      '{"engineRevision":"abc","useLocalCanvasKit":true,'
      '"builds":[{"compileTarget":"dart2js","renderer":"canvaskit",'
      '"mainJsPath":"main.dart.js"},{}]}';

  /// 与真实产物同形的最小 fixture：canvaskit 三个互斥变体 + 未选用的
  /// skwasm/wimp + symbols/NOTICES 等非请求产物。
  Map<String, List<int>> webFixture({
    String buildConfig = defaultBuildConfig,
    String extraIndexHtml = '',
    int rootEngine = 40 * 1024,
    int chromiumEngine = 80 * 1024,
    int webParagraphEngine = 60 * 1024,
    String loaderConfig =
        'config: { renderer: "canvaskit", '
        'canvasKitBaseUrl: "$engineBase", entrypointBaseUrl: "$codeBase" }',
    String bootstrapExtra = '',
    bool includeFont = true,
    bool includeGzForCounted = true,
    int pngSize = 32 * 1024,
    int noticesSize = 40 * 1024,
  }) {
    final files = <String, List<int>>{};
    files['index.html'] = text(
      '<!DOCTYPE html><html><head><base href="/admins/">'
      '<script src="flutter_bootstrap.js" async></script>'
      '$extraIndexHtml</head><body></body></html>',
    );
    files['manifest.json'] = text(
      '{"name":"管理端","start_url":".","icons":'
      '[{"src":"icons/Icon-192.png","sizes":"192x192","type":"image/png"}]}',
    );
    files['flutter_bootstrap.js'] = text(
      '// 构建时已把 loader 与 buildConfig 内联展开\n'
      '_flutter.buildConfig = $buildConfig;\n'
      '// 内联 loader 里的惰性兜底字符串（useLocalCanvasKit=true 时不请求）：\n'
      '// https://www.gstatic.com/flutter-canvaskit/rev/canvaskit.js\n'
      'const pandoraDeferredParts = {};\n'
      '_flutter.loader.load({ $loaderConfig });\n'
      '$bootstrapExtra',
    );
    put(
      files,
      '${codeBase}main.dart.js',
      60 * 1024,
      gz: includeGzForCounted ? 20 * 1024 : null,
    );
    put(
      files,
      '${engineBase}canvaskit.js',
      8 * 1024,
      gz: includeGzForCounted ? 3 * 1024 : null,
    );
    put(
      files,
      '${engineBase}canvaskit.wasm',
      rootEngine,
      gz: includeGzForCounted ? rootEngine ~/ 2 : null,
    );
    put(
      files,
      '${engineBase}chromium/canvaskit.js',
      9 * 1024,
      gz: includeGzForCounted ? 3 * 1024 : null,
    );
    put(
      files,
      '${engineBase}chromium/canvaskit.wasm',
      chromiumEngine,
      gz: includeGzForCounted ? chromiumEngine ~/ 2 : null,
    );
    put(
      files,
      '${engineBase}webparagraph/canvaskit.js',
      7 * 1024,
      gz: includeGzForCounted ? 2 * 1024 : null,
    );
    put(
      files,
      '${engineBase}webparagraph/canvaskit.wasm',
      webParagraphEngine,
      gz: includeGzForCounted ? webParagraphEngine ~/ 2 : null,
    );
    // 未选用的引擎族（dart2wasm / wimp 构建才会用到）。
    put(
      files,
      '${engineBase}skwasm.js',
      20 * 1024,
      gz: includeGzForCounted ? 8 * 1024 : null,
    );
    put(
      files,
      '${engineBase}skwasm.wasm',
      200 * 1024,
      gz: includeGzForCounted ? 90 * 1024 : null,
    );
    put(
      files,
      '${engineBase}wimp.wasm',
      180 * 1024,
      gz: includeGzForCounted ? 80 * 1024 : null,
    );
    files['${engineBase}skwasm.js.symbols'] = bytes(120 * 1024);
    files['NOTICES'] = bytes(noticesSize);
    files['version.json'] = text('{"version":"1"}');
    files['icons/Icon-192.png'] = bytes(pngSize);
    if (includeFont) {
      put(
        files,
        'assets/assets/fonts/NotoSansSC-VF.ttf',
        90 * 1024,
        gz: includeGzForCounted ? 40 * 1024 : null,
      );
    }
    files['admin-web-runtime.json'] = text(
      jsonEncode({
        'schemaVersion': 1,
        'engine': {
          'version': engineVersion,
          'baseUrl': engineBase,
          'files': files.keys
              .where(
                (path) =>
                    path.startsWith(engineBase) &&
                    !path.endsWith('.gz') &&
                    !path.endsWith('.symbols'),
              )
              .map((path) => {'path': path})
              .toList(),
        },
        'code': {
          'main': {
            'path': '${codeBase}main.dart.js',
            'bytes': files['${codeBase}main.dart.js']!.length,
            'sha256': crypto.sha256
                .convert(files['${codeBase}main.dart.js']!)
                .toString(),
          },
          'parts': <String, Object?>{},
        },
        'assets': <Object?>[],
        'excluded': <Object?>[],
      }),
    );
    return files;
  }

  WebReleaseAuditResult audit(
    Map<String, List<int>> files, {
    int budgetBytes = 16 * 1024 * 1024,
    bool allowSourceMaps = false,
  }) => WebReleaseAudit.run(
    buildDir: fixture(files),
    budgetBytes: budgetBytes,
    allowSourceMaps: allowSourceMaps,
  );

  group('外部依赖只按真实请求位置判定', () {
    test('惰性 gstatic 字符串不算外部请求，useLocalCanvasKit=true 时通过', () {
      final result = audit(webFixture());

      expect(result.problems, isEmpty);
      expect(result.verdict, 'pass');
      expect(
        result.notes.any((note) => note.contains('gstatic')),
        isTrue,
        reason: '应说明惰性字符串不会被请求',
      );
      expect(
        result.notes.any((note) => note.contains('useLocalCanvasKit=true')),
        isTrue,
      );
    });

    test('构建配置未本地化引擎时判失败', () {
      final result = audit(
        webFixture(
          buildConfig:
              '{"useLocalCanvasKit":false,'
              '"builds":[{"compileTarget":"dart2js","renderer":"canvaskit",'
              '"mainJsPath":"main.dart.js"}]}',
        ),
      );

      expect(result.verdict, 'fail');
      expect(
        result.problems.any((p) => p.contains('useLocalCanvasKit')),
        isTrue,
      );
    });

    test('index.html 的资源属性指向外部地址时判失败', () {
      final result = audit(
        webFixture(
          extraIndexHtml:
              '<link rel="stylesheet" '
              'href="https://cdn.example.com/app.css">',
        ),
      );

      expect(result.verdict, 'fail');
      expect(result.problems.any((p) => p.contains('cdn.example.com')), isTrue);
    });

    test('manifest 图标指向外部地址时判失败', () {
      final files = webFixture();
      files['manifest.json'] = text(
        '{"start_url":".","icons":[{"src":"https://cdn.example.com/i.png"}]}',
      );

      final result = audit(files);

      expect(result.verdict, 'fail');
      expect(result.problems.any((p) => p.contains('manifest.json')), isTrue);
    });

    test('引导脚本把 CanvasKit 指向外部地址时判失败', () {
      final result = audit(
        webFixture(
          loaderConfig:
              'config: { renderer: "canvaskit", '
              'canvasKitBaseUrl: "https://cdn.example.com/canvaskit/" }',
        ),
      );

      expect(result.verdict, 'fail');
      expect(result.problems.any((p) => p.contains('外部地址')), isTrue);
    });
  });

  group('互斥引擎按浏览器选用计数', () {
    test('只统计被选用的 canvaskit 变体，skwasm/wimp 计入排除项', () {
      final result = audit(webFixture());

      final countedEngine = result.countedFiles
          .where((f) => f.category == AuditCategory.engine)
          .map((f) => f.rel)
          .toList();
      // 上界取最大变体 = chromium（80 KiB 的 wasm + 9 KiB 的 js）。
      expect(
        countedEngine,
        containsAll(<String>[
          '${engineBase}chromium/canvaskit.wasm',
          '${engineBase}chromium/canvaskit.js',
        ]),
      );
      expect(
        countedEngine.any((rel) => rel.contains('skwasm')),
        isFalse,
        reason: 'dart2wasm 引擎不会被本构建请求',
      );
      expect(countedEngine.any((rel) => rel.contains('wimp')), isFalse);
      expect(
        result.engine.unusedFamilies,
        containsAll(<String>['skwasm', 'wimp']),
      );

      // 三个 canvaskit 变体不能相加。
      final engineBytes = result.countedFiles
          .where((f) => f.category == AuditCategory.engine)
          .fold<int>(0, (sum, f) => sum + f.encodedBytes);
      final allVariants =
          8 * 1024 +
          3 * 1024 +
          80 * 1024 +
          40 * 1024 +
          9 * 1024 +
          3 * 1024 +
          7 * 1024 +
          2 * 1024 +
          60 * 1024 +
          30 * 1024 +
          20 * 1024 +
          8 * 1024 +
          200 * 1024 +
          90 * 1024 +
          180 * 1024 +
          80 * 1024;
      expect(engineBytes, lessThan(allVariants));
    });

    test('上界取最大变体、下界取最小变体，两个数字都给出', () {
      final result = audit(webFixture());

      expect(result.upperBoundBytes, greaterThan(result.lowerBoundBytes));
      expect(
        result.engine.upperBoundFiles.map((f) => f.rel),
        contains('${engineBase}chromium/canvaskit.wasm'),
      );
      expect(
        result.engine.lowerBoundFiles.map((f) => f.rel),
        contains('${engineBase}canvaskit.wasm'),
      );
      expect(
        result.engine.rationale.any((line) => line.contains('同一浏览器只选用一个')),
        isTrue,
      );
    });

    test('无法解析构建配置时给出警告并按上界处理', () {
      final result = audit(
        webFixture(buildConfig: 'null', loaderConfig: 'config: {}'),
      );

      expect(result.engine.unknown, isTrue);
      expect(result.warnings.any((w) => w.contains('buildConfig')), isTrue);
    });

    test('没有 renderer 固定值与构建声明时按全部引擎族取上界', () {
      final result = audit(
        webFixture(
          buildConfig: '{"useLocalCanvasKit":true,"builds":[{}]}',
          loaderConfig: 'config: {}',
        ),
      );

      expect(result.engine.unknown, isTrue);
      expect(
        result.engine.rationale.any((line) => line.contains('无法确定渲染器')),
        isTrue,
      );
      expect(result.engine.unusedFamilies, isEmpty);
    });
  });

  group('预算分级：pass / inconclusive / fail', () {
    test('上界不超预算 → pass（任何浏览器都安全）', () {
      final result = audit(webFixture(), budgetBytes: 16 * 1024 * 1024);

      expect(result.verdict, 'pass');
      expect(result.upperBoundBytes, lessThanOrEqualTo(result.budgetBytes));
    });

    test('只有上界超预算 → inconclusive，交由浏览器工具判定', () {
      final result = audit(
        webFixture(),
        budgetBytes: _upperBoundOf(webFixture()) - 1024,
      );

      expect(result.verdict, 'inconclusive');
      expect(result.problems, isEmpty);
      expect(
        result.warnings.any((w) => w.contains('browser_load_acceptance')),
        isTrue,
      );
    });

    test('连下界都超预算 → fail（任何浏览器选用组合都超）', () {
      final result = audit(webFixture(), budgetBytes: 10 * 1024);

      expect(result.verdict, 'fail');
      expect(result.problems.any((p) => p.contains('下界')), isTrue);
      expect(auditExitCode(result), 1);
    });

    test('退出码不得让未判定通过冒充预算通过', () {
      final pass = audit(webFixture(), budgetBytes: 16 * 1024 * 1024);
      expect(auditExitCode(pass), 0);

      final inconclusive = audit(
        webFixture(),
        budgetBytes: _upperBoundOf(webFixture()) - 1024,
      );
      expect(inconclusive.verdict, 'inconclusive');
      expect(
        auditExitCode(inconclusive),
        3,
        reason: 'CI 必须把未判定通过当成非零，不能与 pass 同为 0',
      );

      final fail = audit(webFixture(), budgetBytes: 1024);
      expect(auditExitCode(fail), 1);
    });
  });

  group('gzip 变体要求对齐可压缩类型', () {
    test('≥16 KiB 的 JS 缺 gzip 变体给出警告', () {
      final files = webFixture(includeGzForCounted: false);
      final result = audit(files);

      expect(
        result.warnings.any(
          (w) => w.contains('main.dart.js') && w.contains('缺少 gzip 变体'),
        ),
        isTrue,
      );
      expect(
        result.warnings.any((w) => w.contains('precompress_admin_web.py')),
        isTrue,
        reason: '警告应指向既有预压缩脚本，而不是要求再造一套',
      );
    });

    test('PNG 图标计入首屏正文，但不要求 gzip 变体', () {
      final result = audit(webFixture(includeGzForCounted: false));

      expect(
        result.warnings.any((w) => w.contains('.png')),
        isFalse,
        reason: '已压缩图片不需要再次压缩',
      );
      expect(
        result.countedFiles.any((f) => f.rel.endsWith('.png')),
        isTrue,
        reason: '小图标仍计入首屏传输，只是不参与 gzip 要求',
      );
    });

    test('symbols/NOTICES（含 assets/NOTICES）/version.json 不参与预算与压缩要求', () {
      final files = webFixture(includeGzForCounted: false);
      // 真实 Flutter Web 产物把许可清单放在 assets/NOTICES，且不在
      // AssetManifest 中；用 2 MiB 确认它不会把 1 MiB 预算撑爆。
      files['assets/NOTICES'] = bytes(2 * 1024 * 1024);
      final result = audit(files, budgetBytes: 1024 * 1024);

      final excluded = result.excludedFiles.map((f) => f.rel).toList();
      expect(
        excluded,
        containsAll(<String>[
          '${engineBase}skwasm.js.symbols',
          'NOTICES',
          'assets/NOTICES',
          'version.json',
        ]),
      );
      expect(
        result.countedFiles.any((f) => f.rel.endsWith('NOTICES')),
        isFalse,
        reason: 'assets/NOTICES 只有许可证页才会读取，不是首屏资源',
      );
      expect(
        result.warnings.any(
          (w) => w.contains('NOTICES') || w.contains('symbols'),
        ),
        isFalse,
      );
      expect(result.verdict, 'pass');
    });

    test('小于 16 KiB 的可压缩文件不要求 gzip 变体', () {
      final files = webFixture(includeGzForCounted: false);
      files['small.js'] = bytes(2 * 1024);

      final result = audit(files);

      expect(result.warnings.any((w) => w.contains('small.js')), isFalse);
    });
  });

  group('结构与 release 约束', () {
    test('共用引擎配置仍识别固定渲染器与外部引擎地址', () {
      final files = webFixture();
      files['flutter_bootstrap.js'] = text(
        '_flutter.buildConfig = $defaultBuildConfig;\n'
        'const pandoraDeferredParts = {};\n'
        'const pandoraWebConfig = {renderer: "canvaskit", '
        'canvasKitBaseUrl: "$engineBase", entrypointBaseUrl: "$codeBase"};\n'
        '_flutter.loader.load({config: pandoraWebConfig});',
      );
      expect(audit(files).engine.renderer, 'canvaskit');
      expect(audit(files).problems, isEmpty);
      files['flutter_bootstrap.js'] = text(
        '_flutter.buildConfig = $defaultBuildConfig;\n'
        'const pandoraWebConfig = {renderer: "canvaskit", '
        'canvasKitBaseUrl: "https://example.com/engine/"};\n'
        '_flutter.loader.load({config: pandoraWebConfig});',
      );
      expect(
        audit(files).problems.any((problem) => problem.contains('外部地址')),
        isTrue,
      );
    });

    test('首屏 WOFF2 计入预算，按需分片不预取但必须存在', () {
      final files = webFixture(includeFont: false);
      final prefix = 'assets/fonts/web-${'a' * 64}/';
      final primary = '${prefix}NotoSansSC.woff2';
      final lazy = '${prefix}test/v1/font.woff2';
      files[primary] = bytes(90 * 1024);
      files[lazy] = bytes(900 * 1024);
      files['web-fonts.json'] = text(
        jsonEncode({
          'fallbackBaseUrl': prefix,
          'primaryPath': primary,
          'shards': {
            'NotoSansSC.woff2': 'checksum',
            'test/v1/font.woff2': 'checksum',
          },
        }),
      );
      final result = audit(files);
      expect(result.problems, isEmpty);
      expect(result.countedFiles.map((file) => file.rel), contains(primary));
      expect(
        result.countedFiles.map((file) => file.rel),
        isNot(contains(lazy)),
      );
      expect(result.excludedFiles.map((file) => file.rel), contains(lazy));
      files.remove(lazy);
      expect(
        audit(files).problems.any((problem) => problem.contains('按需字体分片缺失')),
        isTrue,
      );
    });

    test('缺少内嵌中文字体、占位符未替换、base href 不符都判失败', () {
      final noFont = audit(webFixture(includeFont: false));
      expect(noFont.problems.any((p) => p.contains('NotoSansSC')), isTrue);

      final placeholder = webFixture();
      placeholder['index.html'] = text(
        '<html><head><base href="\$FLUTTER_BASE_HREF">'
        '<script src="flutter_bootstrap.js"></script></head></html>',
      );
      expect(audit(placeholder).problems.any((p) => p.contains('占位符')), isTrue);

      final wrongBase = webFixture();
      wrongBase['index.html'] = text(
        '<html><head><base href="/"><script src="flutter_bootstrap.js">'
        '</script></head></html>',
      );
      expect(audit(wrongBase).problems.any((p) => p.contains('不一致')), isTrue);
    });

    test('构建占位符未替换时判失败', () {
      final files = webFixture();
      files['flutter_bootstrap.js'] = text(
        '{{flutter_js}}\n{{flutter_build_config}}\n'
        '_flutter.loader.load({ config: { renderer: "canvaskit" } });',
      );

      final result = audit(files);

      expect(result.verdict, 'fail');
      expect(result.problems.any((p) => p.contains('占位符')), isTrue);
    });

    test('source map 与 deps 元数据默认判失败，可显式放行', () {
      final files = webFixture();
      files['main.dart.js.map'] = bytes(1024);
      files['main.dart.deps.json'] = bytes(512);

      expect(audit(files).verdict, 'fail');
      expect(
        audit(
          files,
          allowSourceMaps: true,
        ).problems.any((p) => p.contains('main.dart.js.map')),
        isFalse,
      );
      expect(
        audit(
          files,
          allowSourceMaps: true,
        ).problems.any((p) => p.contains('main.dart.deps.json')),
        isTrue,
      );
    });
  });
}

/// 便于在预算用例里先算出上界（只跑一次真实审计，不依赖内部实现）。
int _upperBoundOf(Map<String, List<int>> files) {
  final dir = Directory.systemTemp.createTempSync('web-release-audit-probe-');
  try {
    files.forEach((rel, bytes) {
      final file = File('${dir.path}/$rel');
      file.parent.createSync(recursive: true);
      file.writeAsBytesSync(bytes);
    });
    return WebReleaseAudit.run(buildDir: dir).upperBoundBytes;
  } finally {
    if (dir.existsSync()) {
      dir.deleteSync(recursive: true);
    }
  }
}
