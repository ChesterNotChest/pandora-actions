import 'package:flutter/widgets.dart';

/// Optional presentation density. Absence preserves the shared component defaults.
@immutable
class PaperDensity {
  const PaperDensity({
    this.controlHeight = 28,
    this.minTouchTarget = 44,
    this.denseFields = true,
  });
  final double controlHeight;
  final double minTouchTarget;
  final bool denseFields;
}

class PaperDensityScope extends InheritedWidget {
  const PaperDensityScope({
    super.key,
    required this.density,
    required super.child,
  });
  final PaperDensity density;
  static PaperDensity? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PaperDensityScope>()?.density;
  @override
  bool updateShouldNotify(PaperDensityScope oldWidget) =>
      density != oldWidget.density;
}
