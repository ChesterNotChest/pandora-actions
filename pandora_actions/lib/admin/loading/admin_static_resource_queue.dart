import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'admin_preparation_environment.dart';

/// One closed runtime-manifest asset. The queue only downloads bytes; it never
/// decodes images or enumerates business/avatar data.
@immutable
class AdminRuntimeAsset {
  const AdminRuntimeAsset({
    required this.path,
    required this.url,
    required this.sha256,
    required this.bytes,
    required this.category,
    required this.immutable,
  });

  final String path;
  final String url;
  final String sha256;
  final int bytes;
  final String category;
  final bool immutable;
}

/// Parsed `admin-web-runtime.json`; [queueAssets] is the only allowed queue
/// boundary. Engine/code/font/icon-font/manifest assets belong to their own
/// components and are deliberately excluded here.
@immutable
class AdminRuntimeAssetManifest {
  const AdminRuntimeAssetManifest({
    required this.assets,
    required this.baseUri,
    required this.contentVersion,
  });

  factory AdminRuntimeAssetManifest.fromJson(
    Map<String, dynamic> json, {
    Uri? baseUri,
  }) {
    if (json['schemaVersion'] != 1) {
      throw const FormatException('Unsupported runtime asset manifest schema');
    }
    final rawAssets = json['assets'];
    if (rawAssets is! List) {
      throw const FormatException('Runtime asset manifest has no assets');
    }
    final assets = <AdminRuntimeAsset>[];
    for (final raw in rawAssets) {
      if (raw is! Map) {
        throw const FormatException('Invalid runtime asset entry');
      }
      final path = raw['path'];
      final url = raw['url'];
      final checksum = raw['sha256'];
      final bytes = raw['bytes'];
      final category = raw['category'];
      if (path is! String ||
          url is! String ||
          checksum is! String ||
          bytes is! int ||
          category is! String) {
        throw const FormatException('Runtime asset entry is incomplete');
      }
      if (category == 'image' && !_isBuildStaticImagePath(url)) {
        throw FormatException(
          'Image asset is not a build-relative static path: $url',
        );
      }
      assets.add(
        AdminRuntimeAsset(
          path: path,
          url: url,
          sha256: checksum,
          bytes: bytes,
          category: category,
          immutable: raw['immutable'] == true,
        ),
      );
    }
    final engine = json['engine'];
    final code = json['code'];
    final basis = jsonEncode({
      'engine': engine is Map ? engine['version'] : null,
      'main': code is Map && code['main'] is Map
          ? (code['main'] as Map)['sha256']
          : null,
      'assets': [
        for (final asset in assets)
          {
            'path': asset.path,
            'sha256': asset.sha256,
            'category': asset.category,
          },
      ],
    });
    return AdminRuntimeAssetManifest(
      assets: assets,
      baseUri: baseUri ?? Uri.base,
      contentVersion: sha256.convert(utf8.encode(basis)).toString(),
    );
  }

  final List<AdminRuntimeAsset> assets;
  final Uri baseUri;

  /// Stable identity for the same document/version shared-Future reuse.
  final String contentVersion;

  /// Only static non-code/non-font assets: images and other assets (shaders).
  /// Icon fonts, code, engine and stable manifests remain with their owners.
  List<AdminRuntimeAsset> get queueAssets => assets
      .where((asset) => asset.category == 'image' || asset.category == 'other')
      .toList(growable: false);

  /// The only static images the preparation stage may prefetch: build-relative
  /// `favicon.png`, `icons/...`, or `assets/...`, never API/avatar URLs.
  List<AdminRuntimeAsset> get imageAssets => assets
      .where((asset) => asset.category == 'image')
      .toList(growable: false);

  Uri resolve(String relative) => baseUri.resolve(relative);
}

bool _isBuildStaticImagePath(String path) {
  if (path.isEmpty ||
      path.startsWith('/') ||
      path.contains('://') ||
      path.contains('..')) {
    return false;
  }
  return path == 'favicon.png' ||
      path.startsWith('icons/') ||
      path.startsWith('assets/');
}

Future<AdminRuntimeAssetManifest> loadAdminRuntimeAssetManifest({
  Uri? uri,
  http.Client? client,
}) async {
  final target =
      uri ?? adminDocumentBaseUri().resolve('admin-web-runtime.json');
  final response = await (client?.get(target) ?? http.get(target));
  if (response.statusCode != 200) {
    throw StateError('admin-web-runtime.json returned ${response.statusCode}');
  }
  final decoded = jsonDecode(utf8.decode(response.bodyBytes));
  if (decoded is! Map<String, dynamic>) {
    throw const FormatException('admin-web-runtime.json is not an object');
  }
  return AdminRuntimeAssetManifest.fromJson(decoded, baseUri: target);
}

typedef AdminStaticResourceFetch = Future<Uint8List> Function(Uri uri);
typedef AdminPageVisibility = bool Function();
typedef AdminSaveData = bool Function();

/// Downloads the closed runtime-manifest static assets with at most two
/// in-flight requests. It never decodes images and never looks outside the
/// manifest's image/other categories.
class AdminStaticResourceQueue extends ChangeNotifier {
  AdminStaticResourceQueue({
    required this.manifest,
    required this.fetch,
    this.isPageVisible,
    this.isSaveData,
    this.maxConcurrent = 2,
  }) : assert(maxConcurrent > 0);

  final AdminRuntimeAssetManifest manifest;
  final int maxConcurrent;
  final AdminStaticResourceFetch fetch;
  final AdminPageVisibility? isPageVisible;
  final AdminSaveData? isSaveData;

  static final Map<String, AdminStaticResourceQueue> _shared = {};

  final Set<String> _completed = <String>{};
  final Set<String> _completedUrls = <String>{};
  final Map<String, Future<void>> _inFlight = <String, Future<void>>{};
  Future<void>? _preparation;
  Completer<void>? _pauseCompleter;
  Object? _error;
  bool _ready = false;
  bool _paused = false;
  bool _required = false;
  bool? _pageVisibleOverride;
  bool? _saveDataOverride;

  static AdminStaticResourceQueue sharedFor(
    AdminRuntimeAssetManifest manifest, {
    required AdminStaticResourceFetch fetch,
    AdminPageVisibility? isPageVisible,
    AdminSaveData? isSaveData,
    int maxConcurrent = 2,
  }) => _shared.putIfAbsent(
    manifest.contentVersion,
    () => AdminStaticResourceQueue(
      manifest: manifest,
      fetch: fetch,
      isPageVisible: isPageVisible,
      isSaveData: isSaveData,
      maxConcurrent: maxConcurrent,
    ),
  );

  @visibleForTesting
  static void resetShared() => _shared.clear();

  List<AdminRuntimeAsset> get assets => manifest.queueAssets;
  List<AdminRuntimeAsset> get imageAssets => manifest.imageAssets;
  int get totalImageCount => imageAssets.length;
  int get preparedImageCount =>
      imageAssets.where((asset) => _completed.contains(asset.path)).length;

  /// Bytes for every manifest image have been fetched and verified. This is a
  /// transport/cache readiness fact, not an ImageProvider decode-memory claim.
  bool get allStaticImagesPrepared =>
      imageAssets.every((asset) => _completed.contains(asset.path));
  bool get isReady => _ready;
  bool get isPreparing => _preparation != null && !_ready;
  bool get isPaused => _paused;
  Object? get error => _error;
  int get preparedCount => _completed.length;
  int get totalCount => assets.length;
  List<String> get completedPaths => _completed.toList(growable: false)..sort();

  bool get _visible => _pageVisibleOverride ?? isPageVisible?.call() ?? true;
  bool get _saveData => _saveDataOverride ?? isSaveData?.call() ?? false;
  bool get _shouldPause => !_visible || (!_required && _saveData);

  /// Starts the one preparation Future for this queue. Repeated calls share it.
  Future<void> prepare() {
    if (_ready) return Future<void>.value();
    return _preparation ??= _run();
  }

  /// Explicit retry after a resource failure. Successful assets stay completed.
  Future<void> retry() {
    if (_ready) return Future<void>.value();
    if (_preparation != null) return _preparation!;
    _error = null;
    return prepare();
  }

  /// Browser lifecycle/test seam. Hidden pages pause; visible pages resume.
  void setPageVisible(bool visible) {
    _pageVisibleOverride = visible;
    _resumeIfPossible();
    notifyListeners();
  }

  /// Data-saver pause; once admission makes the queue required, it no longer
  /// blocks preparation.
  void setSaveData(bool enabled) {
    _saveDataOverride = enabled;
    _resumeIfPossible();
    notifyListeners();
  }

  /// Admission succeeded: remaining resources are required. Save-data no
  /// longer pauses the queue; hidden visibility still does.
  void markRequired() {
    if (_required) return;
    _required = true;
    _resumeIfPossible();
    notifyListeners();
  }

  /// Use after an injected browser visibility/saveData provider changes.
  void refresh() {
    _resumeIfPossible();
    notifyListeners();
  }

  void _resumeIfPossible() {
    if (_shouldPause) return;
    final completer = _pauseCompleter;
    _pauseCompleter = null;
    _paused = false;
    if (completer != null && !completer.isCompleted) completer.complete();
  }

  Future<void> _waitWhilePaused() async {
    while (_shouldPause) {
      _paused = true;
      _pauseCompleter ??= Completer<void>();
      notifyListeners();
      await _pauseCompleter!.future;
    }
    _paused = false;
  }

  Future<void> _run() async {
    try {
      _error = null;
      while (true) {
        await _waitWhilePaused();
        final pending = assets
            .where((asset) => !_completed.contains(asset.path))
            .take(maxConcurrent)
            .toList(growable: false);
        if (pending.isEmpty) break;
        await Future.wait(pending.map(_prepareOne));
        // Yield between batches so login/auth work can run.
        await Future<void>.delayed(Duration.zero);
      }
      _ready = _completed.length == assets.length;
      _error = null;
      notifyListeners();
    } catch (error) {
      _error = error;
      _preparation = null;
      notifyListeners();
      rethrow;
    }
  }

  Future<void> _prepareOne(AdminRuntimeAsset asset) async {
    if (_completed.contains(asset.path)) return;
    if (_completedUrls.contains(asset.url)) {
      _completed.add(asset.path);
      notifyListeners();
      return;
    }
    final existing = _inFlight[asset.url];
    if (existing != null) {
      await existing;
      _completed.add(asset.path);
      _completedUrls.add(asset.url);
      notifyListeners();
      return;
    }
    final future = _fetchAndVerify(asset);
    _inFlight[asset.url] = future;
    try {
      await future;
      _completed.add(asset.path);
      _completedUrls.add(asset.url);
      notifyListeners();
    } finally {
      if (identical(_inFlight[asset.url], future)) {
        _inFlight.remove(asset.url);
      }
    }
  }

  Future<void> _fetchAndVerify(AdminRuntimeAsset asset) async {
    final bytes = await fetch(manifest.resolve(asset.url));
    if (bytes.length != asset.bytes) {
      throw StateError(
        'Runtime asset ${asset.path} has ${bytes.length} bytes, '
        'expected ${asset.bytes}',
      );
    }
    final actual = sha256.convert(bytes).toString();
    if (actual != asset.sha256) {
      throw StateError('Runtime asset ${asset.path} SHA-256 differs');
    }
  }
}
