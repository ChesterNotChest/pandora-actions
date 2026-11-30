/// Browser/document environment seam for the admin preparation pipeline.
///
/// Production Web reads the real `document.baseURI` and publishes read-only
/// timing/phase markers for the browser acceptance tool. VM tests use the stub
/// to inject the document base without a browser DOM.
library;

export 'admin_preparation_environment_stub.dart'
    if (dart.library.js_interop) 'admin_preparation_environment_web.dart';
