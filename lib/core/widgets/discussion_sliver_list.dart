import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

typedef DiscussionLayoutCorrection =
    void Function(double delta, {required bool insideRow});

/// 双向窗口保留相同条目的布局坐标，前插不把旧屏幕索引当成新位置。
/// 只复用仍在渲染邻域里的行；离屏正文由 Sliver 正常释放。
class DiscussionSliverList extends SliverMultiBoxAdaptorWidget {
  const DiscussionSliverList({
    required this.scope,
    required super.delegate,
    this.onCorrection,
    this.leading = false,
    super.key,
  });

  final Object scope;
  final DiscussionLayoutCorrection? onCorrection;

  /// 原楼层或子贴正文后面还有独立的楼层列表。
  final bool leading;

  @override
  SliverMultiBoxAdaptorElement createElement() =>
      _DiscussionSliverElement(this);

  @override
  RenderSliverList createRenderObject(BuildContext context) =>
      _RenderDiscussionList(
        childManager: context as SliverMultiBoxAdaptorElement,
        onCorrection: onCorrection,
        leading: leading,
      );

  @override
  void updateRenderObject(BuildContext context, RenderSliverList renderObject) {
    (renderObject as _RenderDiscussionList)
      ..onCorrection = onCorrection
      ..leading = leading;
  }
}

class _RenderDiscussionList extends RenderSliverList {
  _RenderDiscussionList({
    required super.childManager,
    required this.onCorrection,
    required this.leading,
  });

  DiscussionLayoutCorrection? onCorrection;
  bool leading;

  RenderBox? _readingRow;
  double? _recycledOffset;
  double _readingOffset = 0;
  double _imageDelta = 0;
  ({RenderBox row, double offset, bool trailing})? _pendingRow;

  void imageResized(RenderBox row, RenderBox image, double oldHeight) {
    if (row != _readingRow || oldHeight <= 0) return;
    // 父行尚未重排，此时仍能读到图片在本行中的旧起点。只补偿
    // 已经越过阅读线的部分，下面的图加载完不能推动眼前的文字。
    final top = image.localToGlobal(Offset.zero, ancestor: row).dy;
    if (!top.isFinite) return;
    final passed = ((_readingOffset - top) / oldHeight).clamp(0.0, 1.0);
    _imageDelta += (image.size.height - oldHeight) * passed;
  }

  ({RenderBox row, double offset, bool trailing})? _rowAt(double start) {
    for (var row = firstChild; row != null; row = childAfter(row)) {
      final offset = childScrollOffset(row);
      if (offset == null || !row.hasSize) continue;
      if (offset > start) break;
      if (offset + row.size.height > start) {
        return (row: row, offset: offset, trailing: false);
      }
      if (leading && row == lastChild) {
        return (row: row, offset: offset + row.size.height, trailing: true);
      }
    }
    return null;
  }

  @override
  void collectGarbage(int leadingGarbage, int trailingGarbage) {
    final row = _readingRow;
    if (row != null && row.parent == this && firstChild != null) {
      // 多图同帧收缩可能把阅读行推到缓存区外。框架此时已有它的
      // 新坐标，回收前只记坐标，不保活组件或图片。
      if (leadingGarbage > 0 &&
          indexOf(row) < indexOf(firstChild!) + leadingGarbage) {
        _recycledOffset = childScrollOffset(row);
      }
      if (trailingGarbage > 0 &&
          indexOf(row) > indexOf(lastChild!) - trailingGarbage) {
        // 前文大幅增高时，后面的行还没重新排版。按最后已布局行
        // 的新底边与下一行的旧起点计算这次平移。
        var next = lastChild!;
        for (var i = 1; i < trailingGarbage; i++) {
          next = childBefore(next)!;
        }
        final previous = childBefore(next);
        final oldStart = childScrollOffset(next);
        final oldRow = childScrollOffset(row);
        if (previous != null && oldStart != null && oldRow != null) {
          final end = childScrollOffset(previous)! + previous.size.height;
          _recycledOffset = oldRow + end - oldStart;
        }
      }
    }
    super.collectGarbage(leadingGarbage, trailingGarbage);
  }

  @override
  void performLayout() {
    // 本帧的 scrollOffset 已包含手指或惯性移动。只抵消同一行之前的
    // 布局高度差，不回放上一帧的滚动位置，也不以 jumpTo 打断惯性。
    final start =
        constraints.scrollOffset +
        constraints.overlap.clamp(0.0, double.infinity);
    final anchor = _pendingRow ?? _rowAt(start);
    _pendingRow = null;
    _recycledOffset = null;
    _readingRow = anchor == null || anchor.trailing ? null : anchor.row;
    _readingOffset = start - (anchor?.offset ?? start);
    _imageDelta = 0;
    try {
      super.performLayout();
    } finally {
      _readingRow = null;
    }
    final correction = geometry?.scrollOffsetCorrection;
    if (correction != null) {
      // 前插时 SliverList 会分多次校正，过程中多行可能都还在零点。
      // 直到布局完整才比较最初选定的行，扣掉框架已经补过的距离。
      if (anchor != null) {
        _pendingRow = (
          row: anchor.row,
          offset: anchor.offset + correction - _imageDelta,
          trailing: anchor.trailing,
        );
      }
      onCorrection?.call(correction, insideRow: _imageDelta.abs() > .5);
      return;
    }
    if (anchor == null) return;
    final attached =
        anchor.row.parent == this &&
        !(anchor.row.parentData! as SliverMultiBoxAdaptorParentData).keptAlive;
    final offset = attached ? childScrollOffset(anchor.row) : _recycledOffset;
    if (offset == null) return;
    final delta =
        offset -
        anchor.offset +
        (anchor.trailing ? anchor.row.size.height : _imageDelta);
    final insideRow = _imageDelta.abs() > .5;
    if (delta.abs() > .5 || insideRow) {
      onCorrection?.call(delta, insideRow: insideRow);
    }
    if (delta.abs() > .5) {
      geometry = SliverGeometry(scrollOffsetCorrection: delta);
    }
  }
}

/// 旧图没有比例，首帧解码后单条长回复内部也可能移动。
class DiscussionImageExtent extends SingleChildRenderObjectWidget {
  const DiscussionImageExtent({required super.child, super.key});

  @override
  RenderProxyBox createRenderObject(BuildContext context) =>
      _RenderDiscussionImageExtent();
}

class _RenderDiscussionImageExtent extends RenderProxyBox {
  @override
  void performLayout() {
    final previous = hasSize ? size : null;
    super.performLayout();
    if (previous == null || previous.height == size.height) return;
    RenderObject row = this;
    while (row.parent != null && row.parent is! RenderSliver) {
      row = row.parent!;
    }
    final list = row.parent;
    if (row is RenderBox && list is _RenderDiscussionList) {
      list.imageResized(row, this, previous.height);
    }
  }
}

class _DiscussionSliverElement extends SliverMultiBoxAdaptorElement {
  _DiscussionSliverElement(DiscussionSliverList super.widget);

  var _preserve = true;

  @override
  void update(covariant DiscussionSliverList newWidget) {
    _preserve = (widget as DiscussionSliverList).scope == newWidget.scope;
    super.update(newWidget);
    _preserve = true;
  }

  @override
  void performRebuild() {
    final offsets = <RenderBox, double>{};
    if (_preserve) {
      for (
        var child = renderObject.firstChild;
        child != null;
        child = renderObject.childAfter(child)
      ) {
        final offset = renderObject.childScrollOffset(child);
        if (offset != null) offsets[child] = offset;
      }
    }
    super.performRebuild();
    for (
      var child = renderObject.firstChild;
      child != null;
      child = renderObject.childAfter(child)
    ) {
      final offset = offsets[child];
      if (offset != null) {
        (child.parentData! as SliverMultiBoxAdaptorParentData).layoutOffset =
            offset;
      }
    }
  }
}
