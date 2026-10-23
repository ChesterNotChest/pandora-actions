import 'package:flutter/material.dart';

import 'annotation_repository.dart';

/// Read-only labels from the resource response, in selection order.
class TagLabels extends StatelessWidget {
  const TagLabels({super.key, required this.tags});
  final List<TagLabel> tags;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 6,
    children: [
      for (final tag in tags)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: _color(tag.hex).withValues(alpha: .12),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: _color(tag.hex).withValues(alpha: .5)),
          ),
          child: Text.rich(
            TextSpan(
              children: [
                WidgetSpan(
                  alignment: PlaceholderAlignment.middle,
                  child: Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Icon(Icons.circle, size: 10, color: _color(tag.hex)),
                  ),
                ),
                TextSpan(text: tag.content),
              ],
            ),
          ),
        ),
    ],
  );

  static Color _color(String hex) =>
      Color(int.parse('FF${hex.substring(1)}', radix: 16));
}
