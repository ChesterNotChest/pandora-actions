import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/ai/ai_analysis_models.dart';
import 'package:pandora_actions/field/features/ai/ai_keys.dart';
import 'package:pandora_actions/field/features/ai/ai_month.dart';
import 'package:pandora_actions/field/features/ai/ai_section_card.dart';

/// 长条目折叠/展开的真实 Flutter 渲染证据。
///
/// 使用生产 `AiSectionCard`、真实主题与随包 NotoSansSC/MaterialIcons，
/// 只把 PNG 写入工作树 ignored `.cache/ai-report-item-renders/`。
const Key _boundaryKey = Key('ai-report-item-render-boundary');
bool _fontsLoaded = false;

Future<void> _loadFonts() async {
  if (_fontsLoaded) return;
  final ByteData noto = await rootBundle.load('assets/fonts/NotoSansSC-VF.ttf');
  final FontLoader notoLoader = FontLoader('NotoSansSC')
    ..addFont(Future<ByteData>.value(noto));
  await notoLoader.load();

  final ByteData icons = await rootBundle.load(
    'fonts/MaterialIcons-Regular.otf',
  );
  final FontLoader iconLoader = FontLoader('MaterialIcons')
    ..addFont(Future<ByteData>.value(icons));
  await iconLoader.load();
  _fontsLoaded = true;
}

String _repeatText(String unit, int times) =>
    List<String>.filled(times, unit).join();

Directory _outputDirectory() {
  final Directory packageRoot = Directory.current;
  final Directory repoRoot = packageRoot.parent;
  final Directory output = Directory(
    '${repoRoot.path}${Platform.pathSeparator}.cache'
    '${Platform.pathSeparator}ai-report-item-renders',
  )..createSync(recursive: true);
  return output;
}

Future<void> _capture(WidgetTester tester, String name) async {
  final String? path = await tester.runAsync<String>(() async {
    final RenderRepaintBoundary boundary = tester
        .renderObject<RenderRepaintBoundary>(find.byKey(_boundaryKey));
    final ui.Image image = await boundary.toImage(pixelRatio: 2);
    try {
      final ByteData? data = await image.toByteData(
        format: ui.ImageByteFormat.png,
      );
      if (data == null) throw StateError('无法编码 AI 报告条目截图：$name');
      final File file = File(
        '${_outputDirectory().path}${Platform.pathSeparator}$name.png',
      );
      await file.writeAsBytes(data.buffer.asUint8List(), flush: true);
      return file.path;
    } finally {
      image.dispose();
    }
  });
  if (path == null) throw StateError('AI 报告条目截图未完成：$name');
  debugPrint('AI_REPORT_ITEM_CAPTURE $path');
}

Future<void> _pumpFrames(WidgetTester tester) async {
  for (int i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

void main() {
  setUpAll(_loadFonts);

  testWidgets('长条目折叠与展开 PNG 渲染', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final String longItem = _repeatText('这是用于验收的完整分析条目，需要在窄屏中自动换行并保持原文不截断。', 8);
    final AiReport report = AiReport(
      reportDate: const AiDay(2026, 9, 1),
      portrait: '- $longItem\n- 第二条要点',
    );

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        home: Scaffold(
          body: SafeArea(
            child: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: RepaintBoundary(
                  key: _boundaryKey,
                  child: AiSectionCard(
                    section: AiSection.portrait,
                    report: report,
                    expanded: false,
                    onToggle: () {},
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await _pumpFrames(tester);
    expect(tester.takeException(), isNull);
    await _capture(tester, 'ai-report-long-item-collapsed');

    final Finder summary = find.byKey(
      AiKeys.sectionSummary(AiSection.portrait),
    );
    await tester.tap(summary);
    await _pumpFrames(tester);
    expect(tester.takeException(), isNull);
    expect(
      find.descendant(of: summary, matching: find.byType(OverflowText)),
      findsNothing,
    );
    await _capture(tester, 'ai-report-long-item-expanded');

    final Directory output = _outputDirectory();
    expect(
      File(
        '${output.path}${Platform.pathSeparator}ai-report-long-item-collapsed.png',
      ).existsSync(),
      isTrue,
    );
    expect(
      File(
        '${output.path}${Platform.pathSeparator}ai-report-long-item-expanded.png',
      ).existsSync(),
      isTrue,
    );
  });
}
