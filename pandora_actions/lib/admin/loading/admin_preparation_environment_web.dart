import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:flutter/foundation.dart';

@JS('document')
external JSObject get _document;

@JS('document.URL')
external JSString? get _documentUrl;

double _nowMs() => DateTime.now().millisecondsSinceEpoch.toDouble();

Uri adminDocumentBaseUri() {
  final raw = _document.getProperty<JSString?>('baseURI'.toJS)?.toDart;
  final parsed = raw == null ? null : Uri.tryParse(raw);
  return parsed ?? Uri.base;
}

/// The current document URL, not the `<base href>` used for asset resolution.
///
/// Deep links such as `/admins/goals/archive` must seed GoRouter with the
/// actual browser location; `document.baseURI` is `/admins/` for every route.
Uri adminDocumentLocationUri() {
  final captured = globalContext
      .getProperty<JSString?>('__pandoraInitialLocation'.toJS)
      ?.toDart;
  final raw = captured ?? _documentUrl?.toDart;
  final parsed = raw == null ? null : Uri.tryParse(raw);
  return parsed ?? Uri.base;
}

/// Browser tests inject through the VM stub; production always uses baseURI.
@visibleForTesting
void debugSetAdminDocumentBase(Uri? base) {}

void adminMarkLoginReady() {
  globalContext.setProperty('__adminLoginReadyAt'.toJS, _nowMs().toJS);
}

/// Read-only acceptance marker showing the route seed used by AdminApp.
void adminPublishInitialLocation(String location) {
  globalContext.setProperty('__adminInitialLocation'.toJS, location.toJS);
}

void adminMarkPreparationStarted() {
  globalContext.setProperty('__adminPreparationStartedAt'.toJS, _nowMs().toJS);
}

void adminPublishPreparationState(String state) {
  globalContext.setProperty('__adminPreparationState'.toJS, state.toJS);
  globalContext.setProperty(
    '__adminWorkspaceReady'.toJS,
    (state == 'ready').toJS,
  );
  if (state == 'ready') {
    globalContext.setProperty('__adminWorkspaceReadyAt'.toJS, _nowMs().toJS);
  }
}

void adminPublishPreparationPhase(String phase) {
  globalContext.setProperty('__adminPreparationPhase'.toJS, phase.toJS);
  final previous =
      globalContext
          .getProperty<JSString?>('__adminPreparationPhaseLog'.toJS)
          ?.toDart ??
      '';
  globalContext.setProperty(
    '__adminPreparationPhaseLog'.toJS,
    '$previous$phase@${_nowMs()};'.toJS,
  );
}

bool adminSaveDataEnabled() {
  final navigator = globalContext.getProperty<JSObject?>('navigator'.toJS);
  final connection = navigator?.getProperty<JSObject?>('connection'.toJS);
  final saveData = connection?.getProperty<JSBoolean?>('saveData'.toJS);
  return saveData?.toDart ?? false;
}
