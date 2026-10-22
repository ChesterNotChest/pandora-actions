import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import 'tag_colors.dart';

Future<String?> showTagColorPicker(
  BuildContext context, {
  required String initialHex,
  required String label,
}) => showModalBottomSheet<String>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: AppTheme.colors(context).paper,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
  ),
  builder: (_) => TagColorPicker(initialHex: initialHex, label: label),
);

class TagColorPicker extends StatefulWidget {
  const TagColorPicker({
    super.key,
    required this.initialHex,
    required this.label,
  });
  final String initialHex, label;
  @override
  State<TagColorPicker> createState() => _TagColorPickerState();
}

class _TagColorPickerState extends State<TagColorPicker> {
  late HSVColor _hsv = HSVColor.fromColor(TagColors.parse(widget.initialHex)!);
  late final TextEditingController _hex = TextEditingController(
    text: widget.initialHex.toUpperCase(),
  );
  bool _valid = true;
  String get _value => TagColors.hex(_hsv.toColor());
  void _select(Color color) {
    setState(() {
      _hsv = HSVColor.fromColor(color);
      _hex.text = TagColors.hex(color);
      _valid = true;
    });
  }

  void _sv(double saturation, double value) {
    setState(() {
      _hsv = _hsv
          .withSaturation(saturation.clamp(0.0, 1.0))
          .withValue(value.clamp(0.0, 1.0));
      _hex.text = _value;
      _valid = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.colors(context);
    final chosen = _hsv.toColor();
    final foreground = chosen.computeLuminance() > .179
        ? Colors.black
        : Colors.white;
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * .9,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 12, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '调色盘',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('取消'),
                  ),
                  TextButton(
                    onPressed: _valid
                        ? () => Navigator.pop(context, _value)
                        : null,
                    child: const Text('使用颜色'),
                  ),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Semantics(
                      liveRegion: true,
                      label: '颜色预览 $_value',
                      child: Container(
                        key: const Key('tag-color-preview'),
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: chosen,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.label.trim().isEmpty
                                  ? '标签预览'
                                  : widget.label.trim(),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(color: foreground),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              _value,
                              style: Theme.of(context).textTheme.bodyMedium
                                  ?.copyWith(color: foreground),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    const Text('推荐色卡'),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final value in TagColors.recommended)
                          Semantics(
                            selected: _value == value,
                            label: '推荐颜色 $value',
                            button: true,
                            child: Tooltip(
                              message: value,
                              child: InkWell(
                                borderRadius: BorderRadius.circular(24),
                                onTap: () => _select(TagColors.parse(value)!),
                                child: SizedBox(
                                  width: 48,
                                  height: 48,
                                  child: Center(
                                    child: Container(
                                      width: 32,
                                      height: 32,
                                      decoration: BoxDecoration(
                                        color: TagColors.parse(value),
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: _value == value
                                              ? colors.ink
                                              : colors.ink.withValues(
                                                  alpha: .12,
                                                ),
                                          width: _value == value ? 3 : 1,
                                        ),
                                      ),
                                      child: _value == value
                                          ? PaperIcon(
                                              PaperGlyph.check,
                                              size: 18,
                                              color:
                                                  TagColors.parse(value)!
                                                          .computeLuminance() >
                                                      .179
                                                  ? Colors.black
                                                  : Colors.white,
                                            )
                                          : null,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    const Text('自由选色'),
                    const SizedBox(height: 10),
                    _SaturationValue(hsv: _hsv, onChanged: _sv),
                    const SizedBox(height: 16),
                    Text('色相', style: Theme.of(context).textTheme.bodyMedium),
                    Container(
                      decoration: const BoxDecoration(
                        borderRadius: BorderRadius.all(Radius.circular(24)),
                        gradient: LinearGradient(
                          colors: [
                            Color(0xFFFF0000),
                            Color(0xFFFFFF00),
                            Color(0xFF00FF00),
                            Color(0xFF00FFFF),
                            Color(0xFF0000FF),
                            Color(0xFFFF00FF),
                            Color(0xFFFF0000),
                          ],
                        ),
                      ),
                      child: SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          trackHeight: 24,
                          activeTrackColor: Colors.transparent,
                          inactiveTrackColor: Colors.transparent,
                          thumbColor: colors.surface,
                          overlayColor: colors.ink.withValues(alpha: .12),
                        ),
                        child: Slider(
                          key: const Key('tag-hue-slider'),
                          value: _hsv.hue,
                          min: 0,
                          max: 360,
                          label: '${_hsv.hue.round()}°',
                          semanticFormatterCallback: (v) => '色相 ${v.round()} 度',
                          onChanged: (hue) => setState(() {
                            _hsv = _hsv.withHue(hue);
                            _hex.text = _value;
                            _valid = true;
                          }),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    TextField(
                      key: const Key('tag-picker-hex'),
                      controller: _hex,
                      autocorrect: false,
                      textCapitalization: TextCapitalization.characters,
                      decoration: InputDecoration(
                        labelText: '颜色 HEX',
                        hintText: '#RRGGBB',
                        errorText: _valid ? null : '请输入 #RRGGBB 格式的颜色',
                      ),
                      onChanged: (value) {
                        final color = TagColors.parse(value);
                        setState(() {
                          _valid = color != null;
                          if (color != null) _hsv = HSVColor.fromColor(color);
                        });
                      },
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _hex.dispose();
    super.dispose();
  }
}

class _SaturationValue extends StatelessWidget {
  const _SaturationValue({required this.hsv, required this.onChanged});
  final HSVColor hsv;
  final void Function(double saturation, double value) onChanged;
  @override
  Widget build(BuildContext context) => Focus(
    onKeyEvent: (_, event) {
      if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
        return KeyEventResult.ignored;
      }
      final key = event.logicalKey;
      if (key == LogicalKeyboardKey.arrowLeft) {
        onChanged(hsv.saturation - .02, hsv.value);
      } else if (key == LogicalKeyboardKey.arrowRight) {
        onChanged(hsv.saturation + .02, hsv.value);
      } else if (key == LogicalKeyboardKey.arrowUp) {
        onChanged(hsv.saturation, hsv.value + .02);
      } else if (key == LogicalKeyboardKey.arrowDown) {
        onChanged(hsv.saturation, hsv.value - .02);
      } else {
        return KeyEventResult.ignored;
      }
      return KeyEventResult.handled;
    },
    child: Builder(
      builder: (context) => Semantics(
        label: '饱和度与明度选色区',
        value:
            '饱和度 ${(hsv.saturation * 100).round()}%，明度 ${(hsv.value * 100).round()}%',
        increasedValue:
            '饱和度 ${((hsv.saturation + .02).clamp(0.0, 1.0) * 100).round()}%，明度 ${(hsv.value * 100).round()}%',
        decreasedValue:
            '饱和度 ${((hsv.saturation - .02).clamp(0.0, 1.0) * 100).round()}%，明度 ${(hsv.value * 100).round()}%',
        onIncrease: () => onChanged(hsv.saturation + .02, hsv.value),
        onDecrease: () => onChanged(hsv.saturation - .02, hsv.value),
        child: LayoutBuilder(
          builder: (context, bounds) {
            const height = 160.0;
            void update(Offset position) {
              Focus.of(context).requestFocus();
              onChanged(
                position.dx / bounds.maxWidth,
                1 - position.dy / height,
              );
            }

            return GestureDetector(
              key: const Key('tag-saturation-value'),
              onTapDown: (event) => update(event.localPosition),
              onPanStart: (event) => update(event.localPosition),
              onPanUpdate: (event) => update(event.localPosition),
              child: Container(
                height: height,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: Focus.of(context).hasFocus
                        ? AppTheme.colors(context).ink
                        : AppTheme.colors(context).inkMuted,
                    width: Focus.of(context).hasFocus ? 2 : 1,
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                Colors.white,
                                HSVColor.fromAHSV(1, hsv.hue, 1, 1).toColor(),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const Positioned.fill(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [Colors.transparent, Colors.black],
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        left: (hsv.saturation * (bounds.maxWidth - 24)).clamp(
                          0,
                          bounds.maxWidth - 24,
                        ),
                        top: (1 - hsv.value) * (height - 24),
                        child: Container(
                          width: 22,
                          height: 22,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 3),
                            boxShadow: const [
                              BoxShadow(color: Colors.black54, blurRadius: 3),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    ),
  );
}
