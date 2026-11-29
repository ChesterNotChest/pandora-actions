import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'admin_preparation_environment.dart';
import 'admin_static_resource_queue.dart';
import 'admin_web_font_registry.dart';

/// The gate only depends on this read/prepare contract, so tests can inject a
/// controlled preparation without faking production downloads.
abstract interface class AdminWorkspacePreparation implements Listenable {
  bool get isReady;
  bool get isPreparing;
  Object? get error;

  Future<void> ensurePrepared();
  Future<void> retry();
  void markRequired();
  void setPageVisible(bool visible);
  void setSaveData(bool saveData);
}

typedef AdminRuntimeManifestLoader =
    Future<AdminRuntimeAssetManifest> Function();
typedef AdminCodePreparation = Future<void> Function({
  Future<void> Function()? beforeBatch,
});

/// Owns the one preparation task for this document/version: font registry,
/// static runtime-manifest assets, then an injectable code-loading hook.
///
/// The app starts it after the first usable login frame. Admission only marks
/// the remaining work as required and reuses the same Future; it is not the
/// background-start precondition.
class AdminWorkspacePreparationController extends ChangeNotifier
    implements AdminWorkspacePreparation {
  AdminWorkspacePreparationController({
    required this.fontRegistry,
    AdminRuntimeManifestLoader? manifestLoader,
    AdminStaticResourceFetch? staticFetch,
    AdminCodePreparation? codePreparation,
    this.isPageVisible,
    this.isSaveData,
  }) : manifestLoader =
           manifestLoader ?? (() => loadAdminRuntimeAssetManifest()),
       staticFetch = staticFetch ?? _httpFetch,
       codePreparation = codePreparation ?? _noCode;

  final AdminWebFontRegistry fontRegistry;
  final AdminRuntimeManifestLoader manifestLoader;
  final AdminStaticResourceFetch staticFetch;
  final AdminCodePreparation codePreparation;
  final bool Function()? isPageVisible;
  final bool Function()? isSaveData;

  Future<void>? _preparation;
  AdminRuntimeAssetManifest? _runtimeManifest;
  AdminStaticResourceQueue? _queue;
  Object? _error;
  bool _preparing = false;
  bool _ready = false;
  bool _fontReady = false;
  bool _staticReady = false;
  bool _codeReady = false;
  bool _pageVisible = true;
  bool _saveData = false;
  bool _required = false;
  bool _paused = false;
  Completer<void>? _pauseCompleter;

  @override
  bool get isReady => _ready;
  @override
  bool get isPreparing => _preparing;
  @override
  Object? get error => _error;
  AdminRuntimeAssetManifest? get runtimeManifest => _runtimeManifest;
  AdminStaticResourceQueue? get staticQueue => _queue;
  bool get isPaused => _paused || (_queue?.isPaused ?? false);
  bool get _shouldPause => !_pageVisible || (!_required && _saveData);

  Future<void> _waitWhilePaused() async {
    while (_shouldPause) {
      _paused = true;
      _pauseCompleter ??= Completer<void>();
      notifyListeners();
      await _pauseCompleter!.future;
    }
    _paused = false;
  }

  void _resumeIfPossible() {
    if (_shouldPause) return;
    final completer = _pauseCompleter;
    _pauseCompleter = null;
    _paused = false;
    if (completer != null && !completer.isCompleted) {
      completer.complete();
    }
  }

  @override
  Future<void> ensurePrepared() {
    if (_ready) return Future<void>.value();
    return _preparation ??= _run();
  }

  @override
  Future<void> retry() {
    if (_ready) return Future<void>.value();
    if (_preparation != null) return _preparation!;
    _error = null;
    return ensurePrepared();
  }

  @override
  void setPageVisible(bool visible) {
    _pageVisible = visible;
    _queue?.setPageVisible(visible);
    _resumeIfPossible();
    notifyListeners();
  }

  @override
  void markRequired() {
    if (_required) return;
    _required = true;
    _queue?.markRequired();
    _resumeIfPossible();
    notifyListeners();
  }

  @override
  void setSaveData(bool saveData) {
    _saveData = saveData;
    _queue?.setSaveData(saveData);
    _resumeIfPossible();
    notifyListeners();
  }

  /// Use after injected browser visibility/saveData providers change.
  void refreshEnvironment() {
    _pageVisible = isPageVisible?.call() ?? _pageVisible;
    _saveData = isSaveData?.call() ?? _saveData;
    _queue?.setPageVisible(_pageVisible);
    _queue?.setSaveData(_saveData);
    _resumeIfPossible();
    notifyListeners();
  }

  Future<void> _run() async {
    _preparing = true;
    _error = null;
    _saveData = isSaveData?.call() ?? _saveData;
    _pageVisible = isPageVisible?.call() ?? _pageVisible;
    adminMarkPreparationStarted();
    adminPublishPreparationState('preparing');
    notifyListeners();
    try {
      if (!_fontReady) {
        adminPublishPreparationPhase('fonts');
        fontRegistry.beforeBatch = _waitWhilePaused;
        await _waitWhilePaused();
        await fontRegistry.prepare();
        _fontReady = true;
      }
      if (!_staticReady) {
        adminPublishPreparationPhase('static');
        await _waitWhilePaused();
        _runtimeManifest ??= await manifestLoader();
        final queue = _queue ??= AdminStaticResourceQueue(
          manifest: _runtimeManifest!,
          fetch: staticFetch,
        );
        if (_required) queue.markRequired();
        queue.setPageVisible(_pageVisible);
        queue.setSaveData(_saveData);
        await queue.prepare();
        _staticReady = true;
      }
      if (!_codeReady) {
        adminPublishPreparationPhase('code');
        await _waitWhilePaused();
        await codePreparation(beforeBatch: _waitWhilePaused);
        _codeReady = true;
      }
      adminPublishPreparationPhase('ready');
      _ready = true;
      _preparing = false;
      _error = null;
      adminPublishPreparationState('ready');
      notifyListeners();
    } catch (error) {
      _error = error;
      _preparing = false;
      _preparation = null;
      adminPublishPreparationState('failed');
      notifyListeners();
    }
  }

  static Future<Uint8List> _httpFetch(Uri uri) async {
    final response = await http.get(uri);
    if (response.statusCode != 200) {
      throw StateError(
        'Static resource ${uri.path} returned ${response.statusCode}',
      );
    }
    return response.bodyBytes;
  }

  static Future<void> _noCode({Future<void> Function()? beforeBatch}) async {}
}
