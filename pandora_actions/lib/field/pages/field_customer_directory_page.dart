import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/ui/cheerful_art.dart';
import '../../core/ui/field_page_frame.dart';
import '../../core/ui/page_header.dart';
import '../../core/ui/paper_card.dart';
import '../../core/ui/paper_icon.dart';
import '../features/customer/customer_directory_controller.dart';
import '../features/customer/customer_directory_layout.dart';
import '../features/customer/customer_models.dart';

/// Lazy alphabet-grouped customer directory page.
class FieldCustomerDirectoryPage extends StatefulWidget {
  const FieldCustomerDirectoryPage({
    super.key,
    required this.controller,
    required this.onOpenCustomer,
    this.onCreateCustomer,
  });

  final CustomerDirectoryController controller;
  final ValueChanged<int> onOpenCustomer;
  final VoidCallback? onCreateCustomer;

  @override
  State<FieldCustomerDirectoryPage> createState() =>
      _FieldCustomerDirectoryPageState();
}

class _FieldCustomerDirectoryPageState
    extends State<FieldCustomerDirectoryPage> {
  final ScrollController _scroll = ScrollController();
  final TextEditingController _search = TextEditingController();
  String? _previewKey;
  String _lastKeyword = '';
  int _appliedSerial = -1;
  int _scrollApplyRetries = 0;
  CustomerDirectoryLayout? _layout;

  @override
  void initState() {
    super.initState();
    _search.text = widget.controller.keyword;
    _lastKeyword = widget.controller.keyword;
    _search.addListener(_onSearchTextChanged);
    _scroll.addListener(_onScroll);
    widget.controller.addListener(_onControllerChanged);
    unawaited(widget.controller.loadInitial());
  }

  @override
  void didUpdateWidget(FieldCustomerDirectoryPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller == widget.controller) return;
    oldWidget.controller.removeListener(_onControllerChanged);
    widget.controller.addListener(_onControllerChanged);
    _lastKeyword = widget.controller.keyword;
    _search.text = widget.controller.keyword;
    _previewKey = null;
    _appliedSerial = -1;
    if (!widget.controller.hasSnapshot &&
        !widget.controller.loadingInitial &&
        widget.controller.error == null &&
        !widget.controller.accessDenied) {
      unawaited(widget.controller.loadInitial());
    } else {
      _scheduleAfterFrame();
    }
  }

  void _onSearchTextChanged() {
    if (mounted) setState(() {});
  }

  void _onControllerChanged() {
    if (!mounted) return;
    final controller = widget.controller;
    if (controller.keyword != _lastKeyword) {
      _lastKeyword = controller.keyword;
      _search.value = TextEditingValue(
        text: controller.keyword,
        selection: TextSelection.collapsed(offset: controller.keyword.length),
      );
    }
    if (_previewKey != null &&
        (controller.accessDenied ||
            controller.manualRefreshRequired ||
            controller.sections.isEmpty)) {
      _previewKey = null;
    }
    setState(() {});
    _scheduleAfterFrame();
  }

  void _scheduleAfterFrame() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _applyPendingScroll();
      _reportVisible();
    });
  }

  void _applyPendingScroll() {
    final controller = widget.controller;
    final layout = _layout;
    final offset = controller.pendingScrollOffset;
    if (offset == null ||
        layout == null ||
        controller.sections.isEmpty ||
        controller.pendingScrollSerial == _appliedSerial) {
      return;
    }
    if (!_scroll.hasClients) return;
    final sectionIndex = layout.sectionIndexAtOffset(offset);
    final target = layout.yOfHeader(sectionIndex);
    final max = _scroll.position.maxScrollExtent;
    final clamped = target.clamp(0.0, math.max(0.0, max)).toDouble();
    _scroll.jumpTo(clamped);
    if ((clamped - target).abs() > 0.5 && _scrollApplyRetries < 5) {
      _scrollApplyRetries++;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _applyPendingScroll();
        _reportVisible();
      });
      WidgetsBinding.instance.scheduleFrame();
      return;
    }
    _scrollApplyRetries = 0;
    _appliedSerial = controller.pendingScrollSerial;
  }

  void _reportVisible() {
    if (!mounted) return;
    final controller = widget.controller;
    final layout = _layout;
    if (layout == null || !_scroll.hasClients || controller.total == 0) return;
    final range = layout.visibleOffsets(
      _scroll.offset,
      _scroll.offset + _scroll.position.viewportDimension,
    );
    if (range == null) return;
    controller.updateVisibleOffset(range.first);
    controller.loadVisibleOffsets(range.first, range.last);
  }

  void _onScroll() {
    if (!mounted) return;
    final controller = widget.controller;
    final layout = _layout;
    if (layout == null || !_scroll.hasClients || controller.total == 0) return;
    final range = layout.visibleOffsets(
      _scroll.offset,
      _scroll.offset + _scroll.position.viewportDimension,
    );
    if (range == null) return;
    controller.updateVisibleOffset(range.first);
    controller.loadVisibleOffsets(range.first, range.last);
  }

  void _setPreview(String? key) {
    if (_previewKey == key || !mounted) return;
    setState(() => _previewKey = key);
  }

  void _commitIndex(String key) {
    final controller = widget.controller;
    if (!controller.isEnabled(key)) return;
    _setPreview(null);
    unawaited(controller.jumpToGroup(key));
  }

  void _submitSearch(String value) {
    unawaited(widget.controller.search(value));
  }

  void _clearSearch() {
    _search.clear();
    unawaited(widget.controller.search(''));
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    return FieldPageFrame(
      artMotif: CheerfulMotif.portrait,
      header: PageHeader(
        contextLabel: '客户',
        showBack: Navigator.of(context).canPop(),
        actions: [
          if (widget.onCreateCustomer != null)
            HeaderAction(
              glyph: PaperGlyph.plus,
              semanticLabel: '新建客户',
              tooltip: '新建客户',
              onPressed: widget.onCreateCustomer,
            ),
        ],
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _search,
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      labelText: '搜索客户名称',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _search.text.isEmpty
                          ? null
                          : IconButton(
                              tooltip: '清空搜索',
                              icon: const Icon(Icons.clear),
                              onPressed: _clearSearch,
                            ),
                      errorText: controller.keywordError,
                    ),
                    onSubmitted: _submitSearch,
                  ),
                ),
                const SizedBox(width: 8),
                DropdownButton<String>(
                  value: controller.customerType ?? '',
                  onChanged: (value) => unawaited(
                    controller.selectCustomerType(
                      value == null || value.isEmpty ? null : value,
                    ),
                  ),
                  items: const [
                    DropdownMenuItem(value: '', child: Text('全部')),
                    DropdownMenuItem(value: 'PERSONAL', child: Text('个人')),
                    DropdownMenuItem(value: 'ENTERPRISE', child: Text('企业')),
                  ],
                ),
              ],
            ),
          ),
          if (controller.error != null &&
              controller.hasSnapshot &&
              !controller.accessDenied &&
              !controller.manualRefreshRequired)
            Center(
              child: TextButton(
                onPressed: () => unawaited(controller.retry()),
                child: const Text('客户读取失败，重试'),
              ),
            ),
          if (controller.manualRefreshRequired)
            Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('目录位置已变化，请'),
                  TextButton(
                    onPressed: () => unawaited(controller.manualRefresh()),
                    child: const Text('手动刷新'),
                  ),
                ],
              ),
            ),
          Expanded(child: _buildBody(context, controller)),
        ],
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    CustomerDirectoryController controller,
  ) {
    if (controller.accessDenied) {
      return const Center(child: Text('客户访问权限已失效'));
    }
    if (controller.loadingInitial && !controller.hasSnapshot) {
      return const Center(child: CircularProgressIndicator());
    }
    if (controller.manualRefreshRequired) {
      return const SizedBox.shrink();
    }
    if (!controller.hasSnapshot) {
      if (controller.error != null) {
        return Center(
          child: TextButton(
            onPressed: () => unawaited(controller.retry()),
            child: const Text('客户读取失败，重试'),
          ),
        );
      }
      return const Center(child: CircularProgressIndicator());
    }
    if (controller.sections.isEmpty) {
      return Center(child: Text(controller.keyword.isEmpty ? '暂无客户' : '无匹配客户'));
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final textScale = MediaQuery.textScalerOf(context).scale(1.0);
        final scaled = textScale.clamp(1.0, 1.5);
        final rowExtent = 80 * scaled;
        final headerExtent = 36 * scaled;
        final layout = CustomerDirectoryLayout(
          sections: controller.sections,
          total: controller.total,
          rowExtent: rowExtent,
          headerExtent: headerExtent,
        );
        _layout = layout;
        _scheduleAfterFrame();
        final compact = constraints.maxHeight < 27 * 15 + 8 || textScale > 1.5;
        final trailing = math.max(
          0.0,
          math.min(
            constraints.maxHeight,
            constraints.maxHeight - layout.lastGroupExtent(),
          ),
        );
        final footerItems = trailing > 0 ? 1 : 0;
        final list = NotificationListener<ScrollMetricsNotification>(
          onNotification: (_) {
            _reportVisible();
            return false;
          },
          child: ListView.builder(
            controller: _scroll,
            itemCount: layout.entryCount + footerItems,
            itemExtentBuilder: (index, _) {
              if (index >= layout.entryCount) return trailing;
              return layout.extentOfEntry(index);
            },
            itemBuilder: (context, index) {
              if (index >= layout.entryCount) {
                return SizedBox(
                  key: const ValueKey('directory-tail'),
                  height: trailing,
                );
              }
              return _buildEntry(context, controller, layout, index);
            },
          ),
        );
        return Stack(
          children: [
            Row(
              children: [
                Expanded(child: list),
                SizedBox(
                  width: compact ? 44 : 36,
                  child: compact
                      ? _CompactIndex(
                          enabledKeys: {
                            for (final section in controller.sections)
                              section.key,
                          },
                          activeKey: controller.currentGroupKey,
                          onCommit: _commitIndex,
                        )
                      : _AlphabetIndex(
                          enabledKeys: {
                            for (final section in controller.sections)
                              section.key,
                          },
                          activeKey: controller.currentGroupKey,
                          previewKey: _previewKey,
                          onPreview: _setPreview,
                          onCommit: _commitIndex,
                        ),
                ),
              ],
            ),
            if (_previewKey != null)
              Positioned.fill(
                child: IgnorePointer(
                  child: Center(
                    child: Container(
                      key: const ValueKey('directory-index-preview'),
                      width: 64,
                      height: 64,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.primary,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text(
                        _previewKey!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onPrimary,
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildEntry(
    BuildContext context,
    CustomerDirectoryController controller,
    CustomerDirectoryLayout layout,
    int index,
  ) {
    final entry = layout.entryAt(index);
    if (entry.header != null) {
      final section = layout.sections[entry.header!];
      return SizedBox(
        key: ValueKey('directory-section-${section.key}'),
        height: layout.headerExtent,
        child: Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: const EdgeInsets.only(left: 16),
            child: Text(
              section.key,
              style: Theme.of(context).textTheme.titleSmall
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
          ),
        ),
      );
    }
    final offset = entry.offset;
    final customer = controller.itemAt(offset);
    if (customer == null) {
      return SizedBox(
        key: ValueKey('directory-placeholder-$offset'),
        height: layout.rowExtent,
        child: const SizedBox.shrink(),
      );
    }
    final phone = customer.contact?.value?.contactPhone;
    final typeLabel = customer.type == CustomerType.enterprise ? '企业' : '个人';
    return SizedBox(
      height: layout.rowExtent,
      child: Padding(
        key: ValueKey(customer.id),
        padding: const EdgeInsets.fromLTRB(12, 0, 4, 8),
        child: Semantics(
          container: true,
          button: true,
          label: customer.name,
          excludeSemantics: true,
          onTap: () => widget.onOpenCustomer(customer.id),
          child: PaperCard(
            padding: EdgeInsets.zero,
            child: Material(
              type: MaterialType.transparency,
              child: ListTile(
                dense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                title: Text(
                  customer.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  [
                    typeLabel,
                    if (phone != null && phone.isNotEmpty) phone,
                  ].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: const PaperIcon(PaperGlyph.chevronRight),
                onTap: () => widget.onOpenCustomer(customer.id),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    _search.removeListener(_onSearchTextChanged);
    _scroll.removeListener(_onScroll);
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }
}

class _AlphabetIndex extends StatefulWidget {
  const _AlphabetIndex({
    required this.enabledKeys,
    required this.activeKey,
    required this.previewKey,
    required this.onPreview,
    required this.onCommit,
  });

  final Set<String> enabledKeys;
  final String? activeKey;
  final String? previewKey;
  final ValueChanged<String?> onPreview;
  final ValueChanged<String> onCommit;

  @override
  State<_AlphabetIndex> createState() => _AlphabetIndexState();
}

class _AlphabetIndexState extends State<_AlphabetIndex> {
  String? _candidate;

  void _updateCandidate(double dy, double top, double itemHeight) {
    final index = ((dy - top) / itemHeight).floor().clamp(
      0,
      CustomerDirectoryController.allKeys.length - 1,
    );
    final key = CustomerDirectoryController.allKeys[index];
    if (_candidate == key) return;
    setState(() => _candidate = key);
    widget.onPreview(key);
  }

  @override
  Widget build(BuildContext context) {
    final keys = CustomerDirectoryController.allKeys.split('');
    return LayoutBuilder(
      builder: (context, constraints) {
        final height = constraints.maxHeight;
        final itemHeight = math.min(24.0, math.max(8.0, (height - 8) / 27));
        final totalHeight = itemHeight * 27;
        final top = (height - totalHeight) / 2;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onVerticalDragStart: (details) =>
              _updateCandidate(details.localPosition.dy, top, itemHeight),
          onVerticalDragUpdate: (details) =>
              _updateCandidate(details.localPosition.dy, top, itemHeight),
          onVerticalDragEnd: (_) {
            final key = _candidate;
            if (mounted) {
              setState(() => _candidate = null);
            }
            widget.onPreview(null);
            if (key != null && widget.enabledKeys.contains(key)) {
              widget.onCommit(key);
            }
          },
          onVerticalDragCancel: () {
            if (mounted) setState(() => _candidate = null);
            widget.onPreview(null);
          },
          child: Center(
            child: SizedBox(
              width: 36,
              height: totalHeight,
              child: Column(
                children: [
                  for (final key in keys)
                    SizedBox(
                      width: 36,
                      height: itemHeight,
                      child: _IndexKey(
                        key: ValueKey('directory-index-$key'),
                        label: key,
                        enabled: widget.enabledKeys.contains(key),
                        active: widget.activeKey == key || _candidate == key,
                        onTap: () {
                          setState(() => _candidate = null);
                          widget.onPreview(null);
                          if (widget.enabledKeys.contains(key)) {
                            widget.onCommit(key);
                          }
                        },
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _IndexKey extends StatelessWidget {
  const _IndexKey({
    super.key,
    required this.label,
    required this.enabled,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool enabled;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = !enabled
        ? scheme.onSurface.withValues(alpha: 0.28)
        : active
        ? scheme.primary
        : scheme.onSurface.withValues(alpha: 0.72);
    return Semantics(
      container: true,
      button: true,
      enabled: enabled,
      selected: active,
      label: label,
      excludeSemantics: true,
      onTap: enabled ? onTap : null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? onTap : null,
        child: Center(
          child: Container(
            width: 20,
            height: 20,
            alignment: Alignment.center,
            decoration: active && enabled
                ? BoxDecoration(
                    color: scheme.primary.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(6),
                  )
                : null,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 11,
                height: 1,
                color: color,
                fontWeight: active && enabled
                    ? FontWeight.bold
                    : FontWeight.w500,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CompactIndex extends StatelessWidget {
  const _CompactIndex({
    required this.enabledKeys,
    required this.activeKey,
    required this.onCommit,
  });

  final Set<String> enabledKeys;
  final String? activeKey;
  final ValueChanged<String> onCommit;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: IconButton(
        tooltip: '字母索引',
        icon: const Icon(Icons.sort_by_alpha),
        onPressed: () => _showPanel(context),
      ),
    );
  }

  Future<void> _showPanel(BuildContext context) async {
    final keys = CustomerDirectoryController.allKeys.split('');
    await showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Wrap(
              spacing: 2,
              runSpacing: 2,
              children: [
                for (final key in keys)
                  Builder(
                    builder: (context) {
                      final enabled = enabledKeys.contains(key);
                      return TextButton(
                        key: ValueKey('directory-panel-$key'),
                        onPressed: enabled
                            ? () {
                                Navigator.of(sheetContext).pop();
                                onCommit(key);
                              }
                            : null,
                        style: TextButton.styleFrom(
                          minimumSize: const Size(38, 34),
                          padding: EdgeInsets.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          visualDensity: VisualDensity.compact,
                        ),
                        child: Text(
                          key,
                          style: TextStyle(
                            fontWeight: activeKey == key
                                ? FontWeight.bold
                                : FontWeight.normal,
                          ),
                        ),
                      );
                    },
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
