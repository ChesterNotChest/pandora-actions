import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Raw tag colors. Task backgrounds continue to use AppColors.tagTint.
abstract final class TagColors {
  static const recommended = <String>[
    '#D98B83',
    '#E5A76F',
    '#D9B85F',
    '#A9B96C',
    '#7FA787',
    '#65A69B',
    '#6AAAB5',
    '#7299C4',
    '#8D8CC2',
    '#AF8DBC',
    '#C28EAC',
    '#BA8F85',
    '#C85E57',
    '#CF8543',
    '#B39835',
    '#789340',
    '#46856B',
    '#308C87',
    '#3E869F',
    '#4F73A9',
    '#7063A8',
    '#935F9A',
    '#AB5C82',
    '#8C6C63',
  ];

  static Color? parse(String hex) => RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(hex)
      ? Color(0xFF000000 | int.parse(hex.substring(1), radix: 16))
      : null;

  static String hex(Color color) =>
      '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

  /// D65 CIELAB coordinates, used only to rank suggested raw colors.
  static List<double> _lab(Color color) {
    double linear(double v) =>
        v <= .04045 ? v / 12.92 : math.pow((v + .055) / 1.055, 2.4).toDouble();
    final r = linear(color.r), g = linear(color.g), b = linear(color.b);
    double f(double t) => t > 216 / 24389
        ? math.pow(t, 1 / 3).toDouble()
        : (24389 / 27 * t + 16) / 116;
    final x = f((.4124564 * r + .3575761 * g + .1804375 * b) / .95047);
    final y = f(.2126729 * r + .7151522 * g + .0721750 * b);
    final z = f((.0193339 * r + .1191920 * g + .9503041 * b) / 1.08883);
    return [116 * y - 16, 500 * (x - y), 200 * (y - z)];
  }

  static double _squaredDistance(List<double> a, List<double> b) =>
      List.generate(
        3,
        (i) => math.pow(a[i] - b[i], 2).toDouble(),
      ).reduce((a, b) => a + b);

  static double distance(String a, String b) =>
      math.sqrt(_squaredDistance(_lab(parse(a)!), _lab(parse(b)!)));

  static String suggest(Iterable<String> existing, {math.Random? random}) {
    final rng = random ?? math.Random();
    final candidates =
        List.generate(
            320,
            (_) => hex(
              HSVColor.fromAHSV(
                1,
                rng.nextDouble() * 360,
                .38 + rng.nextDouble() * .4,
                .65 + rng.nextDouble() * .3,
              ).toColor(),
            ),
          )
          ..addAll(recommended)
          ..shuffle(rng);
    return mostDistinct(existing, candidates);
  }

  /// Maximize the nearest-neighbor distance over a finite candidate set.
  /// Exact matches are excluded; there is deliberately no server uniqueness rule.
  static String mostDistinct(
    Iterable<String> existing,
    Iterable<String> candidates,
  ) {
    final used = existing
        .where((s) => parse(s) != null)
        .map((s) => s.toUpperCase())
        .toSet();
    final labs = used.map((s) => _lab(parse(s)!)).toList();
    String? best;
    double bestDistance = -1;
    for (final candidate in candidates) {
      final value = candidate.toUpperCase();
      final color = parse(value);
      if (color == null || used.contains(value)) continue;
      final lab = _lab(color);
      var nearest = double.infinity;
      for (final other in labs) {
        nearest = math.min(nearest, _squaredDistance(lab, other));
        if (nearest <= bestDistance) break;
      }
      if (nearest > bestDistance) {
        best = value;
        bestDistance = nearest;
      }
      if (labs.isEmpty) break;
    }
    if (best != null) return best;
    // Finite candidates were all occupied. Find a free exact HEX if one exists.
    // At most used.length + 1 probes are necessary unless the whole RGB space is occupied.
    final start =
        candidates.map(parse).whereType<Color>().firstOrNull?.toARGB32() ??
        0xFF80A8D0;
    for (var i = 0; i <= math.min(used.length, 0xFFFFFF); i++) {
      final value = hex(Color(0xFF000000 | ((start + i) & 0xFFFFFF)));
      if (!used.contains(value)) return value;
    }
    return '#80A8D0';
  }
}
