import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_day_marker.dart';

void main() {
  testWidgets('markerOnlyDrawsFillAndTodayBorder', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: const Scaffold(
          body: Center(
            child: JournalDayMarker(
              day: DateTime(2026, 10, 5),
              hasJournal: true,
              isToday: true,
            ),
          ),
        ),
      ),
    );

    final Finder marker = find.byType(JournalDayMarker);
    expect(marker, findsOneWidget);
    expect(
      find.descendant(of: marker, matching: find.byType(Container)),
      findsNothing,
    );
    final DecoratedBox box = tester.widget<DecoratedBox>(
      find.descendant(of: marker, matching: find.byType(DecoratedBox)),
    );
    final BoxDecoration decoration = box.decoration as BoxDecoration;
    final AppColors colors = AppTheme.colors(
      tester.element(find.byType(Scaffold)),
    );
    expect(decoration.shape, BoxShape.circle);
    expect(decoration.color, colors.mint);
    expect(decoration.border, isNotNull);
    expect(
      find.descendant(of: marker, matching: find.text('5')),
      findsOneWidget,
    );
  });
}
