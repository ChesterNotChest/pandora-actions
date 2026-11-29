import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:http/http.dart' as http;

import 'admin_preparation_environment.dart';

/// Loads the bytes for one canonical font shard. Injected in tests.
typedef AdminWebFontFetch = Future<Uint8List> Function(Uri uri);

/// Registers one shard under a distinct family. Injected in tests.
typedef AdminWebFontRegister = Future<void> Function(
  Uint8List bytes,
  String family,
);

/// Parsed `web-fonts.json` v2 produced by `scripts/prepare_web_fonts.py`.
///
/// The primary font is declared by FontManifest and loaded by the engine. The
/// remaining canonical shards are downloaded and registered by
/// [AdminWebFontRegistry]. `candidateMap` documents how SDK candidate URLs were
/// folded into those canonical resources; it is not another download list.
@immutable
class AdminWebFontManifest {
  const AdminWebFontManifest({
    required this.schemaVersion,
    required this.sourceSha256,
    required this.fallbackBaseUrl,
    required this.primaryPath,
    required this.primaryFamily,
    required this.shards,
    required this.shardFamilies,
    required this.shardRanges,
    required this.candidateMap,
    required this.budgets,
    required this.baseUri,
  });

  factory AdminWebFontManifest.fromJson(
    Map<String, dynamic> json, {
    Uri? baseUri,
  }) {
    final schema = json['schemaVersion'];
    if (schema != 2) {
      throw FormatException('Unsupported web font manifest schema: $schema');
    }
    final fallbackBaseUrl = json['fallbackBaseUrl'];
    final primaryPath = json['primaryPath'];
    final primaryFamily = json['primaryFamily'];
    if (fallbackBaseUrl is! String || primaryPath is! String) {
      throw const FormatException('Web font manifest is missing paths');
    }
    if (primaryFamily is! String || primaryFamily.isEmpty) {
      throw const FormatException('Web font manifest is missing a family');
    }
    if (!primaryPath.startsWith(fallbackBaseUrl)) {
      throw const FormatException(
        'Primary font is outside its content version',
      );
    }
    final shards = _stringMap(json['shards'], 'shards');
    final shardFamilies = _stringMap(json['shardFamilies'], 'shardFamilies');
    final shardRanges = json['shardRanges'];
    final candidateMap = json['candidateMap'];
    final budgets = json['budgets'];
    if (shardRanges is! Map || candidateMap is! Map || budgets is! Map) {
      throw const FormatException('Web font manifest is incomplete');
    }
    final primaryName = primaryPath.substring(fallbackBaseUrl.length);
    if (!shards.containsKey(primaryName)) {
      throw const FormatException('Primary font is not in the shard list');
    }
    final fullShards = shards.keys.where((name) => name != primaryName).toList()
      ..sort();
    if (fullShards.isEmpty) {
      throw const FormatException('Web font manifest has no full shards');
    }
    if (!fullShards.every(shardFamilies.containsKey)) {
      throw const FormatException('Every full shard needs a distinct family');
    }
    if (shardFamilies.length != fullShards.length ||
        !shardFamilies.keys.every(fullShards.contains)) {
      throw const FormatException('Shard family list must match full shards');
    }
    if (shardFamilies.values.toSet().length != shardFamilies.length) {
      throw const FormatException('Full shard families must be distinct');
    }
    for (final names in candidateMap.values) {
      if (names is! List || names.any((name) => !shards.containsKey(name))) {
        throw const FormatException(
          'Candidate map references an unknown shard',
        );
      }
    }
    return AdminWebFontManifest(
      schemaVersion: schema as int,
      sourceSha256: json['sourceSha256'] as String? ?? '',
      fallbackBaseUrl: fallbackBaseUrl,
      primaryPath: primaryPath,
      primaryFamily: primaryFamily,
      shards: shards,
      shardFamilies: shardFamilies,
      shardRanges: Map<String, dynamic>.from(shardRanges),
      candidateMap: Map<String, dynamic>.from(candidateMap),
      budgets: Map<String, dynamic>.from(budgets),
      baseUri: baseUri ?? Uri.base,
    );
  }

  final int schemaVersion;
  final String sourceSha256;
  final String fallbackBaseUrl;
  final String primaryPath;
  final String primaryFamily;
  final Map<String, String> shards;
  final Map<String, String> shardFamilies;
  final Map<String, dynamic> shardRanges;
  final Map<String, dynamic> candidateMap;
  final Map<String, dynamic> budgets;
  final Uri baseUri;

  String get primaryName => primaryPath.substring(fallbackBaseUrl.length);

  /// Canonical full shards in the manifest's `shardFamilies` declaration order.
  /// Registration and fallback order must not be re-sorted.
  List<String> get fullShardNames => shardFamilies.keys.toList(growable: false);

  List<String> get fallbackFamilies =>
      shardFamilies.values.toList(growable: false);

  Uri urlFor(String relative) =>
      baseUri.resolve(fallbackBaseUrl).resolve(relative);

  /// The one style change needed for consumers: primary family plus the
  /// ordered distinct shard families used for missing glyphs.
  TextStyle applyTo(TextStyle style) => style.copyWith(
    fontFamily: primaryFamily,
    fontFamilyFallback: fallbackFamilies,
  );
}

Map<String, String> _stringMap(Object? value, String name) {
  if (value is! Map) {
    throw FormatException('Web font manifest has no $name');
  }
  final result = <String, String>{};
  for (final entry in value.entries) {
    if (entry.key is! String || entry.value is! String) {
      throw FormatException('Web font manifest has an invalid $name entry');
    }
    result[entry.key as String] = entry.value as String;
  }
  return result;
}

/// Downloads all canonical full shards and registers each under its own family.
///
/// Same-family multi-shard registration was measured on Flutter 3.47.5
/// CanvasKit to use only the first typeface. Distinct families plus
/// [AdminWebFontManifest.fallbackFamilies] is the actual SDK-compatible path.
class AdminWebFontRegistry extends ChangeNotifier {
  AdminWebFontRegistry({
    required this.manifest,
    AdminWebFontFetch? fetch,
    AdminWebFontRegister? register,
    this.batchSize = 2,
    this.yieldAfterBatch = true,
  }) : _fetch = fetch ?? _httpFetch,
       _register = register ?? _canvasKitRegister,
       assert(batchSize > 0);

  final AdminWebFontManifest manifest;
  final int batchSize;
  final bool yieldAfterBatch;
  final AdminWebFontFetch _fetch;
  final AdminWebFontRegister _register;

  final Set<String> _registered = <String>{};
  final Map<String, Future<Uint8List>> _downloadFutures =
      <String, Future<Uint8List>>{};
  final Map<String, Uint8List> _downloadedBytes = <String, Uint8List>{};
  Future<void>? _preparation;
  Object? _error;
  bool _ready = false;
  int _downloaded = 0;

  /// Invoked before each download/register batch; the controller uses it to
  /// apply page-hidden/save-data pausing to the font stage.
  Future<void> Function()? beforeBatch;

  static final Map<String, AdminWebFontRegistry> _shared = {};

  /// One registry per font content version in this browser document.
  static AdminWebFontRegistry sharedFor(
    AdminWebFontManifest manifest, {
    AdminWebFontFetch? fetch,
    AdminWebFontRegister? register,
    int batchSize = 2,
  }) => _shared.putIfAbsent(
    manifest.fallbackBaseUrl,
    () => AdminWebFontRegistry(
      manifest: manifest,
      fetch: fetch,
      register: register,
      batchSize: batchSize,
    ),
  );

  @visibleForTesting
  static void resetShared() => _shared.clear();

  bool get isReady => _ready;
  bool get isPreparing => _preparation != null && !_ready;
  Object? get error => _error;
  int get downloadedShards => _downloaded;
  int get registeredShards => _registered.length;
  int get totalShards => manifest.fullShardNames.length;
  List<String> get registeredFamilies => manifest.fullShardNames
      .where(_registered.contains)
      .map((name) => manifest.shardFamilies[name]!)
      .toList(growable: false);

  /// Starts one preparation task. Repeated calls share the same Future.
  Future<void> prepare() {
    if (_ready) return Future<void>.value();
    return _preparation ??= _prepare();
  }

  /// Explicit recovery after a failure; successful shards are not downloaded
  /// or registered again.
  Future<void> retry() {
    if (_ready) return Future<void>.value();
    _preparation = null;
    _error = null;
    notifyListeners();
    return prepare();
  }

  Future<void> _prepare() async {
    try {
      final pending = manifest.fullShardNames
          .where((name) => !_registered.contains(name))
          .toList(growable: false);
      for (var start = 0; start < pending.length; start += batchSize) {
        await beforeBatch?.call();
        final batch = pending.sublist(
          start,
          (start + batchSize).clamp(0, pending.length),
        );
        // A failed fetch in one item must not discard bytes already downloaded
        // for the other items in this batch: [_download] caches each success.
        final bytes = await Future.wait(batch.map((name) => _download(name)));
        for (var index = 0; index < batch.length; index++) {
          final name = batch[index];
          if (_registered.contains(name)) continue;
          await beforeBatch?.call();
          await _register(bytes[index], manifest.shardFamilies[name]!);
          _registered.add(name);
          // Registration owns the bytes now; release the retry copy.
          _downloadedBytes.remove(name);
          // Bytes in memory are not readiness: only this successful register
          // marks a shard, and overall readiness waits for every shard.
          notifyListeners();
        }
        if (yieldAfterBatch) {
          await Future<void>.delayed(Duration.zero);
        }
      }
      if (_registered.length != manifest.fullShardNames.length) {
        throw StateError('Not all full font shards were registered');
      }
      _ready = true;
      _error = null;
      notifyListeners();
    } catch (error) {
      _error = error;
      _preparation = null;
      notifyListeners();
      rethrow;
    }
  }

  Future<Uint8List> _download(String name) {
    final cached = _downloadedBytes[name];
    if (cached != null) return Future<Uint8List>.value(cached);
    final existing = _downloadFutures[name];
    if (existing != null) return existing;
    final future = _fetchAndCache(name);
    _downloadFutures[name] = future;
    return future;
  }

  Future<Uint8List> _fetchAndCache(String name) async {
    try {
      final bytes = await _fetch(manifest.urlFor(name));
      _downloadedBytes[name] = bytes;
      _downloaded += 1;
      return bytes;
    } finally {
      _downloadFutures.remove(name);
    }
  }

  static Future<Uint8List> _httpFetch(Uri uri) async {
    final response = await http.get(uri);
    if (response.statusCode != 200) {
      throw StateError(
        'Font shard ${uri.path} returned ${response.statusCode}',
      );
    }
    return response.bodyBytes;
  }

  static Future<void> _canvasKitRegister(Uint8List bytes, String family) =>
      ui.loadFontFromList(bytes, fontFamily: family);
}

/// Loads and parses `web-fonts.json` from the current document.
Future<AdminWebFontManifest> loadAdminWebFontManifest({
  Uri? uri,
  http.Client? client,
}) async {
  final target = uri ?? adminDocumentBaseUri().resolve('web-fonts.json');
  final response = await (client?.get(target) ?? http.get(target));
  if (response.statusCode != 200) {
    throw StateError('web-fonts.json returned ${response.statusCode}');
  }
  final decoded = jsonDecode(utf8.decode(response.bodyBytes));
  if (decoded is! Map<String, dynamic>) {
    throw const FormatException('web-fonts.json is not a JSON object');
  }
  return AdminWebFontManifest.fromJson(decoded, baseUri: target);
}
