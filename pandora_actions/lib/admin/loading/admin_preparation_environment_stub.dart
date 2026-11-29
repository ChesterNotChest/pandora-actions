import 'package:flutter/foundation.dart';

Uri? _documentBase;
double? _loginReadyAt;
double? _preparationStartedAt;
String _preparationState = 'idle';
String _preparationPhase = 'idle';
double? _workspaceReadyAt;
final List<String> _phaseLog = <String>[];

/// VM/test document base. Defaults to `Uri.base` like a normal non-Web test.
Uri adminDocumentBaseUri() => _documentBase ?? Uri.base;

/// VM/test current document URL. Tests use the injected base as both.
Uri adminDocumentLocationUri() => adminDocumentBaseUri();

/// Test-only injection for nested deep-link URL resolution.
@visibleForTesting
void debugSetAdminDocumentBase(Uri? base) {
  _documentBase = base;
}

/// First real login frame; recorded before the background preparation starts.
void adminMarkLoginReady() {
  _loginReadyAt ??= DateTime.now().millisecondsSinceEpoch.toDouble();
}

/// VM/test no-op for the Web-only initial-route marker.
void adminPublishInitialLocation(String location) {}

/// First background preparation task start.
void adminMarkPreparationStarted() {
  _preparationStartedAt ??= DateTime.now().millisecondsSinceEpoch.toDouble();
}

void adminPublishPreparationState(String state) {
  _preparationState = state;
  if (state == 'ready') {
    _workspaceReadyAt = DateTime.now().millisecondsSinceEpoch.toDouble();
  }
}

void adminPublishPreparationPhase(String phase) {
  _preparationPhase = phase;
  _phaseLog.add('$phase@${DateTime.now().millisecondsSinceEpoch}');
}

/// Data-saver is a Web/browser concern; VM tests default to off.
bool adminSaveDataEnabled() => false;

@visibleForTesting
Map<String, Object?> adminPreparationDebugSnapshot() => <String, Object?>{
  'documentBase': adminDocumentBaseUri().toString(),
  'loginReadyAt': _loginReadyAt,
  'preparationStartedAt': _preparationStartedAt,
  'state': _preparationState,
  'phase': _preparationPhase,
  'workspaceReadyAt': _workspaceReadyAt,
  'phases': List<String>.unmodifiable(_phaseLog),
};

@visibleForTesting
void debugResetAdminPreparationEnvironment({Uri? documentBase}) {
  _documentBase = documentBase;
  _loginReadyAt = null;
  _preparationStartedAt = null;
  _preparationState = 'idle';
  _preparationPhase = 'idle';
  _workspaceReadyAt = null;
  _phaseLog.clear();
}
