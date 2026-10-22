import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/task_status.dart';

void main() {
  test('标签决定颜色，任务状态不再决定主体底色，极端HEX仍有文字对比', () {
    for (final palette in [AppColors.light, AppColors.dark]) {
      for (final status in TaskStatus.values) {
        expect(palette.taskTint(status), palette.tagTint(null));
      }
      expect(palette.tagTint('#FF0000'), isNot(palette.tagTint('#0000FF')));
      for (final hex in [
        '#000000',
        '#FFFFFF',
        '#FF0000',
        '#00FF00',
        '#0000FF',
      ]) {
        final fill = palette.tagTint(hex).computeLuminance(),
            ink = palette.ink.computeLuminance();
        final ratio =
            ((fill > ink ? fill : ink) + 0.05) /
            ((fill < ink ? fill : ink) + 0.05);
        expect(ratio, greaterThanOrEqualTo(4.5), reason: '$hex 的文字对比不足');
      }
    }
  });
}
