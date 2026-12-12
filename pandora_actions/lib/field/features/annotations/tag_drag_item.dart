import 'package:flutter/material.dart';

import 'annotation_repository.dart';

typedef _TagDrag = ({List<TagLabel> source, TagLabel tag});

class TagDragItem extends StatelessWidget {
  const TagDragItem({
    super.key,
    required this.tag,
    required this.selected,
    required this.onReordered,
    required this.child,
  });

  final TagLabel tag;
  final List<TagLabel> selected;
  final ValueChanged<List<TagLabel>>? onReordered;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final reorder = onReordered;
    if (reorder == null || selected.length < 2) return child;
    return DragTarget<_TagDrag>(
      key: ValueKey('tag-drop-${tag.id}'),
      onWillAcceptWithDetails: (details) =>
          identical(details.data.source, selected) && details.data.tag != tag,
      builder: (context, candidates, rejected) => Semantics(
        hint: '长按拖动调整顺序',
        child: LongPressDraggable<_TagDrag>(
          key: ValueKey('tag-drag-${tag.id}'),
          data: (source: selected, tag: tag),
          dragAnchorStrategy: pointerDragAnchorStrategy,
          feedback: Material(
            color: Colors.transparent,
            child: Chip(label: Text(tag.content)),
          ),
          childWhenDragging: Opacity(opacity: .4, child: child),
          child: child,
        ),
      ),
      onAcceptWithDetails: (details) {
        final dragged = details.data.tag;
        final from = selected.indexOf(dragged);
        final to = selected.indexOf(tag);
        if (from == to) return;
        final result = selected.toList();
        result.removeAt(from);
        result.insert(to, dragged);
        reorder(result);
      },
    );
  }
}
