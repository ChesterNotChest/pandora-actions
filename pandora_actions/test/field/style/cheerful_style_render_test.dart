import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import '../task_detail/fakes.dart' as detail;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'style_preview_support.dart';
import 'style_app_support.dart';

import 'package:pandora_actions/field/style/field_visual_style.dart';

void main() {
  for (final name in ['home', 'tasks', 'journal', 'notifications', 'login']) {
    for (final brightness in Brightness.values) {
      testWidgets('classic baseline $name ${brightness.name}', (tester) async {
        final fixture = PreviewFixture();
        addTearDown(fixture.dispose);
        addTearDown(tester.view.reset);
        await pumpPreview(tester, fixture, name, brightness: brightness);
        expect(tester.takeException(), isNull);
        await savePreview(
          tester,
          '$name-${brightness.name}',
          folder: Platform.environment['STYLE_BASELINE'] == '1'
              ? 'baseline'
              : 'classic',
        );
        await tester.pumpWidget(const SizedBox.shrink());
      });
    }
  }
  for (final name in [
    'home',
    'tasks',
    'journal',
    'notifications',
    'login',
    'login-ready',
    'profile',
    'detail',
    'people',
  ]) {
    for (final mode in ['light', 'dark', 'narrow']) {
      testWidgets('cheerful preview $name $mode', (tester) async {
        final fixture = PreviewFixture();
        addTearDown(fixture.dispose);
        addTearDown(tester.view.reset);
        final brightness = mode == 'dark' ? Brightness.dark : Brightness.light;
        await pumpPreview(
          tester,
          fixture,
          name,
          theme: FieldVisualStyle.cheerful.theme(brightness),
          size: mode == 'narrow' ? const Size(320, 844) : const Size(390, 844),
          scale: mode == 'narrow' ? 1.5 : 1,
        );
        expect(tester.takeException(), isNull);
        await savePreview(tester, '$name-$mode');
        await tester.pumpWidget(const SizedBox.shrink());
      });
    }
  }

  for (final entry in routeCases.entries) {
    for (final mode in ['light', 'dark', 'narrow']) {
      testWidgets('actual route ${entry.key} $mode', (tester) async {
        final f = PreviewFixture();
        addTearDown(f.dispose);
        addTearDown(() => resetPreviewView(tester));
        await pumpActualApp(tester, f, entry.value, mode: mode);
        expect(tester.takeException(), isNull, reason: '${entry.key} $mode');
        await savePreview(tester, '${entry.key}-$mode', folder: 'routes');
        await tester.pumpWidget(const SizedBox.shrink());
      });
    }
  }

  testWidgets('classic保持改造前代表页基线', (tester) async {
    addTearDown(tester.view.reset);
    for (final page in ['home', 'tasks', 'journal', 'notifications', 'login']) {
      for (final brightness in Brightness.values) {
        final f = PreviewFixture();
        addTearDown(f.dispose);
        await pumpPreview(tester, f, page, brightness: brightness);
        await savePreview(
          tester,
          '$page-${brightness.name}',
          folder: 'classic',
        );
        final actual = File(
          '../outputs/style-review/classic/$page-${brightness.name}.png',
        ).readAsBytesSync();
        // Font rasterization differs between Windows and Linux. Keep exact
        // pixel checks against the baseline for the rendering host.
        final baselineFolder = Platform.isLinux
            ? 'goldens/classic/linux'
            : 'goldens/classic';
        await tester.runAsync(() async {
          await expectLater(
            actual,
            matchesGoldenFile('$baselineFolder/$page-${brightness.name}.png'),
            reason: page == 'tasks'
                ? 'classic 任务列表保留本次个人置顶与横向筛选提示，其他样式与业务不变'
                : 'classic $page ${brightness.name} 应与 origin/dev 28284678 使用相同数据和字体的渲染一致',
          );
        });
        await tester.pumpWidget(const SizedBox.shrink());
      }
    }
  });
  testWidgets('同类组件在员工端各页面使用统一风格', (tester) async {
    addTearDown(tester.view.reset);
    for (final style in FieldVisualStyle.values) {
      for (final name in [
        'home',
        'tasks',
        'journal',
        'notifications',
        'login-ready',
        'profile',
        'detail',
        'people',
        'task-create',
        'journal-editor',
      ]) {
        final f = PreviewFixture();
        addTearDown(f.dispose);
        await pumpPreview(
          tester,
          f,
          name,
          theme: style.theme(Brightness.light),
        );
        for (final control in [
          find.byType(PaperButton),
          find.byType(TextField),
          find.byType(Chip),
          find.byType(ChoiceChip),
        ]) {
          for (final element in control.evaluate()) {
            final colors = Theme.of(element).extension<AppColors>();
            expect(
              colors,
              style.theme(Brightness.light).extension<AppColors>(),
            );
            expect(
              Theme.of(element).textTheme.bodyMedium!.fontFamily,
              AppTheme.fontFamily,
            );
          }
        }
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      }
    }
  });
  testWidgets('逐页应用新风格且不覆盖标签与权限灰色', (tester) async {
    addTearDown(() => resetPreviewView(tester));
    for (final name in routeCases.values) {
      final f = PreviewFixture();
      addTearDown(f.dispose);
      await pumpActualApp(tester, f, name);
      final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(app.theme!.extension<CheerfulSkin>(), isNotNull);
      expect(
        app.theme!.extension<AppColors>()!.tagTint('#C8E9BC'),
        const Color(0xFFC8E9BC),
      );
      expect(f.sources.assigneeDirectory, same(f.peopleRepo));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });
  testWidgets('深色窄屏大字长内容可读且状态不变', (tester) async {
    addTearDown(() => resetPreviewView(tester));
    for (final mode in ['dark', 'narrow']) {
      for (final name in routeCases.values) {
        final f = PreviewFixture();
        addTearDown(f.dispose);
        f.detailRepo.view = detail.buildView(
          name: '需要完整阅读的长任务标题，保留真实状态与人员信息' * 4,
          detail: '正文内容需要完整阅读，按照项目的文本滚动规则呈现。' * 20,
        );
        final taskState = f.detailRepo.view.status;
        await pumpActualApp(tester, f, name, mode: mode);
        expect(tester.takeException(), isNull);
        expect(f.detailRepo.view.status, taskState);
        final theme = tester.widget<MaterialApp>(find.byType(MaterialApp));
        expect(theme.darkTheme!.extension<CheerfulSkin>(), isNotNull);
        await tester.pumpWidget(const SizedBox.shrink());
      }
    }
  });
  for (final name in [
    'journal-editor',
    'journal-read',
    'journal-picker',
    'home-goals',
    'home-tasks',
    'tags',
    'task-create',
  ]) {
    for (final mode in ['light', 'dark', 'narrow']) {
      testWidgets('secondary $name $mode', (tester) async {
        final f = PreviewFixture();
        addTearDown(f.dispose);
        addTearDown(tester.view.reset);
        await pumpPreview(
          tester,
          f,
          name,
          theme: FieldVisualStyle.cheerful.theme(
            mode == 'dark' ? Brightness.dark : Brightness.light,
          ),
          size: mode == 'narrow' ? const Size(320, 844) : const Size(390, 844),
          scale: mode == 'narrow' ? 1.5 : 1,
        );
        expect(tester.takeException(), isNull);
        await savePreview(tester, '$name-$mode', folder: 'secondary');
        await tester.pumpWidget(const SizedBox.shrink());
      });
    }
  }
}
