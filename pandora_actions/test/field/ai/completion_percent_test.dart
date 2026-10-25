import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/ai/completion_percent.dart';

void main() {
  test('sharedIntegerRuleRoundsToNearestInt', () {
    expect(completionPercent(1, 3), 33);
    expect(completionPercent(2, 3), 67);
    expect(completionPercent(3, 3), 100);
    expect(completionPercent(0, 3), 0);
    expect(completionPercent(0, 0), isNull);
    expect(completionPercent(5, 3), 100);
  });
}
