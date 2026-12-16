import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:wenyousite_mobile/core/widgets/reading_text_anchor.dart';

/// 只属于当前页面的阅读锚点；编号用于显示，ID 和条目内偏移用于恢复。
class ReadingBookmark {
  const ReadingBookmark({
    required this.id,
    required this.number,
    required this.offset,
    required this.scope,
    this.textAnchor,
  });

  final String id;
  final int? number;
  final double offset;
  final Object? scope;
  final ReadingTextAnchor? textAnchor;
}

typedef ReadingAnchorInfo = ({String label, String? id, int? number});

/// 只追踪已布局的阅读行。普通滚动只找最靠近阅读线的行，
/// 仅在需要精确恢复时为这一行采集字符坐标。
class ReadingBookmarks {
  ReadingBookmarks(this.scrollController, this.pinnedHeaderKey);
  final ScrollController scrollController;
  final GlobalKey? pinnedHeaderKey;
  final _anchors = <RenderBox, ReadingAnchorInfo>{};
  final _textAnchors = ReadingTextAnchors();
  ReadingBookmark? visible;

  void register(RenderBox box, ReadingAnchorInfo info) => _anchors[box] = info;
  void unregister(RenderBox box) => _anchors.remove(box);
  void clear() {
    _anchors.clear();
    visible = null;
  }

  bool isEntryVisible(GlobalKey key) {
    if (!scrollController.hasClients) return true;
    final entry = key.currentContext?.findRenderObject();
    final view = scrollController.position.context.notificationContext
        ?.findRenderObject();
    if (entry is! RenderBox ||
        !entry.attached ||
        !entry.hasSize ||
        !_hasLiveScrollGeometry(entry)) {
      return false;
    }
    if (view is! RenderBox || !view.hasSize) return true;
    final top = view.localToGlobal(Offset.zero).dy;
    final y = entry.localToGlobal(Offset.zero).dy;
    return y < top + view.size.height && y + entry.size.height > top;
  }

  double? adjustment(ReadingBookmark bookmark) {
    for (final entry in _anchors.entries) {
      if (entry.value.id != bookmark.id) continue;
      final box = entry.key;
      if (!box.attached || !box.hasSize || !_hasLiveScrollGeometry(box)) {
        continue;
      }
      final viewport = RenderAbstractViewport.maybeOf(box);
      if (viewport == null) return null;
      final delta =
          box.localToGlobal(Offset.zero, ancestor: viewport).dy +
          _offsetInBox(box, bookmark);
      return delta;
    }
    return null;
  }

  double _offsetInBox(RenderBox box, ReadingBookmark bookmark) =>
      bookmark.textAnchor == null
      ? bookmark.offset
      : _textAnchors.offset(box, bookmark.textAnchor!) ?? bookmark.offset;

  double? offsetForBookmark(ReadingBookmark? bookmark) {
    if (bookmark == null) return null;
    for (final entry in _anchors.entries) {
      if (entry.value.id == bookmark.id &&
          entry.key.attached &&
          entry.key.hasSize &&
          _hasLiveScrollGeometry(entry.key)) {
        return _offsetInBox(entry.key, bookmark);
      }
    }
    return bookmark.offset;
  }

  String update(Object? scope, {bool includeText = true}) {
    visible = null;
    final view = scrollController.position.context.notificationContext
        ?.findRenderObject();
    if (view is! RenderBox || !view.hasSize) return '阅读位置';
    final viewportTop = view.localToGlobal(Offset.zero).dy;
    var top = viewportTop;
    final bottom = top + view.size.height;
    final header = pinnedHeaderKey?.currentContext?.findRenderObject();
    if (header is RenderBox && header.hasSize && header.attached) {
      final headerTop = header.localToGlobal(Offset.zero).dy;
      if ((headerTop - top).abs() <= 1) top += header.size.height;
    }
    var nearest = double.infinity;
    MapEntry<RenderBox, ReadingAnchorInfo>? selected;
    var offset = 0.0;
    for (final entry in _anchors.entries) {
      final box = entry.key;
      if (!box.attached || !box.hasSize || !_hasLiveScrollGeometry(box)) {
        continue;
      }
      final y = box.localToGlobal(Offset.zero).dy;
      if (!y.isFinite || y + box.size.height <= top || y >= bottom) continue;
      final distance = y <= top ? 0.0 : y - top;
      if (distance < nearest) {
        nearest = distance;
        selected = entry;
        offset = viewportTop - y;
        if (distance == 0) break;
      }
    }
    visible = selected == null || selected.value.id == null
        ? null
        : ReadingBookmark(
            id: selected.value.id!,
            number: selected.value.number,
            offset: offset,
            scope: scope,
            textAnchor: includeText
                ? _textAnchors.capture(
                    selected.key,
                    readingTop: top,
                    viewportTop: viewportTop,
                    viewportBottom: bottom,
                  )
                : null,
          );
    return selected?.value.label ?? '阅读位置';
  }

  static bool _hasLiveScrollGeometry(RenderObject target) {
    RenderObject child = target;
    while (child.parent != null) {
      final parent = child.parent!;
      final data = child.parentData;
      if (data is SliverMultiBoxAdaptorParentData && data.keptAlive) {
        return false;
      }
      if (parent is RenderSliver && parent.childScrollOffset(child) == null) {
        return false;
      }
      if (parent is RenderAbstractViewport) return true;
      child = parent;
    }
    return false;
  }
}
