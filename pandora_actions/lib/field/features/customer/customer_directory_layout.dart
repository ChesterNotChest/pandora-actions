import 'dart:math' as math;

import 'customer_models.dart';

/// Fixed-extent geometry for the directory list: section headers are inserted
/// directly before their first row, so a row at global offset `o` sits at
/// `o * rowExtent + headersBefore(o) * headerExtent`.
final class CustomerDirectoryLayout {
  CustomerDirectoryLayout({
    required this.sections,
    required this.total,
    required this.rowExtent,
    required this.headerExtent,
  });

  final List<CustomerDirectorySection> sections;
  final int total;
  final double rowExtent;
  final double headerExtent;

  int get entryCount => total + sections.length;

  int headerIndex(int sectionIndex) =>
      sections[sectionIndex].firstOffset + sectionIndex;

  double yOfHeader(int sectionIndex) =>
      sections[sectionIndex].firstOffset * rowExtent +
      sectionIndex * headerExtent;

  int _headersUpTo(int offset) {
    var count = 0;
    for (final section in sections) {
      if (section.firstOffset <= offset) {
        count++;
      } else {
        break;
      }
    }
    return count;
  }

  double yOfRow(int offset) =>
      offset * rowExtent + _headersUpTo(offset) * headerExtent;

  /// Whether entry [index] is a header; returns section index or null for row.
  ({int? header, int offset}) entryAt(int index) {
    var headers = 0;
    for (var i = 0; i < sections.length; i++) {
      if (headerIndex(i) <= index) {
        headers = i + 1;
      } else {
        break;
      }
    }
    if (headers > 0 && headerIndex(headers - 1) == index) {
      return (header: headers - 1, offset: -1);
    }
    final offset = index - headers;
    return (header: null, offset: offset);
  }

  double extentOfEntry(int index) {
    final entry = entryAt(index);
    return entry.header != null ? headerExtent : rowExtent;
  }

  double get totalExtent => total * rowExtent + sections.length * headerExtent;

  int sectionIndexAtOffset(int offset) {
    var index = 0;
    for (var i = 0; i < sections.length; i++) {
      if (sections[i].firstOffset <= offset) index = i;
    }
    return index;
  }

  /// Last group's content height (header + its rows), used to size trailing
  /// space so the final header can still be aligned to the top.
  double lastGroupExtent() {
    if (sections.isEmpty) return 0;
    final last = sections.last;
    return headerExtent + last.count * rowExtent;
  }

  ({int first, int last})? visibleOffsets(double top, double bottom) {
    if (total <= 0 || sections.isEmpty) return null;
    var lo = 0;
    var hi = total - 1;
    var first = total;
    while (lo <= hi) {
      final mid = (lo + hi) >> 1;
      if (yOfRow(mid) + rowExtent > top) {
        first = mid;
        hi = mid - 1;
      } else {
        lo = mid + 1;
      }
    }
    if (first >= total) return null;
    lo = 0;
    hi = total - 1;
    var last = -1;
    while (lo <= hi) {
      final mid = (lo + hi) >> 1;
      if (yOfRow(mid) < bottom) {
        last = mid;
        lo = mid + 1;
      } else {
        hi = mid - 1;
      }
    }
    if (last < first) return null;
    return (first: first, last: last);
  }

  double maxScrollExtent(double viewportHeight) {
    final trailing = math.max(
      0.0,
      math.min(viewportHeight, viewportHeight - lastGroupExtent()),
    );
    final content = totalExtent + trailing;
    return math.max(0.0, content - viewportHeight);
  }
}
