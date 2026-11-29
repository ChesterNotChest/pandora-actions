import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/loading/admin_web_font_registry.dart';

const _families = <String>[
  'NotoSansSC-web-03',
  'NotoSansSC-web-01',
  'NotoSansSC-web-02',
];

AdminWebFontManifest _manifest() => AdminWebFontManifest.fromJson({
  'schemaVersion': 2,
  'sourceSha256': 'source',
  'fallbackBaseUrl': 'assets/fonts/web-test/',
  'primaryPath': 'assets/fonts/web-test/NotoSansSC.woff2',
  'primaryFamily': 'NotoSansSC',
  'shards': {
    'NotoSansSC.woff2': 'primary',
    'shards/full-00.woff2': 'a',
    'shards/full-01.woff2': 'b',
    'shards/full-02.woff2': 'c',
  },
  'shardFamilies': {
    'shards/full-02.woff2': _families[0],
    'shards/full-00.woff2': _families[1],
    'shards/full-01.woff2': _families[2],
  },
  'shardRanges': {
    'NotoSansSC.woff2': [
      [32, 126],
    ],
    'shards/full-00.woff2': [
      [0x3400, 0x3400],
    ],
    'shards/full-01.woff2': [
      [0x4E00, 0x4E00],
    ],
    'shards/full-02.woff2': [
      [0x9FA5, 0x9FA5],
    ],
  },
  'candidateMap': {
    'notosanssc/a.woff2': ['shards/full-00.woff2'],
    'notosanssc/b.woff2': ['shards/full-01.woff2'],
  },
  'budgets': {'initialIdentityBytes': 1},
}, baseUri: Uri.parse('https://example.test/admins/'));

class _FakeFontTransport {
  final List<String> fetched = [];
  final List<String> registered = [];
  final List<String> registerAttempts = [];
  int failAt = -1;
  int failRegisterAt = -1;

  Future<Uint8List> fetch(Uri uri) async {
    fetched.add(uri.path);
    if (fetched.length == failAt) {
      throw StateError('injected font download failure');
    }
    return Uint8List.fromList([1, 2, 3]);
  }

  Future<void> register(Uint8List bytes, String family) async {
    registerAttempts.add(family);
    if (registerAttempts.length == failRegisterAt) {
      throw StateError('injected font register failure');
    }
    registered.add(family);
  }
}

void main() {
  testWidgets('allFontsRegisteredBeforeFirstDialog', (tester) async {
    final transport = _FakeFontTransport();
    final registry = AdminWebFontRegistry(
      manifest: _manifest(),
      fetch: transport.fetch,
      register: transport.register,
      batchSize: 2,
      yieldAfterBatch: false,
    );
    final first = registry.prepare();
    final second = registry.prepare();
    expect(identical(first, second), isTrue);
    expect(registry.isReady, isFalse, reason: 'bytes in flight are not ready');
    expect(registry.error, isNull);
    await first;
    expect(registry.isReady, isTrue);
    expect(registry.registeredShards, 3);
    expect(registry.downloadedShards, 3);
    expect(registry.registeredFamilies, _families);
    expect(transport.fetched.length, 3);
    expect(transport.registered, _families);
    expect(
      registry.manifest.applyTo(const TextStyle()).fontFamily,
      'NotoSansSC',
    );
    expect(
      registry.manifest.applyTo(const TextStyle()).fontFamilyFallback,
      _families,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Center(
            child: ElevatedButton(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (context) =>
                    const AlertDialog(content: Text('首次弹窗：龘 罕见姓名')),
              ),
              child: const Text('打开'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('打开'));
    await tester.pumpAndSettle();
    expect(find.text('首次弹窗：龘 罕见姓名'), findsOneWidget);
    expect(
      transport.fetched.length,
      3,
      reason: 'open dialog must not fetch fonts',
    );
    expect(
      transport.registered,
      _families,
      reason: 'open dialog must not register fonts again',
    );
  });

  testWidgets('fontChangeRepaintsOpenTextAndPreservesEditing', (tester) async {
    final transport = _FakeFontTransport();
    final registry = AdminWebFontRegistry(
      manifest: _manifest(),
      fetch: transport.fetch,
      register: transport.register,
      batchSize: 1,
      yieldAfterBatch: false,
    );
    final controller = TextEditingController(text: '龘 罕见姓名');
    final focusNode = FocusNode();
    addTearDown(controller.dispose);
    addTearDown(focusNode.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AnimatedBuilder(
            animation: registry,
            builder: (context, _) => Column(
              children: [
                TextField(
                  key: const Key('login-input'),
                  controller: controller,
                  focusNode: focusNode,
                  style: registry.manifest.applyTo(
                    const TextStyle(fontSize: 20),
                  ),
                ),
                Text(registry.isReady ? '字体已就绪' : '字体准备中'),
              ],
            ),
          ),
        ),
      ),
    );
    focusNode.requestFocus();
    controller.selection = const TextSelection(baseOffset: 1, extentOffset: 3);
    await tester.pump();
    // Simulate an active Chinese IME composition before the font changes.
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: '龘',
        selection: TextSelection.collapsed(offset: 1),
        composing: TextRange(start: 0, end: 1),
      ),
    );
    await tester.pump();
    expect(find.text('字体准备中'), findsOneWidget);
    final stateBefore = tester.state<EditableTextState>(
      find.byType(EditableText),
    );

    await registry.prepare();
    await tester.pump();
    final stateAfter = tester.state<EditableTextState>(
      find.byType(EditableText),
    );

    expect(find.text('字体已就绪'), findsOneWidget);
    expect(
      identical(stateBefore, stateAfter),
      isTrue,
      reason: 'the same open text instance repaints',
    );
    expect(controller.text, '龘');
    expect(controller.selection, const TextSelection.collapsed(offset: 1));
    expect(controller.value.composing, const TextRange(start: 0, end: 1));
    expect(focusNode.hasFocus, isTrue);
    // Committing the composition keeps the same focused field.
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: '龘',
        selection: TextSelection.collapsed(offset: 1),
      ),
    );
    await tester.pump();
    expect(controller.value.composing, TextRange.empty);
    expect(controller.text, '龘');
    final editable = tester.widget<EditableText>(find.byType(EditableText));
    expect(editable.style.fontFamily, 'NotoSansSC');
    expect(editable.style.fontFamilyFallback, _families);
    expect(transport.registered, _families);
  });

  testWidgets('retryReusesRegisteredShards', (tester) async {
    final transport = _FakeFontTransport()..failAt = 3;
    final registry = AdminWebFontRegistry(
      manifest: _manifest(),
      fetch: transport.fetch,
      register: transport.register,
      batchSize: 1,
      yieldAfterBatch: false,
    );
    await expectLater(registry.prepare(), throwsA(isA<StateError>()));
    expect(registry.isReady, isFalse);
    expect(registry.error, isA<StateError>());
    expect(transport.registered.length, 2);
    transport.failAt = -1;
    await registry.retry();
    expect(registry.isReady, isTrue);
    expect(registry.registeredShards, 3);
    expect(
      transport.fetched.length,
      4,
      reason: 'the two successful shards are not downloaded again',
    );
    expect(transport.registered, _families);
    await tester.pump();
  });

  testWidgets('downloadFailureKeepsSuccessfulBatchBytes', (tester) async {
    final transport = _FakeFontTransport()..failAt = 2;
    final registry = AdminWebFontRegistry(
      manifest: _manifest(),
      fetch: transport.fetch,
      register: transport.register,
      batchSize: 2,
      yieldAfterBatch: false,
    );
    await expectLater(registry.prepare(), throwsA(isA<StateError>()));
    expect(registry.registeredShards, 0);
    expect(registry.downloadedShards, 1);
    transport.failAt = -1;
    await registry.retry();
    expect(registry.isReady, isTrue);
    expect(
      transport.fetched.length,
      4,
      reason: 'the successful first item is not fetched again',
    );
    expect(transport.registerAttempts, _families);
    expect(registry.registeredShards, 3);
    await tester.pump();
  });

  testWidgets('registerFailureReusesDownloadedBytes', (tester) async {
    final transport = _FakeFontTransport()..failRegisterAt = 2;
    final registry = AdminWebFontRegistry(
      manifest: _manifest(),
      fetch: transport.fetch,
      register: transport.register,
      batchSize: 2,
      yieldAfterBatch: false,
    );
    await expectLater(registry.prepare(), throwsA(isA<StateError>()));
    expect(registry.registeredShards, 1);
    expect(registry.downloadedShards, 2);
    transport.failRegisterAt = -1;
    await registry.retry();
    expect(registry.isReady, isTrue);
    expect(
      transport.fetched.length,
      3,
      reason: 'the downloaded failed-register item is not fetched again',
    );
    expect(transport.registerAttempts, <String>[
      _families[0],
      _families[1],
      _families[1],
      _families[2],
    ]);
    expect(registry.registeredShards, 3);
    await tester.pump();
  });
}
