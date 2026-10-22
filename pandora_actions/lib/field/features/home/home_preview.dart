import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// 测量真实条目高度后展示可容纳前缀；测量树不绘制、不接收输入或语义。
/// 没有滚动容器，计数只基于当前已取集合，不向服务端查询全集。
class HomePreview extends StatefulWidget {
  const HomePreview({super.key, required this.items, this.journal = false});
  final List<Widget> items;
  final bool journal;
  @override
  State<HomePreview> createState() => _HomePreviewState();
}

class _HomePreviewState extends State<HomePreview> {
  final List<GlobalKey> _keys = [];
  List<double> _heights = [];
  bool _scheduled = false;
  void _measure() {
    if (_scheduled) return;
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      if (!mounted) return;
      final heights = _keys
          .map((key) => key.currentContext?.size?.height ?? 0)
          .toList();
      if (!listEquals(heights, _heights)) setState(() => _heights = heights);
    });
  }

  @override
  Widget build(BuildContext context) {
    while (_keys.length < widget.items.length) {
      _keys.add(GlobalKey());
    }
    if (_keys.length > widget.items.length) {
      _keys.removeRange(widget.items.length, _keys.length);
    }
    _measure();
    return LayoutBuilder(
      builder: (context, constraints) {
        final height = constraints.maxHeight;
        final measured =
            _heights.length == widget.items.length &&
            _heights.every((h) => h > 0);
        int count = 0;
        double used = 0;
        final overflow =
            measured && _heights.fold<double>(0, (a, b) => a + b) > height;
        final footer = overflow
            ? math.min(
                height,
                MediaQuery.textScalerOf(context).scale(14) * 1.5 + 8,
              )
            : 0.0;
        if (measured) {
          for (final itemHeight in _heights) {
            if (used + itemHeight > height - footer) break;
            used += itemHeight;
            count++;
          }
        }
        final hidden = widget.items.length - count;
        return Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: ExcludeFocus(
                child: Offstage(
                  offstage: true,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (int i = 0; i < widget.items.length; i++)
                        SizedBox(key: _keys[i], child: widget.items[i]),
                    ],
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: ExcludeFocus(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: ClipRect(
                          child: OverflowBox(
                            alignment: Alignment.topCenter,
                            minHeight: 0,
                            maxHeight: double.infinity,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                for (int i = 0; i < count; i++) widget.items[i],
                                if (count == 0 &&
                                    widget.items.isNotEmpty &&
                                    measured)
                                  widget.items.first,
                              ],
                            ),
                          ),
                        ),
                      ),
                      if (overflow)
                        SizedBox(
                          height: footer,
                          child: Align(
                            alignment: Alignment.bottomCenter,
                            child: Text(
                              widget.journal ? '展开全文' : '+$hidden',
                              key: const Key('home-overflow-label'),
                              maxLines: 1,
                              overflow: TextOverflow.clip,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            // 计数语义由同一测量结果产生；卡片祖先承接唯一展开动作。
            if (overflow)
              Semantics(
                label: widget.journal ? '展开全文' : '另有 $hidden 项未完整显示',
                child: const SizedBox.shrink(),
              ),
          ],
        );
      },
    );
  }
}
