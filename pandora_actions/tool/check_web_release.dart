// 管理端 release Web 产物的结构与传输预算校验（frontend--client-entrypoints）。
//
// 判定原则（父验收修正后）：
//   1. **字符串出现 ≠ 会发起请求**。外部依赖只在「真实请求位置」判定：
//      index.html / manifest.json 的资源属性、`_flutter.buildConfig` 的引擎
//      本地化开关、引导脚本的 `canvasKitBaseUrl`。内联 loader 里指向 gstatic
//      的惰性字符串在 `useLocalCanvasKit: true` 时永远不会被请求，只作说明记录。
//   2. **互斥引擎不能相加**。同一浏览器只选用一个引擎变体
//      （SDK `canvaskit_loader.js`：Chromium 内核取 `chromium/`，其它取根目录，
//      `preferWebParagraph` 未启用则不取 `webparagraph/`；`skwasm*`/`wimp*`
//      只在对应渲染器的构建里才会被选用）。工具按固定 renderer 与
//      `buildConfig.builds[].renderer` 选出「可能被选用」的族，并给出
//      **上界**（最大变体）与**下界**（最小变体）。
//   3. **16 MiB 门禁**：上界即通过 → pass；连下界都超 → fail（任何浏览器都超）；
//      只有上界超而下界不超 → inconclusive，须由
//      tool/browser_load_acceptance.dart 按浏览器实际选用资源计数判定。
//   4. gzip 变体要求只针对 **≥16 KiB 且可压缩** 的 JS/Wasm/字体/文本；
//      PNG 等已压缩图片不列为缺陷；`*.symbols`、`NOTICES*`、`version.json`、
//      未注册的 service worker 等首屏不请求的产物不参与预算与压缩要求。
//
// 运行：
//   dart run tool/check_web_release.dart --build-dir build/web \
//     --base-href /admins/ [--budget-bytes 16777216] [--json report.json] \
//     [--source-bootstrap web/flutter_bootstrap.js] [--allow-source-maps]
//
// 退出码：0 通过（pass / inconclusive）；1 违反（fail）；2 用法或目录错误。

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart' as crypto;

const int kDefaultBudgetBytes = 16 * 1024 * 1024; // 16 MiB
const String kDefaultBaseHref = '/admins/';
const String kDefaultSourceBootstrap = 'web/flutter_bootstrap.js';

/// gzip 预压缩要求的最小体积（对齐 standard--self-contained-build 的 16 KiB）。
const int kGzipVariantThresholdBytes = 16 * 1024;

/// 需要 gzip 变体的可压缩类型（JS/Wasm/字体/文本）。
/// 已压缩图片（png/jpg/webp/gif/ico）与已压缩字体容器（woff2）不在其中。
const Set<String> kCompressibleExtensions = <String>{
  '.js',
  '.mjs',
  '.wasm',
  '.ttf',
  '.otf',
  '.json',
  '.html',
  '.css',
  '.svg',
  '.txt',
  '.xml',
  '.map',
};

/// 首屏不会请求的产物：不参与预算，也不要求压缩变体。
const List<String> kNonRuntimeArtifacts = <String>[
  'NOTICES',
  'NOTICES.txt',
  // Flutter Web 把许可清单放在 assets/NOTICES。它不进入 AssetManifest，
  // 只有用户主动打开许可证页时读取，不能当成首屏静态正文。
  'assets/NOTICES',
  'assets/NOTICES.txt',
  'version.json',
  '.last_build_id',
  'admin-web-assets.json',
  'flutter.js', // 引导脚本已内联 loader；该稳定文件不被请求
  'assets/AssetManifest.bin.json', // 诊断用可读副本，不被请求
  'flutter_service_worker.js', // 本入口不注册 Service Worker
];

const String _usage = '''
用法：dart run tool/check_web_release.dart
  [--build-dir build/web]                管理端 release 产物目录
  [--base-href /admins/]                 服务端挂载路径（须与构建参数一致）
  [--budget-bytes 16777216]              首屏静态正文预算，默认 16 MiB
  [--json report.json]                   额外输出机器可读报告
  [--source-bootstrap web/flutter_bootstrap.js]
                                         读取 renderer 固定值（判定引擎族用）
  [--allow-source-maps]                  允许 main.dart.js.map（默认视为违规）
  [--help]

判定口径：编码后正文取最小可用变体（.br > .gz > 原始）。
引擎按「会被选用的族 + 变体」给出上界/下界；16 MiB 硬门禁由
tool/browser_load_acceptance.dart 按浏览器实际请求计数。
''';

enum AuditCategory { main, engine, font, icon, manifest, other, excluded }

/// 产物中的一个文件（含压缩变体信息）。
class AuditFile {
  AuditFile({
    required this.rel,
    required this.rawBytes,
    required this.category,
    this.gzipBytes,
    this.brotliBytes,
    this.exclusionReason,
  });

  final String rel;
  final int rawBytes;
  final AuditCategory category;
  final int? gzipBytes;
  final int? brotliBytes;

  /// [AuditCategory.excluded] 时的原因（不请求、不计预算）。
  final String? exclusionReason;

  /// HTTP 编码后正文：Brotli / gzip / 原始 三者最小。
  int get encodedBytes {
    final candidates = <int>[?brotliBytes, ?gzipBytes, rawBytes];
    return candidates.reduce((a, b) => a < b ? a : b);
  }

  String get extension {
    final slash = rel.lastIndexOf('/');
    final dot = rel.lastIndexOf('.');
    if (dot <= slash) {
      return '';
    }
    return rel.substring(dot).toLowerCase();
  }

  bool get hasCompressibleExtension =>
      kCompressibleExtensions.contains(extension);

  /// 是否需要 gzip 变体：≥16 KiB 且属于可压缩类型。
  bool get requiresGzipVariant =>
      hasCompressibleExtension && rawBytes >= kGzipVariantThresholdBytes;

  bool get hasGzipVariant => gzipBytes != null;
}

/// 引擎选择结果：只包含「同一浏览器可能请求」的那一部分文件。
class EngineSelection {
  EngineSelection({
    required this.renderer,
    required this.upperBoundFiles,
    required this.lowerBoundFiles,
    required this.rationale,
    required this.unusedFamilies,
    required this.unknown,
  });

  /// 生效的渲染器（来自引导脚本固定值或构建配置）；未知时为 null。
  final String? renderer;

  /// 上界：每个被选用族取**最大**变体。
  final List<AuditFile> upperBoundFiles;

  /// 下界：每个被选用族取**最小**变体。
  final List<AuditFile> lowerBoundFiles;

  final List<String> rationale;

  /// 产物里存在、但本构建不会被选用的引擎族（不计入预算）。
  final List<String> unusedFamilies;

  /// 无法从产物判断选用情况（如 buildConfig 缺失）。
  final bool unknown;
}

class WebReleaseAuditResult {
  WebReleaseAuditResult({
    required this.problems,
    required this.warnings,
    required this.notes,
    required this.countedFiles,
    required this.excludedFiles,
    required this.engine,
    required this.budgetBytes,
    required this.upperBoundBytes,
    required this.lowerBoundBytes,
  });

  final List<String> problems;
  final List<String> warnings;
  final List<String> notes;
  final List<AuditFile> countedFiles;
  final List<AuditFile> excludedFiles;
  final EngineSelection engine;
  final int budgetBytes;
  final int upperBoundBytes;
  final int lowerBoundBytes;

  /// `pass` / `fail` / `inconclusive`。
  String get verdict {
    if (problems.isNotEmpty) {
      return 'fail';
    }
    if (upperBoundBytes <= budgetBytes) {
      return 'pass';
    }
    return 'inconclusive';
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'verdict': verdict,
    'budgetBytes': budgetBytes,
    'upperBoundBytes': upperBoundBytes,
    'lowerBoundBytes': lowerBoundBytes,
    'engineRenderer': engine.renderer,
    'engineUpperBoundFiles': engine.upperBoundFiles.map((f) => f.rel).toList(),
    'engineLowerBoundFiles': engine.lowerBoundFiles.map((f) => f.rel).toList(),
    'engineRationale': engine.rationale,
    'unusedEngineFamilies': engine.unusedFamilies,
    'engineSelectionUnknown': engine.unknown,
    'problems': problems,
    'warnings': warnings,
    'notes': notes,
    'counted': countedFiles
        .map(
          (f) => <String, Object?>{
            'rel': f.rel,
            'rawBytes': f.rawBytes,
            'gzipBytes': f.gzipBytes,
            'brotliBytes': f.brotliBytes,
            'encodedBytes': f.encodedBytes,
            'category': f.category.name,
            'requiresGzipVariant': f.requiresGzipVariant,
          },
        )
        .toList(),
    'excluded': excludedFiles
        .map(
          (f) => <String, Object?>{
            'rel': f.rel,
            'rawBytes': f.rawBytes,
            'reason': f.exclusionReason,
          },
        )
        .toList(),
  };
}

/// CLI 退出码：0 通过；1 违反；3 未判定通过（inconclusive，CI 不得当成通过）；
/// 2 用法/目录错误。
int auditExitCode(WebReleaseAuditResult result) {
  switch (result.verdict) {
    case 'fail':
      return 1;
    case 'pass':
      return 0;
    default:
      return 3;
  }
}

class WebReleaseAudit {
  const WebReleaseAudit._();

  static WebReleaseAuditResult run({
    required Directory buildDir,
    String baseHref = kDefaultBaseHref,
    int budgetBytes = kDefaultBudgetBytes,
    File? sourceBootstrap,
    bool allowSourceMaps = false,
  }) {
    final problems = <String>[];
    final warnings = <String>[];
    final notes = <String>[];

    if (!buildDir.existsSync()) {
      throw ArgumentError('产物目录不存在：${buildDir.path}');
    }

    final byRel = <String, File>{};
    final base = buildDir.path.replaceAll('\\', '/');
    for (final entity in buildDir.listSync(recursive: true)) {
      if (entity is! File) {
        continue;
      }
      var rel = entity.path.replaceAll('\\', '/');
      if (rel.startsWith('$base/')) {
        rel = rel.substring(base.length + 1);
      }
      byRel[rel] = entity;
    }

    // ── 1. release 关键文件 ──────────────────────────────────────
    for (final required in <String>[
      'index.html',
      'flutter_bootstrap.js',
      'admin-web-runtime.json',
    ]) {
      if (!byRel.containsKey(required)) {
        problems.add('缺少 release 产物文件：$required');
      }
    }
    final versionedMains = byRel.keys
        .where(
          (rel) => RegExp(r'^code/[0-9a-f]{64}/main\.dart\.js$').hasMatch(rel),
        )
        .toList();
    if (versionedMains.length != 1) {
      problems.add('code/<sha>/main.dart.js 必须恰好存在一份：$versionedMains');
    }
    final sourceMaps = byRel.keys.where((rel) => rel.endsWith('.map')).toList();
    if (sourceMaps.isNotEmpty && !allowSourceMaps) {
      problems.add('发布产物包含调试符号：$sourceMaps');
    }
    final depsFiles = byRel.keys
        .where((rel) => rel.endsWith('.deps.json'))
        .toList();
    if (depsFiles.isNotEmpty) {
      problems.add('发布产物包含调试元数据：$depsFiles');
    }

    // ── 2. 外部依赖：只判「真实请求位置」 ────────────────────────
    final indexHtml = byRel['index.html'];
    if (indexHtml != null) {
      _auditIndexHtml(
        indexHtml.readAsStringSync(),
        baseHref: baseHref,
        problems: problems,
      );
    }
    final manifest = byRel['manifest.json'];
    if (manifest != null) {
      _auditManifest(manifest.readAsStringSync(), problems: problems);
    }

    // ── 3. 引擎本地化与构建配置 ─────────────────────────────────
    final bootstrapRel = byRel['flutter_bootstrap.js'];
    Map<String, Object?>? buildConfig;
    String? pinnedRenderer;
    if (bootstrapRel != null) {
      final bootstrap = bootstrapRel.readAsStringSync();
      if (bootstrap.contains('{{flutter_js}}') ||
          bootstrap.contains('{{flutter_build_config}}')) {
        problems.add('flutter_bootstrap.js 的构建占位符未被替换');
      }
      buildConfig = _extractBuildConfig(bootstrap);
      final configBlock = _extractLoaderConfig(bootstrap);
      pinnedRenderer = _stringField(configBlock, 'renderer');
      if (_boolField(configBlock, 'preferWebParagraph') == true) {
        notes.add('引导脚本启用 preferWebParagraph：浏览器会选用 webparagraph/ 变体');
      }
      final baseUrl = _stringField(configBlock, 'canvasKitBaseUrl');
      if (baseUrl != null && _isExternalUrl(baseUrl)) {
        problems.add('引导脚本把 CanvasKit 指向外部地址：$baseUrl');
      }
      if (baseUrl == null ||
          !RegExp(r'^canvaskit/[0-9a-f]{64}/$').hasMatch(baseUrl)) {
        problems.add('引导脚本缺少内容哈希 CanvasKit 目录：$baseUrl');
      } else if (!byRel.containsKey('${baseUrl}canvaskit.js') ||
          !byRel.containsKey('${baseUrl}canvaskit.wasm')) {
        problems.add('引导脚本引用的 CanvasKit 目录不完整：$baseUrl');
      }
      final entrypointBaseUrl = _stringField(configBlock, 'entrypointBaseUrl');
      if (versionedMains.length == 1) {
        final expected = versionedMains.single.substring(
          0,
          versionedMains.single.lastIndexOf('/') + 1,
        );
        if (entrypointBaseUrl != expected) {
          problems.add(
            'entrypointBaseUrl=$entrypointBaseUrl 与主程序哈希目录 $expected 不一致',
          );
        }
      }
      if (sourceBootstrap != null && sourceBootstrap.existsSync()) {
        final sourceRenderer = _stringField(
          _extractLoaderConfig(sourceBootstrap.readAsStringSync()),
          'renderer',
        );
        if (sourceRenderer != null && pinnedRenderer == sourceRenderer) {
          notes.add('renderer 固定值来自源码模板：$sourceRenderer（已在产物中生效）');
        }
      }
    }
    if (buildConfig == null) {
      warnings.add(
        '无法解析 _flutter.buildConfig：引擎选用情况未知，'
        '本报告的预算数字只能视为上界',
      );
    } else {
      final useLocal = _boolField(buildConfig, 'useLocalCanvasKit');
      if (useLocal != true) {
        problems.add(
          '构建配置未启用本地 CanvasKit（useLocalCanvasKit=$useLocal）：'
          '运行时会从 www.gstatic.com 下载渲染引擎',
        );
      } else {
        notes.add(
          'useLocalCanvasKit=true：内联 loader 中指向 gstatic 的字符串是惰性兜底，'
          '不会被请求（不作为违规）',
        );
      }
    }

    final runtimeManifest = byRel['admin-web-runtime.json'];
    if (runtimeManifest != null) {
      _auditRuntimeManifest(
        runtimeManifest.readAsStringSync(),
        byRel,
        bootstrap: bootstrapRel?.readAsStringSync() ?? '',
        problems: problems,
      );
    }

    // ── 4. 文件分类与引擎选择 ───────────────────────────────────
    final files = <AuditFile>[];
    for (final entry in byRel.entries) {
      if (entry.key.endsWith('.gz') || entry.key.endsWith('.br')) {
        continue; // 压缩变体通过原文件的 encodedBytes 计入
      }
      files.add(
        AuditFile(
          rel: entry.key,
          rawBytes: entry.value.lengthSync(),
          gzipBytes: _variantSize(entry.value.path, '.gz'),
          brotliBytes: _variantSize(entry.value.path, '.br'),
          category: _categoryOf(entry.key),
        ),
      );
    }

    final engine = _selectEngine(files, buildConfig, pinnedRenderer);
    notes.addAll(engine.rationale);
    if (engine.unusedFamilies.isNotEmpty) {
      notes.add(
        '产物中存在但本构建不会选用的引擎族（不计入预算）：'
        '${engine.unusedFamilies.join('、')}',
      );
    }

    final engineUpper = <String>{for (final f in engine.upperBoundFiles) f.rel};
    final engineLower = <String>{for (final f in engine.lowerBoundFiles) f.rel};

    final deferredFonts = <String>{};
    final fontManifestFile = File('${buildDir.path}/web-fonts.json');
    if (fontManifestFile.existsSync()) {
      try {
        final manifest = jsonDecode(fontManifestFile.readAsStringSync()) as Map;
        final prefix = manifest['fallbackBaseUrl'] as String;
        final primary = manifest['primaryPath'] as String;
        for (final url in (manifest['shards'] as Map).keys.cast<String>()) {
          final path = '$prefix$url';
          if (!byRel.containsKey(path)) {
            problems.add('按需字体分片缺失：$path');
          }
          if (path != primary) deferredFonts.add(path);
        }
      } catch (error) {
        problems.add('字体分片清单无效：$error');
      }
    }
    final counted = <AuditFile>[];
    final excluded = <AuditFile>[];
    for (final file in files) {
      if (deferredFonts.contains(file.rel)) {
        excluded.add(
          AuditFile(
            rel: file.rel,
            rawBytes: file.rawBytes,
            category: AuditCategory.excluded,
            exclusionReason: '按实际缺字请求的字体分片（完整性另由构建校验）',
          ),
        );
        continue;
      }
      if (file.category == AuditCategory.excluded) {
        excluded.add(file);
        continue;
      }
      if (file.category == AuditCategory.engine) {
        if (engineUpper.contains(file.rel) || engineLower.contains(file.rel)) {
          counted.add(file);
        } else {
          excluded.add(
            AuditFile(
              rel: file.rel,
              rawBytes: file.rawBytes,
              category: AuditCategory.excluded,
              exclusionReason: '未被选用的引擎文件（本构建不会请求）',
            ),
          );
        }
        continue;
      }
      counted.add(file);
    }

    final fixed = counted
        .where((f) => f.category != AuditCategory.engine)
        .fold<int>(0, (sum, f) => sum + f.encodedBytes);
    final upperBound =
        fixed +
        counted
            .where(
              (f) =>
                  f.category == AuditCategory.engine &&
                  engineUpper.contains(f.rel),
            )
            .fold<int>(0, (sum, f) => sum + f.encodedBytes);
    final lowerBound =
        fixed +
        counted
            .where(
              (f) =>
                  f.category == AuditCategory.engine &&
                  engineLower.contains(f.rel),
            )
            .fold<int>(0, (sum, f) => sum + f.encodedBytes);

    // ── 5. 字体与压缩变体 ───────────────────────────────────────
    final fontFiles = counted
        .where(
          (f) =>
              (f.extension == '.ttf' ||
                  f.extension == '.otf' ||
                  f.extension == '.woff2') &&
              f.rel.contains('NotoSansSC'),
        )
        .toList(growable: false);
    if (fontFiles.isEmpty) {
      problems.add('产物中找不到内嵌中文字体 NotoSansSC（离线环境将显示豆腐块）');
    }

    for (final file in counted) {
      if (file.requiresGzipVariant && !file.hasGzipVariant) {
        warnings.add(
          '≥16 KiB 的可压缩资源缺少 gzip 变体：${file.rel}'
          '（${file.rawBytes} 字节；预压缩由 scripts/precompress_admin_web.py '
          '在 build-admin-web.sh 中生成）',
        );
      }
    }
    if (excluded.any((f) => f.extension == '.png')) {
      notes.add('PNG 等已压缩图片不要求 gzip 变体（压缩不获益），也不计入首屏正文');
    }

    // ── 6. 预算判定 ─────────────────────────────────────────────
    if (upperBound <= budgetBytes) {
      notes.add('静态上界已满足预算：任何浏览器的首屏静态正文都不会超过 16 MiB 门禁');
    } else if (lowerBound > budgetBytes) {
      problems.add(
        '首屏静态正文下界 $lowerBound 字节已超过预算 $budgetBytes 字节：'
        '任何浏览器选用组合都超预算（不得只改 CI 参数，须先更新规格）',
      );
    } else {
      warnings.add(
        '静态上界 $upperBound 字节超过预算 $budgetBytes 字节，'
        '但按浏览器实际选用（下界 $lowerBound 字节）可能通过：'
        '必须用 tool/browser_load_acceptance.dart 对最终镜像计数判定，'
        '本工具不下结论',
      );
    }

    return WebReleaseAuditResult(
      problems: problems,
      warnings: warnings,
      notes: notes,
      countedFiles: counted,
      excludedFiles: excluded,
      engine: engine,
      budgetBytes: budgetBytes,
      upperBoundBytes: upperBound,
      lowerBoundBytes: lowerBound,
    );
  }

  static int? _variantSize(String path, String suffix) {
    final file = File('$path$suffix');
    return file.existsSync() ? file.lengthSync() : null;
  }
}

// ── 运行时清单闭合检查 ─────────────────────────────────────────

Map<String, String>? _extractDeferredParts(String bootstrap) {
  final match = RegExp(
    r'const\s+pandoraDeferredParts\s*=\s*(\{.*?\});',
    dotAll: true,
  ).firstMatch(bootstrap);
  if (match == null) {
    return null;
  }
  try {
    final decoded = jsonDecode(match.group(1)!);
    if (decoded is! Map) {
      return null;
    }
    final result = <String, String>{};
    for (final entry in decoded.entries) {
      if (entry.key is! String || entry.value is! String) {
        return null;
      }
      result[entry.key as String] = entry.value as String;
    }
    return result;
  } on FormatException {
    return null;
  }
}

void _auditRuntimeManifest(
  String source,
  Map<String, File> byRel, {
  required String bootstrap,
  required List<String> problems,
}) {
  Object? decoded;
  try {
    decoded = jsonDecode(source);
  } on FormatException {
    problems.add('admin-web-runtime.json 不是合法 JSON');
    return;
  }
  if (decoded is! Map) {
    problems.add('admin-web-runtime.json 顶层不是对象');
    return;
  }
  if (decoded['schemaVersion'] != 1) {
    problems.add('admin-web-runtime.json schemaVersion 必须为 1');
  }
  final engine = decoded['engine'];
  final code = decoded['code'];
  final assets = decoded['assets'];
  final excluded = decoded['excluded'];
  if (engine is! Map || code is! Map || assets is! List || excluded is! List) {
    problems.add('admin-web-runtime.json 缺少 engine/code/assets/excluded');
    return;
  }
  final version = engine['version'];
  final baseUrl = engine['baseUrl'];
  if (version is! String ||
      !RegExp(r'^[0-9a-f]{64}$').hasMatch(version) ||
      baseUrl != 'canvaskit/$version/') {
    problems.add('admin-web-runtime.json 引擎版本目录不合法');
  }
  final engineFiles = engine['files'];
  if (engineFiles is! List || engineFiles.isEmpty) {
    problems.add('admin-web-runtime.json 缺少引擎文件');
  } else {
    for (final entry in engineFiles) {
      if (entry is! Map || entry['path'] is! String) {
        problems.add('admin-web-runtime.json 引擎文件条目无效');
        continue;
      }
      final rel = entry['path'] as String;
      if (!byRel.containsKey(rel)) {
        problems.add('admin-web-runtime.json 引擎文件缺失：$rel');
      }
    }
  }
  final main = code['main'];
  if (main is! Map || main['path'] is! String) {
    problems.add('admin-web-runtime.json 缺少 code.main');
  } else {
    _auditManifestRecord(main, byRel, problems, 'code.main');
  }
  final parts = code['parts'];
  if (parts is! Map) {
    problems.add('admin-web-runtime.json 缺少 code.parts');
  } else {
    for (final entry in parts.entries) {
      if (entry.value is! Map) {
        problems.add('admin-web-runtime.json code.parts 条目无效：${entry.key}');
        continue;
      }
      _auditManifestRecord(
        entry.value as Map,
        byRel,
        problems,
        'code.parts.${entry.key}',
      );
    }
  }
  final mapping = _extractDeferredParts(bootstrap);
  if (mapping == null) {
    problems.add('flutter_bootstrap.js 缺少 pandoraDeferredParts 映射');
  } else {
    final expected = <String, String>{};
    if (parts is Map) {
      for (final entry in parts.entries) {
        if (entry.value is Map && entry.value['path'] is String) {
          expected[entry.key as String] = entry.value['path'] as String;
        }
      }
    }
    if (mapping.length != expected.length ||
        expected.entries.any((entry) => mapping[entry.key] != entry.value)) {
      problems.add('pandoraDeferredParts 与 runtime manifest code.parts 不一致');
    }
  }
  final listed = <String>{};
  for (final entry in assets) {
    if (entry is! Map || entry['path'] is! String) {
      problems.add('admin-web-runtime.json 资源条目无效');
      continue;
    }
    final rel = entry['path'] as String;
    if (!listed.add(rel)) {
      problems.add('admin-web-runtime.json 资源重复：$rel');
    }
    if (rel.endsWith('.gz') ||
        rel.endsWith('.br') ||
        rel.endsWith('.symbols') ||
        rel.endsWith('.map')) {
      problems.add('admin-web-runtime.json 包含诊断/压缩资源：$rel');
    }
    _auditManifestRecord(entry, byRel, problems, 'asset $rel');
  }
  for (final entry in excluded) {
    if (entry is Map &&
        entry['path'] is String &&
        listed.contains(entry['path'])) {
      problems.add('admin-web-runtime.json 同时列入运行时与排除：${entry['path']}');
    }
  }
}

void _auditManifestRecord(
  Map entry,
  Map<String, File> byRel,
  List<String> problems,
  String label,
) {
  final rel = entry['path'];
  final checksum = entry['sha256'];
  final bytes = entry['bytes'];
  if (rel is! String || checksum is! String || bytes is! int) {
    problems.add('$label 条目缺少 path/sha256/bytes');
    return;
  }
  final file = byRel[rel];
  if (file == null) {
    problems.add('$label 文件缺失：$rel');
    return;
  }
  final data = file.readAsBytesSync();
  if (data.length != bytes) {
    problems.add('$label 字节数不符：$rel');
  }
  if (crypto.sha256.convert(data).toString() != checksum) {
    problems.add('$label SHA-256 不符：$rel');
  }
}

// ── 外部依赖检查（只判真实请求位置）────────────────────────────

void _auditIndexHtml(
  String html, {
  required String baseHref,
  required List<String> problems,
}) {
  if (html.contains(r'$FLUTTER_BASE_HREF')) {
    problems.add('index.html 的 base href 占位符未被替换：缺少 --base-href');
  }
  final base = RegExp(
    '<base\\s+href="([^"]*)"',
    caseSensitive: false,
  ).firstMatch(html);
  if (base == null) {
    problems.add('index.html 缺少 <base href>');
  } else if (base.group(1) != baseHref) {
    problems.add(
      'index.html 的 base href 为 "${base.group(1)}"，'
      '与服务端挂载路径 "$baseHref" 不一致',
    );
  }

  // 只有这些属性会真的发起请求。
  final attribute = RegExp(
    '(?:src|href)\\s*=\\s*["\']([^"\']+)["\']',
    caseSensitive: false,
  );
  for (final match in attribute.allMatches(html)) {
    final value = match.group(1)!;
    if (_isExternalUrl(value)) {
      problems.add('index.html 的资源引用指向外部地址：$value');
    }
  }
}

void _auditManifest(String source, {required List<String> problems}) {
  Object? decoded;
  try {
    decoded = jsonDecode(source);
  } on FormatException {
    problems.add('manifest.json 不是合法 JSON');
    return;
  }
  if (decoded is! Map) {
    problems.add('manifest.json 顶层不是对象');
    return;
  }
  final urls = <String>[];
  for (final key in <String>['start_url', 'scope']) {
    final value = decoded[key];
    if (value is String) {
      urls.add(value);
    }
  }
  final icons = decoded['icons'];
  if (icons is List) {
    for (final icon in icons) {
      if (icon is Map && icon['src'] is String) {
        urls.add(icon['src'] as String);
      }
    }
  }
  for (final url in urls) {
    if (_isExternalUrl(url)) {
      problems.add('manifest.json 引用外部地址：$url');
    }
  }
}

bool _isExternalUrl(String value) {
  final trimmed = value.trim().toLowerCase();
  return trimmed.startsWith('http://') ||
      trimmed.startsWith('https://') ||
      trimmed.startsWith('//');
}

Map<String, Object?>? _extractBuildConfig(String bootstrap) {
  final match = RegExp(
    r'_flutter\.buildConfig\s*=\s*(\{.*?\})\s*;',
    dotAll: true,
  ).firstMatch(bootstrap);
  if (match == null) {
    return null;
  }
  try {
    final decoded = jsonDecode(match.group(1)!);
    return decoded is Map<String, Object?> ? decoded : null;
  } on FormatException {
    return null;
  }
}

/// 读取引导配置字面量或 loader/engine 共用的 pandoraWebConfig 常量。
Map<String, Object?>? _extractLoaderConfig(String bootstrap) {
  final match = RegExp(
    r'config\s*:\s*\{([^{}]*)\}',
    dotAll: true,
  ).firstMatch(bootstrap);
  final shared = RegExp(r'config\s*:\s*pandoraWebConfig\b').hasMatch(bootstrap)
      ? RegExp(
          r'const\s+pandoraWebConfig\s*=\s*\{([^{}]*)\}',
          dotAll: true,
        ).firstMatch(bootstrap)
      : null;
  final body = shared?.group(1) ?? match?.group(1);
  if (body == null) {
    return null;
  }
  final result = <String, Object?>{};
  for (final field in RegExp(
    '([A-Za-z_][A-Za-z0-9_]*)\\s*:\\s*("[^"]*"|\'[^\']*\'|true|false)',
  ).allMatches(body)) {
    final raw = field.group(2)!;
    if (raw == 'true' || raw == 'false') {
      result[field.group(1)!] = raw == 'true';
    } else {
      result[field.group(1)!] = raw.substring(1, raw.length - 1);
    }
  }
  return result;
}

String? _stringField(Map<String, Object?>? map, String key) {
  final value = map?[key];
  return value is String && value.isNotEmpty ? value : null;
}

bool? _boolField(Map<String, Object?>? map, String key) {
  final value = map?[key];
  return value is bool ? value : null;
}

AuditCategory _categoryOf(String rel) {
  if (kNonRuntimeArtifacts.contains(rel) ||
      rel.endsWith('.symbols') ||
      rel.endsWith('.map')) {
    return AuditCategory.excluded;
  }
  if (rel.startsWith('canvaskit/') ||
      rel.startsWith('skwasm/') ||
      rel.startsWith('wimp/')) {
    return AuditCategory.engine;
  }
  if (rel.startsWith('code/')) {
    return AuditCategory.main;
  }
  if (rel.endsWith('.ttf') || rel.endsWith('.otf') || rel.endsWith('.woff2')) {
    return AuditCategory.font;
  }
  if (rel == 'main.dart.js' ||
      rel == 'index.html' ||
      rel == 'flutter_bootstrap.js' ||
      rel == 'flutter.js') {
    return AuditCategory.main;
  }
  if (rel.endsWith('.png') ||
      rel.endsWith('.ico') ||
      rel.endsWith('.jpg') ||
      rel.endsWith('.webp') ||
      rel.endsWith('.svg')) {
    return AuditCategory.icon;
  }
  return AuditCategory.other;
}

// ── 引擎选择（对照 SDK canvaskit_loader.js / loader.js）──────────

EngineSelection _selectEngine(
  List<AuditFile> files,
  Map<String, Object?>? buildConfig,
  String? pinnedRenderer,
) {
  final engineFiles = files
      .where((f) => f.category == AuditCategory.engine)
      .toList(growable: false);
  if (engineFiles.isEmpty) {
    return EngineSelection(
      renderer: pinnedRenderer,
      upperBoundFiles: const <AuditFile>[],
      lowerBoundFiles: const <AuditFile>[],
      rationale: const <String>['产物中没有引擎文件'],
      unusedFamilies: const <String>[],
      unknown: false,
    );
  }

  final availableFamilies = <String>{
    for (final file in engineFiles) _familyOf(file.rel),
  };
  final renderers = <String>{};
  final builds = buildConfig?['builds'];
  if (builds is List) {
    for (final build in builds) {
      if (build is Map && build['renderer'] is String) {
        final renderer = build['renderer'] as String;
        if (renderer.isNotEmpty) {
          renderers.add(renderer);
        }
      }
    }
  }

  final rationale = <String>[
    '同一浏览器只选用一个引擎变体：SDK canvaskit_loader.js 在 Chromium 内核'
        '（有 ImageDecoder 与断行迭代器）下取 chromium/，其它浏览器取根目录；'
        'preferWebParagraph 未启用时不取 webparagraph/。',
  ];

  var unknown = false;
  Set<String> selectedFamilies;
  if (pinnedRenderer != null) {
    selectedFamilies = <String>{
      if (availableFamilies.contains(pinnedRenderer)) pinnedRenderer,
    };
    rationale.add('引导脚本固定 renderer=$pinnedRenderer，其它引擎族不会被选用');
  } else if (renderers.isNotEmpty) {
    selectedFamilies = renderers.intersection(availableFamilies);
    rationale.add(
      '构建配置声明的渲染器：${renderers.join('、')}'
      '（按产物中存在者取 ${selectedFamilies.join('、')}）',
    );
  } else {
    unknown = true;
    selectedFamilies = availableFamilies;
    rationale.add('无法确定渲染器（无固定值与构建配置）：按全部引擎族给出上界');
  }
  if (selectedFamilies.isEmpty) {
    unknown = true;
    selectedFamilies = availableFamilies;
    rationale.add('固定/声明的渲染器在产物中找不到对应文件：退回全部引擎族上界');
  }

  final upper = <AuditFile>[];
  final lower = <AuditFile>[];
  final unused = <String>[];
  for (final family in availableFamilies) {
    if (!selectedFamilies.contains(family)) {
      unused.add(family);
      continue;
    }
    final groups = <String, List<AuditFile>>{};
    for (final file in engineFiles) {
      if (_familyOf(file.rel) != family) {
        continue;
      }
      groups
          .putIfAbsent(_variantOf(file.rel, family), () => <AuditFile>[])
          .add(file);
    }
    if (groups.isEmpty) {
      continue;
    }
    final totals = groups.map(
      (variant, group) => MapEntry(
        variant,
        group.fold<int>(0, (sum, f) => sum + f.encodedBytes),
      ),
    );
    final largest = totals.entries.reduce((a, b) => a.value >= b.value ? a : b);
    final smallest = totals.entries.reduce(
      (a, b) => a.value <= b.value ? a : b,
    );
    upper.addAll(groups[largest.key]!);
    lower.addAll(groups[smallest.key]!);
    rationale.add(
      '$family：变体 ${totals.keys.map((v) => v.isEmpty ? '（根目录）' : v).join('、')}；'
      '上界取 ${largest.key.isEmpty ? '根目录' : largest.key}（${largest.value} 字节），'
      '下界取 ${smallest.key.isEmpty ? '根目录' : smallest.key}（${smallest.value} 字节）',
    );
  }

  return EngineSelection(
    renderer: pinnedRenderer ?? (renderers.isEmpty ? null : renderers.first),
    upperBoundFiles: upper,
    lowerBoundFiles: lower,
    rationale: rationale,
    unusedFamilies: unused.toList()..sort(),
    unknown: unknown,
  );
}

String _familyOf(String rel) {
  rel = rel.replaceFirst(RegExp(r'^canvaskit/[0-9a-f]{64}/'), 'canvaskit/');
  if (rel.startsWith('canvaskit/skwasm') || rel.startsWith('skwasm/')) {
    return 'skwasm';
  }
  if (rel.startsWith('canvaskit/wimp') || rel.startsWith('wimp/')) {
    return 'wimp';
  }
  return 'canvaskit';
}

/// 族内变体目录名（'' 为族根目录）。
String _variantOf(String rel, String family) {
  rel = rel.replaceFirst(RegExp(r'^canvaskit/[0-9a-f]{64}/'), 'canvaskit/');
  final String rest;
  switch (family) {
    case 'skwasm':
      rest = rel.startsWith('skwasm/')
          ? rel.substring('skwasm/'.length)
          : rel.substring('canvaskit/skwasm'.length);
    case 'wimp':
      rest = rel.startsWith('wimp/')
          ? rel.substring('wimp/'.length)
          : rel.substring('canvaskit/wimp'.length);
    default:
      final versioned = RegExp(r'^canvaskit/[0-9a-f]{64}/(.*)$')
          .firstMatch(rel);
      rest =
          versioned?.group(1) ??
          (rel.startsWith('canvaskit/')
              ? rel.substring('canvaskit/'.length)
              : rel);
  }
  final slash = rest.indexOf('/');
  return slash < 0 ? '' : rest.substring(0, slash);
}

// ── CLI ────────────────────────────────────────────────────────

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

  final WebReleaseAuditResult result;
  try {
    result = WebReleaseAudit.run(
      buildDir: Directory(options.buildDir),
      baseHref: options.baseHref,
      budgetBytes: options.budgetBytes,
      sourceBootstrap: File(options.sourceBootstrap),
      allowSourceMaps: options.allowSourceMaps,
    );
  } on ArgumentError catch (error) {
    stderr.writeln(error.message);
    exitCode = 2;
    return;
  }

  stdout.writeln('== 管理端 release 产物校验 ==');
  stdout.writeln('· 产物目录：${options.buildDir}');
  stdout.writeln('· 渲染器：${result.engine.renderer ?? '未知'}');
  stdout.writeln(
    '· 计入首屏的文件：${result.countedFiles.length} 个'
    '（排除 ${result.excludedFiles.length} 个非请求产物）',
  );
  stdout.writeln('· 静态正文上界：${result.upperBoundBytes} 字节');
  stdout.writeln('· 静态正文下界：${result.lowerBoundBytes} 字节');
  stdout.writeln('· 预算：${result.budgetBytes} 字节（16 MiB 门禁按浏览器实际选用计数）');
  for (final note in result.notes) {
    stdout.writeln('· $note');
  }
  for (final warning in result.warnings) {
    stdout.writeln('! $warning');
  }
  for (final problem in result.problems) {
    stdout.writeln('  ✗ $problem');
  }
  stdout.writeln('结果：${result.verdict}');
  switch (result.verdict) {
    case 'pass':
      stdout.writeln('预算判定：已通过（静态上界不超过 16 MiB）');
    case 'inconclusive':
      stdout.writeln(
        '预算判定：**未通过**（静态上界超预算，须由 '
        'tool/browser_load_acceptance.dart 按浏览器实际选用资源计数判定；'
        'CI 必须把退出码 3 视为未验证，不得当成通过）',
      );
    default:
      stdout.writeln('预算判定：失败（存在违规或任何浏览器都超预算）');
  }
  exitCode = auditExitCode(result);

  if (options.jsonOut != null) {
    final out = File(options.jsonOut!);
    out.parent.createSync(recursive: true);
    out.writeAsStringSync(
      const JsonEncoder.withIndent('  ').convert(result.toJson()),
    );
    stdout.writeln('报告已写入：${options.jsonOut}');
  }
}

class _Options {
  _Options({
    required this.buildDir,
    required this.baseHref,
    required this.budgetBytes,
    required this.jsonOut,
    required this.sourceBootstrap,
    required this.allowSourceMaps,
  });

  final String buildDir;
  final String baseHref;
  final int budgetBytes;
  final String? jsonOut;
  final String sourceBootstrap;
  final bool allowSourceMaps;

  static _Options? parse(List<String> args) {
    var buildDir = 'build/web';
    var baseHref = kDefaultBaseHref;
    var budgetBytes = kDefaultBudgetBytes;
    var sourceBootstrap = kDefaultSourceBootstrap;
    String? jsonOut;
    var allowSourceMaps = false;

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

      final buildDirValue = valueOf('--build-dir');
      if (buildDirValue != null) {
        buildDir = buildDirValue;
        continue;
      }
      final baseHrefValue = valueOf('--base-href');
      if (baseHrefValue != null) {
        baseHref = baseHrefValue;
        continue;
      }
      final budgetValue = valueOf('--budget-bytes');
      if (budgetValue != null) {
        final parsed = int.tryParse(budgetValue);
        if (parsed == null || parsed <= 0) {
          stderr.writeln('--budget-bytes 需要正整数');
          return null;
        }
        budgetBytes = parsed;
        continue;
      }
      final jsonValue = valueOf('--json');
      if (jsonValue != null) {
        jsonOut = jsonValue;
        continue;
      }
      final bootstrapValue = valueOf('--source-bootstrap');
      if (bootstrapValue != null) {
        sourceBootstrap = bootstrapValue;
        continue;
      }
      if (arg == '--allow-source-maps') {
        allowSourceMaps = true;
        continue;
      }
      stderr.writeln('未知参数：$arg');
      return null;
    }

    if (!baseHref.startsWith('/') || !baseHref.endsWith('/')) {
      stderr.writeln('--base-href 必须以 / 开头并以 / 结尾');
      return null;
    }

    return _Options(
      buildDir: buildDir,
      baseHref: baseHref,
      budgetBytes: budgetBytes,
      jsonOut: jsonOut,
      sourceBootstrap: sourceBootstrap,
      allowSourceMaps: allowSourceMaps,
    );
  }
}
