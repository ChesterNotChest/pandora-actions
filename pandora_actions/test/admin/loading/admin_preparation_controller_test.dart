import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/loading/admin_font_manifest_bootstrap.dart';
import 'package:pandora_actions/admin/loading/admin_static_resource_queue.dart';
import 'package:pandora_actions/admin/loading/admin_web_font_registry.dart';
import 'package:pandora_actions/admin/loading/admin_workspace_preparation_controller.dart';

AdminWebFontManifest _fontManifest() => AdminWebFontManifest.fromJson({
  'schemaVersion': 2,
  'sourceSha256': 'source',
  'fallbackBaseUrl': 'assets/fonts/v/',
  'primaryPath': 'assets/fonts/v/NotoSansSC.woff2',
  'primaryFamily': 'NotoSansSC',
  'shards': <String, Object?>{
    'NotoSansSC.woff2': 'primary',
    'shards/full-00.woff2': 'a',
    'shards/full-01.woff2': 'b',
  },
  'shardFamilies': <String, Object?>{
    'shards/full-00.woff2': 'NotoSansSC-web-01',
    'shards/full-01.woff2': 'NotoSansSC-web-02',
  },
  'shardRanges': <String, Object?>{},
  'candidateMap': <String, Object?>{},
  'budgets': <String, Object?>{},
}, baseUri: Uri.parse('https://example.test/admins/'));

Future<AdminRuntimeAssetManifest> _emptyRuntimeManifest() async =>
    AdminRuntimeAssetManifest.fromJson(<String, Object?>{
      'schemaVersion': 1,
      'assets': <Object?>[],
    });

void main() {
  test('controllerPausesFontStageOnSaveDataUntilRequired', () async {
    var fetches = 0;
    final registry = AdminWebFontRegistry(
      manifest: _fontManifest(),
      fetch: (uri) async {
        fetches += 1;
        return Uint8List.fromList(<int>[1]);
      },
      register: (bytes, family) async {},
      batchSize: 1,
      yieldAfterBatch: false,
    );
    final controller = AdminWorkspacePreparationController(
      fontRegistry: registry,
      manifestLoader: _emptyRuntimeManifest,
      codePreparation: ({beforeBatch}) async {},
      isSaveData: () => true,
    );
    final preparation = controller.ensurePrepared();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(controller.isPaused, isTrue);
    expect(fetches, 0);

    controller.markRequired();
    await preparation;
    expect(controller.isReady, isTrue);
    expect(controller.isPaused, isFalse);
    expect(fetches, 2);
  });

  test('controllerKeepsHiddenFontStagePausedAfterAdmission', () async {
    var fetches = 0;
    final registry = AdminWebFontRegistry(
      manifest: _fontManifest(),
      fetch: (uri) async {
        fetches += 1;
        return Uint8List.fromList(<int>[1]);
      },
      register: (bytes, family) async {},
      batchSize: 1,
      yieldAfterBatch: false,
    );
    final controller = AdminWorkspacePreparationController(
      fontRegistry: registry,
      manifestLoader: _emptyRuntimeManifest,
      codePreparation: ({beforeBatch}) async {},
      isSaveData: () => true,
    );
    controller.setPageVisible(false);
    final preparation = controller.ensurePrepared();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    controller.markRequired();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(controller.isPaused, isTrue);
    expect(fetches, 0);

    controller.setPageVisible(true);
    await preparation;
    expect(controller.isReady, isTrue);
    expect(fetches, 2);
  });

  test('controllerPausesCodeStageBatchOnHidden', () async {
    final codeEntered = Completer<void>();
    final release = Completer<void>();
    var codeCalls = 0;
    final controller = AdminWorkspacePreparationController(
      fontRegistry: AdminWebFontRegistry(
        manifest: primaryOnlyAdminWebFontManifest(),
      ),
      manifestLoader: _emptyRuntimeManifest,
      codePreparation: ({beforeBatch}) async {
        codeEntered.complete();
        await release.future;
        await beforeBatch?.call();
        codeCalls += 1;
      },
    );
    final preparation = controller.ensurePrepared();
    await codeEntered.future;
    controller.setPageVisible(false);
    release.complete();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(codeCalls, 0);

    controller.setPageVisible(true);
    await preparation;
    expect(codeCalls, 1);
    expect(controller.isReady, isTrue);
  });
}
