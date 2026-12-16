import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:wenyousite_mobile/core/widgets/reading_bookmarks.dart';
import 'package:wenyousite_mobile/core/widgets/reading_markdown_cache.dart';
import 'package:wenyousite_mobile/core/widgets/reading_progress_mapping.dart';
import 'package:wenyousite_mobile/core/widgets/reading_scroll_spec.dart';
import 'package:wenyousite_mobile/core/widgets/reading_scroll_velocity_tracker.dart';
import 'package:wenyousite_mobile/core/widgets/reading_scroll_visibility.dart';

export 'package:wenyousite_mobile/core/widgets/reading_bookmarks.dart'
    show ReadingBookmark;

/// 页面持有，滚动控制器的生命周期仍归页面；不保存跨页面阅读进度。
class ReadingQuickScrollController extends ChangeNotifier {
  ReadingQuickScrollController({
    required this.scrollController,
    required this.onUserNavigation,
    this.pinnedHeaderKey,
  }) {
    scrollController.addListener(_onScroll);
    _visibility.addListener(scheduleSnapshot);
  }

  final ScrollController scrollController;
  final VoidCallback onUserNavigation;
  final GlobalKey? pinnedHeaderKey;
  final markdownCache = ReadingMarkdownCache();
  late final _bookmarks = ReadingBookmarks(scrollController, pinnedHeaderKey);
  double? _snapshotPixels;
  ReadingBookmark? _pendingBookmark;
  Object? _scope;
  Object? _contentRevision;
  double? _measuredMax;
  bool _disposed = false;
  bool _snapshotScheduled = false;
  bool _moveScheduled = false;
  bool _enabled = false;
  bool _presentationActive = true;
  bool _accessible = false;
  bool _fingerScrolling = false;
  double? _travel;
  double _samplePosition = 0;
  final _velocity = ReadingScrollVelocityTracker(
    window: const Duration(milliseconds: ReadingScrollSpec.sampleWindowMs),
    minimumDuration: const Duration(
      milliseconds: ReadingScrollSpec.minimumSampleDurationMs,
    ),
    minimumDistance: ReadingScrollSpec.minimumSameDirectionDistance,
    minimumVelocity: ReadingScrollSpec.minimumAverageVelocity,
    viewportVelocityFactor: ReadingScrollSpec.minimumViewportVelocityFactor,
  );
  final _visibility = ReadingScrollVisibility(
    expandedHold: const Duration(
      milliseconds: ReadingScrollSpec.expandedHoldMs,
    ),
    collapseDuration: const Duration(
      milliseconds: ReadingScrollSpec.collapseDurationMs,
    ),
    collapsedHold: const Duration(
      milliseconds: ReadingScrollSpec.collapsedHoldMs,
    ),
    slowReadHold: const Duration(
      milliseconds: ReadingScrollSpec.slowReadHoldMs,
    ),
  );
  bool _dragging = false;
  bool _dragHasInput = false;
  bool _followingEnd = false;
  final _progress = ReadingProgressMapping();
  bool _applyingMove = false;
  bool _restoring = false;
  bool _relativeMove = false;
  double _dragMin = 0;
  double _dragMax = 0;
  double? _pendingOffset;
  int _epoch = 0;
  String _location = '阅读位置';
  bool? _failedEdge;

  bool get isOpen => _visibility.expanded;
  bool get isVisible => _visibility.visible;
  int get resetRevision => _visibility.resetRevision;
  bool get enabled => _enabled && _presentationActive;
  bool get isDragging => _dragging;
  bool get isFollowingEnd => _dragging && _followingEnd;
  double get fraction => _progress.fraction;
  String get location => _location;
  ReadingBookmark? get visibleBookmark => _bookmarks.visible;
  Object? get scope => _scope;

  /// 列表校正像素坐标时不发 ScrollUpdate；预取只跟随真实阅读位移。
  double get scrollTravel => _travel ?? scrollController.position.pixels;
  bool get edgeFailed => _failedEdge != null;
  bool get canScroll =>
      !_disposed &&
      scrollController.hasClients &&
      scrollController.position.hasContentDimensions &&
      scrollController.position.maxScrollExtent >
          scrollController.position.minScrollExtent;

  /// 在页面 build 中同步，子控件随该次 build 更新，不能在此发通知。
  void synchronize({
    required Object scope,
    required bool enabled,
    Object? contentRevision,
    bool hasBefore = false,
    bool hasAfter = false,
  }) {
    if (_scope != scope || _contentRevision != contentRevision) {
      markdownCache.clear();
    }
    if (_scope != scope || !enabled) {
      _cancelMovement();
      _velocity.reset();
      _fingerScrolling = false;
      _visibility.reset();
      _location = '阅读位置';
      _progress.fraction = 0;
      _measuredMax = null;
      _pendingBookmark = null;
      _bookmarks.visible = null;
      _travel = null;
    }
    if (_contentRevision != contentRevision) _measuredMax = null;
    _contentRevision = contentRevision;
    _progress.hasBefore = hasBefore;
    _progress.hasAfter = hasAfter;
    _scope = scope;
    _enabled = enabled;
    // 热重载后同步已有采样器，避免当前页面继续沿用旧门槛。
    _velocity.updateThresholds(
      minimumDuration: const Duration(
        milliseconds: ReadingScrollSpec.minimumSampleDurationMs,
      ),
      minimumDistance: ReadingScrollSpec.minimumSameDirectionDistance,
      minimumVelocity: ReadingScrollSpec.minimumAverageVelocity,
      viewportVelocityFactor: ReadingScrollSpec.minimumViewportVelocityFactor,
    );
    _configureVisibility();
    scheduleSnapshot();
  }

  void _configureVisibility() {
    _visibility.updateExpandedHold(
      const Duration(milliseconds: ReadingScrollSpec.expandedHoldMs),
    );
    _visibility.configure(
      enabled: enabled && canScroll,
      accessible: _accessible,
    );
  }

  void configurePresentation({required bool active, required bool accessible}) {
    if (_presentationActive == active && _accessible == accessible) return;
    _presentationActive = active;
    _accessible = accessible;
    if (!active) close();
    _configureVisibility();
  }

  void setKeyboardFocus(bool focused) {
    if (!_disposed) _visibility.setFocused(focused);
  }

  void close() {
    if (_disposed) return;
    _cancelMovement();
    _fingerScrolling = false;
    _velocity.reset();
    _visibility.reset();
    scheduleSnapshot();
  }

  void _cancelMovement({bool keepProgress = false}) {
    _epoch++;
    if (!keepProgress) _progress.reset();
    _pendingOffset = null;
    _dragging = false;
    _dragHasInput = false;
    _followingEnd = false;
    _failedEdge = null;
    _visibility.setPressed(false);
  }

  /// 在按下这一刻读取真实位置；不沿用上一帧仍在惯性移动的快照。
  double grab() {
    if (!enabled || !isOpen || !canScroll) return fraction;
    final p = scrollController.position;
    _progress.synchronize(p, _readingMax(p));
    beginDrag(fraction, applyInput: false);
    return fraction;
  }

  void beginDrag(double value, {bool applyInput = true}) {
    if (!enabled || !isOpen || !canScroll) return;
    _cancelMovement(keepProgress: !applyInput);
    onUserNavigation();
    final p = scrollController.position;
    scrollController.jumpTo(p.pixels);
    _fingerScrolling = false;
    _velocity.reset();
    _visibility.setScrolling(false);
    _visibility.setPressed(true);
    _dragMin = p.minScrollExtent;
    _dragMax = _readingMax(p);
    if (!applyInput) _progress.grab(p.pixels);
    _dragging = true;
    _progress.fraction = value.clamp(0, 1);
    if (applyInput) updateDrag(value);
    scheduleSnapshot();
  }

  void updateDrag(double value) {
    if (!_dragging) return;
    _dragHasInput = true;
    if (_followingEnd) {
      // 离开末端时以刚抵达的范围继续微调，避免退回开始拖动时的旧范围。
      final p = scrollController.position;
      _dragMin = p.minScrollExtent;
      _dragMax = p.maxScrollExtent;
      _progress.releaseGrab();
    }
    _progress.fraction = value.clamp(0, 1);
    _followingEnd = fraction == 1;
    _queueMove(
      _followingEnd
          ? scrollController.position.maxScrollExtent
          : _progress.dragOffset(_dragMin, _dragMax),
    );
  }

  void _queueMove(double offset, {bool relative = false}) {
    _pendingOffset = offset;
    _relativeMove = relative;
    if (_moveScheduled) return;
    _moveScheduled = true;
    WidgetsBinding.instance.scheduleFrameCallback((_) {
      _moveScheduled = false;
      if (_disposed) return;
      final offset = _pendingOffset;
      _pendingOffset = null;
      if (offset != null && scrollController.hasClients) {
        final p = scrollController.position;
        final start = p.pixels;
        _applyingMove = true;
        try {
          scrollController.jumpTo(
            offset.clamp(p.minScrollExtent, p.maxScrollExtent),
          );
        } finally {
          _applyingMove = false;
        }
        if (_relativeMove) {
          _progress.move(_progressMetrics(p), p.pixels - start);
        }
      }
      scheduleSnapshot();
    });
  }

  /// Sliver 在布局中已移动了阅读坐标。沿用当前抓取比例和新坐标，
  /// 防止下一次细微拖动又把正文拉回图片变高或变矮之前的位置。
  void applyLayoutCorrection(double delta, {required bool insideRow}) {
    if (!scrollController.hasClients) return;
    if (enabled) _travel ??= scrollController.position.pixels;
    if (insideRow) {
      // Sliver 已按阅读线在图中的比例补偿；同帧再用旧行内偏移会撤销这次校正。
      _pendingBookmark = null;
      _snapshotPixels = null;
      scheduleSnapshot();
    }
    if (!_dragging || _followingEnd) return;
    final corrected = scrollController.position.pixels + delta;
    _dragMax = (_dragMax + delta).clamp(_dragMin, double.infinity);
    _progress.grab(corrected);
    if (_pendingOffset != null) _pendingOffset = corrected;
  }

  double? _adjustForMeasuredRange(ScrollMetrics metrics) {
    if (!_dragging ||
        _followingEnd ||
        metrics.maxScrollExtent >= _dragMax ||
        metrics.maxScrollExtent < metrics.minScrollExtent) {
      return null;
    }
    // 首次懒布局可能把长楼层高度外推到整份列表；收缩后的旧映射会
    // 使滑杆尚在中间、正文已经到底。只收紧估算，在布局内校正，
    // 避免先绘制底部再在下一帧跳回。分页增长仍保持当前拖动范围。
    _dragMin = metrics.minScrollExtent;
    _dragMax = metrics.maxScrollExtent;
    _measuredMax = _dragMax;
    return _progress.dragOffset(_dragMin, _dragMax);
  }

  double _readingMax(ScrollPosition position) =>
      (_measuredMax ?? position.maxScrollExtent).clamp(
        position.minScrollExtent,
        position.maxScrollExtent,
      );

  void _invalidateMeasuredRange() {
    if (_measuredMax == null) return;
    _measuredMax = null;
    scheduleSnapshot();
  }

  void endDrag(double value) {
    if (!_dragging) return;
    if (_dragHasInput) updateDrag(value);
    _dragging = false;
    _dragHasInput = false;
    _progress.releaseGrab();
    if (fraction == 0 || fraction == 1) _progress.reset();
    _followingEnd = false;
    _visibility.setPressed(false);
    // 最后一个手指位置仍在下一帧应用，不启动惯性或后续自动跟随。
    scheduleSnapshot();
  }

  /// 触摸取消不应用尚未绘制的输入，也不能遗留末端跟随。
  void cancelDrag() {
    if (_disposed || !_dragging) return;
    close();
  }

  void stepByViewport(int direction) {
    if (!canScroll || !enabled || !isOpen) return;
    final position = scrollController.position;
    final start = _pendingOffset ?? position.pixels;
    _cancelMovement(keepProgress: true);
    onUserNavigation();
    _fingerScrolling = false;
    _velocity.reset();
    _visibility.setScrolling(false);
    _progress.start(_progressMetrics(position), visible: isVisible);
    _queueMove(
      (start + direction * position.viewportDimension).clamp(
        position.minScrollExtent,
        position.maxScrollExtent,
      ),
      relative: true,
    );
  }

  void seekEdge(bool end) {
    if (!enabled || !isOpen || !scrollController.hasClients) return;
    _cancelMovement();
    onUserNavigation();
    final epoch = _epoch;
    var attempts = 0;
    var stable = 0;
    void correct(Duration _) {
      if (_disposed || epoch != _epoch || !scrollController.hasClients) return;
      final p = scrollController.position;
      final target = end ? p.maxScrollExtent : p.minScrollExtent;
      if ((p.pixels - target).abs() <= 1) {
        stable++;
      } else {
        stable = 0;
        scrollController.jumpTo(target);
      }
      if (stable >= 2) {
        if (end) _measuredMax = p.maxScrollExtent;
        scheduleSnapshot();
        return;
      }
      if (++attempts >= 12) {
        _failedEdge = end;
        scheduleSnapshot();
        return;
      }
      WidgetsBinding.instance.addPostFrameCallback(correct);
      WidgetsBinding.instance.ensureVisualUpdate();
    }

    WidgetsBinding.instance.addPostFrameCallback(correct);
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void retryEdge() {
    final edge = _failedEdge;
    if (edge != null) seekEdge(edge);
  }

  ScrollMetrics _progressMetrics(ScrollMetrics metrics) {
    final measured = _measuredMax;
    if (measured == null ||
        metrics.pixels > measured ||
        measured >= metrics.maxScrollExtent) {
      return metrics;
    }
    return metrics.copyWith(maxScrollExtent: measured);
  }

  bool handleScroll(ScrollNotification notification) {
    if (_restoring ||
        !enabled ||
        notification.depth != 0 ||
        notification.metrics.axis != Axis.vertical) {
      return false;
    }
    if (notification is ScrollUpdateNotification) {
      final delta = notification.scrollDelta ?? 0;
      _travel = (_travel ?? notification.metrics.pixels - delta) + delta;
    }
    if (_dragging || _applyingMove) return false;
    if (notification is ScrollStartNotification) {
      _pendingBookmark = null;
      _fingerScrolling =
          notification.dragDetails?.kind == PointerDeviceKind.touch;
      if (_fingerScrolling) {
        _cancelMovement(keepProgress: true);
        _progress.start(
          _progressMetrics(notification.metrics),
          visible: isVisible,
        );
      } else {
        _progress.reset();
      }
      _velocity.reset();
      _samplePosition = 0;
      _visibility.setScrolling(true);
      final timestamp = notification.dragDetails?.sourceTimeStamp;
      if (timestamp != null) _velocity.start(timestamp, 0);
    } else if (notification is ScrollUpdateNotification) {
      var fast = false;
      final details = notification.dragDetails;
      final delta = notification.scrollDelta;
      if (delta != null) {
        _progress.move(_progressMetrics(notification.metrics), delta);
      }
      if (_fingerScrolling &&
          details != null &&
          delta != null &&
          delta != 0 &&
          !notification.metrics.outOfRange) {
        _samplePosition += delta;
        fast = _velocity.addSample(
          timestamp:
              details.sourceTimeStamp ??
              WidgetsBinding.instance.currentSystemFrameTimeStamp,
          pixels: _samplePosition,
          viewportDimension: notification.metrics.viewportDimension,
        );
      } else {
        _velocity.reset();
      }
      _visibility.showScroll(fast: fast);
    } else if (notification is OverscrollNotification) {
      _velocity.reset();
    } else if (notification is ScrollEndNotification) {
      _fingerScrolling = false;
      _velocity.reset();
      _visibility.setScrolling(false);
      scheduleSnapshot();
    }
    return false;
  }

  void _onScroll() {
    if (scrollController.hasClients &&
        _measuredMax != null &&
        scrollController.position.pixels > _measuredMax! + 1) {
      _measuredMax = null;
    }
    scheduleSnapshot();
  }

  void _registerAnchor(RenderBox box, ReadingAnchorInfo info) {
    _bookmarks.register(box, info);
    scheduleSnapshot();
  }

  void unregisterAnchor(RenderBox box) => _bookmarks.unregister(box);

  ReadingBookmark? captureBookmark() {
    if (!scrollController.hasClients) return null;
    _bookmarks.update(_scope);
    return _bookmarks.visible;
  }

  bool isEntryVisible(GlobalKey key) => _bookmarks.isEntryVisible(key);

  /// 在窗口数据变化前调用；下一次布局中校正，不先绘制错误位置。
  void preserveVisiblePosition() {
    if (_fingerScrolling ||
        _dragging ||
        !scrollController.hasClients ||
        scrollController.position.isScrollingNotifier.value) {
      return;
    }
    _pendingBookmark = captureBookmark();
    scheduleSnapshot();
  }

  double? _adjustForBookmark(
    ScrollMetrics metrics, {
    bool afterLayout = false,
  }) {
    final bookmark = _pendingBookmark;
    if (_fingerScrolling ||
        _dragging ||
        bookmark == null ||
        (!afterLayout && bookmark.textAnchor != null) ||
        bookmark.scope != _scope) {
      return null;
    }
    final delta = _bookmarks.adjustment(bookmark);
    if (delta == null) return null;
    if (delta.abs() <= .5) {
      _pendingBookmark = null;
      return null;
    }
    return metrics.pixels + delta;
  }

  double? offsetForBookmark(ReadingBookmark? bookmark) =>
      _bookmarks.offsetForBookmark(bookmark);

  void _beforeAnchorLayout() {
    if (!_enabled ||
        _fingerScrolling ||
        _dragging ||
        !scrollController.hasClients ||
        scrollController.position.isScrollingNotifier.value ||
        _snapshotPixels == null ||
        (scrollController.offset - _snapshotPixels!).abs() > .5) {
      return;
    }
    _pendingBookmark ??= _bookmarks.visible;
    scheduleSnapshot();
  }

  void scheduleSnapshot() {
    if (_disposed || _snapshotScheduled) return;
    _snapshotScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _snapshotScheduled = false;
      if (_disposed) return;
      _configureVisibility();
      if (scrollController.hasClients) {
        final p = scrollController.position;
        if (p.hasContentDimensions && _pendingBookmark != null) {
          // 字体、选区等子树的独立布局可能晚于视口；只能在本帧
          // 完成后查字符坐标，不能在 ScrollPhysics 内读取脏段落。
          final adjusted = _adjustForBookmark(p, afterLayout: true);
          _pendingBookmark = null;
          if (adjusted != null && (adjusted - p.pixels).abs() > .5) {
            _snapshotPixels = null;
            _travel ??= p.pixels;
            _restoring = true;
            try {
              scrollController.jumpTo(
                adjusted.clamp(p.minScrollExtent, p.maxScrollExtent),
              );
            } finally {
              _restoring = false;
            }
            scheduleSnapshot();
            return;
          }
        }
        if (p.hasContentDimensions && isFollowingEnd) {
          _dragMin = p.minScrollExtent;
          _dragMax = p.maxScrollExtent;
          // 只在仍按住末端且布局边界改变时继续推进；静止等待分页不空转。
          if ((p.pixels - p.maxScrollExtent).abs() > 1) {
            _queueMove(p.maxScrollExtent);
          } else {
            _measuredMax = p.maxScrollExtent;
          }
        }
        if (p.hasContentDimensions && !_dragging && _pendingOffset == null) {
          _progress.synchronize(p, _readingMax(p));
        }
        _location = _bookmarks.update(
          _scope,
          includeText:
              enabled &&
              !_dragging &&
              !_fingerScrolling &&
              !p.isScrollingNotifier.value,
        );
        _snapshotPixels = p.pixels;
      }
      notifyListeners();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  void dispose() {
    _disposed = true;
    _cancelMovement();
    _visibility.removeListener(scheduleSnapshot);
    _visibility.dispose();
    markdownCache.clear();
    _bookmarks.clear();
    scrollController.removeListener(_onScroll);
    super.dispose();
  }
}

/// 仅接到页面主阅读列表，保留原滚动、回弹及下拉刷新规则。
class ReadingQuickScrollPhysics extends ScrollPhysics {
  const ReadingQuickScrollPhysics({required this.controller, super.parent});

  final ReadingQuickScrollController controller;

  @override
  ReadingQuickScrollPhysics applyTo(ScrollPhysics? ancestor) =>
      ReadingQuickScrollPhysics(
        controller: controller,
        parent: buildParent(ancestor),
      );

  @override
  double adjustPositionForNewDimensions({
    required ScrollMetrics oldPosition,
    required ScrollMetrics newPosition,
    required bool isScrolling,
    required double velocity,
  }) =>
      controller._adjustForBookmark(newPosition) ??
      controller._adjustForMeasuredRange(newPosition) ??
      super.adjustPositionForNewDimensions(
        oldPosition: oldPosition,
        newPosition: newPosition,
        isScrolling: isScrolling,
        velocity: velocity,
      );
}

/// 只登记已布局的正文，不为了定位创建屏幕外 Markdown 或图片。
class ReadingPositionAnchor extends SingleChildRenderObjectWidget {
  const ReadingPositionAnchor({
    required this.controller,
    required this.label,
    this.postId,
    this.number,
    required super.child,
    super.key,
  });

  final ReadingQuickScrollController controller;
  final String label;
  final String? postId;
  final int? number;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _ReadingAnchor(controller, (label: label, id: postId, number: number));

  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderProxyBox renderObject,
  ) {
    (renderObject as _ReadingAnchor).update(controller, (
      label: label,
      id: postId,
      number: number,
    ));
  }
}

class _ReadingAnchor extends RenderProxyBox {
  _ReadingAnchor(this.controller, this.info);

  ReadingQuickScrollController controller;
  ReadingAnchorInfo info;
  Size? _lastSize;

  @override
  void performLayout() {
    if (_lastSize != null) controller._beforeAnchorLayout();
    super.performLayout();
    if (_lastSize != null && _lastSize != size) {
      controller._invalidateMeasuredRange();
    }
    _lastSize = size;
  }

  void update(ReadingQuickScrollController next, ReadingAnchorInfo nextInfo) {
    controller.unregisterAnchor(this);
    controller = next;
    info = nextInfo;
    if (attached) controller._registerAnchor(this, info);
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    controller._registerAnchor(this, info);
  }

  @override
  void detach() {
    controller.unregisterAnchor(this);
    super.detach();
  }
}
