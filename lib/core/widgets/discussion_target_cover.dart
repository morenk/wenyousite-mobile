import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderAbstractViewport;
import 'package:flutter/semantics.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';
import 'package:wenyousite_mobile/core/animation/wenyou_motion.dart';
import 'package:wenyousite_mobile/core/widgets/discussion_target_loading.dart';
import 'package:wenyousite_mobile/core/widgets/discussion_target_visibility.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_discussion_scroll_policy.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_ui.dart';

/// Keeps the real paged list laid out behind an opaque reading surface until
/// the requested row has reached its final visible position.
class DiscussionTargetCover extends StatefulWidget {
  const DiscussionTargetCover({
    required this.scope,
    required this.targetId,
    required this.loadingLabel,
    required this.revealedLabel,
    required this.child,
    required this.targetKey,
    required this.itemListKey,
    required this.scrollController,
    required this.targetIndex,
    required this.itemCount,
    required this.canLocate,
    required this.isLoadingPage,
    required this.hasMore,
    required this.onLoadMore,
    required this.onRetry,
    required this.onBack,
    this.targetOffset,
    this.targetOffsetResolver,
    this.issue,
    this.onRevealed,
    this.onCovered,
    super.key,
  });

  final Object scope;
  final String targetId;
  final String loadingLabel;
  final String revealedLabel;
  final Widget child;
  final GlobalKey targetKey;
  final GlobalKey itemListKey;
  final ScrollController scrollController;
  final int targetIndex;
  final int itemCount;
  final bool canLocate;
  final bool isLoadingPage;
  final bool hasMore;
  final VoidCallback onLoadMore;
  final VoidCallback onRetry;
  final VoidCallback onBack;
  final double? targetOffset;
  final double? Function()? targetOffsetResolver;
  final Widget? issue;
  final VoidCallback? onRevealed;
  final VoidCallback? onCovered;

  @override
  State<DiscussionTargetCover> createState() => _DiscussionTargetCoverState();
}

class _DiscussionTargetCoverState extends State<DiscussionTargetCover>
    with SingleTickerProviderStateMixin {
  static const _slowDuration = Duration(seconds: 5);

  final _reveal = DiscussionTargetRevealCoordinator();
  final _pageScheduler = DiscussionPrefetchScheduler();
  late final _transition = AnimationController(
    vsync: this,
    duration: WenyouFoundationMotion.standard,
  );
  late final _coverOpacity = _transition
      .drive(CurveTween(curve: wenyouStandardMotionCurve))
      .drive(Tween<double>(begin: 1, end: 0));
  Timer? _slowTimer;
  bool _checking = false;
  var _revealed = false;
  var _revealing = false;
  var _transitionAttempt = 0;
  var _slow = false;

  @override
  void initState() {
    super.initState();
    _startSlowTimer();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_revealing && wenyouAnimationsDisabled(context)) {
      _transition.value = 1;
    }
  }

  @override
  void didUpdateWidget(covariant DiscussionTargetCover oldWidget) {
    super.didUpdateWidget(oldWidget);
    final changedTarget =
        oldWidget.scope != widget.scope ||
        oldWidget.targetId != widget.targetId;
    if (changedTarget ||
        (!_revealed && oldWidget.canLocate && !widget.canLocate) ||
        (!_revealed && oldWidget.targetIndex >= 0 && widget.targetIndex < 0) ||
        (oldWidget.issue == null && widget.issue != null)) {
      _conceal(restartSlowTimer: changedTarget);
    }
  }

  @override
  void dispose() {
    _slowTimer?.cancel();
    _transition.dispose();
    super.dispose();
  }

  void _cancelTransition() {
    _transitionAttempt++;
    _checking = false;
    _revealing = false;
    _transition.reset();
  }

  void _conceal({required bool restartSlowTimer}) {
    final wasRevealed = _revealed;
    _revealed = false;
    _cancelTransition();
    _reveal.reset();
    if (restartSlowTimer) {
      _slow = false;
      _startSlowTimer();
    }
    if (wasRevealed) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onCovered?.call();
      });
    }
  }

  void _startSlowTimer() {
    _slowTimer?.cancel();
    _slowTimer = Timer(_slowDuration, () {
      if (mounted && !_revealed) setState(() => _slow = true);
    });
  }

  ({Rect rect, Size viewport, double max})? _targetGeometry() {
    final target = widget.targetKey.currentContext;
    if (target == null ||
        !DiscussionTargetRevealCoordinator.hasLiveGeometry(target)) {
      return null;
    }
    final box = target.findRenderObject();
    if (box is! RenderBox) return null;
    final RenderObject? viewport = RenderAbstractViewport.maybeOf(box);
    if (viewport is! RenderBox || !viewport.hasSize) return null;
    // 页面入场时整页都在横移，只比较目标在阅读视口内的坐标。
    final rect = box.localToGlobal(Offset.zero, ancestor: viewport) & box.size;
    if (!rect.isFinite || rect.isEmpty || !widget.scrollController.hasClients) {
      return null;
    }
    return (
      rect: rect,
      viewport: viewport.size,
      max: widget.scrollController.position.maxScrollExtent,
    );
  }

  void _onAligned() {
    if (!mounted || _revealed || !widget.canLocate || widget.issue != null) {
      return;
    }
    if (_revealing) setState(_cancelTransition);
    _checking = true;
    // jumpTo 后当前布局仍可能是跳转前的。第一份样本从下一帧开始取。
    _checkNextFrame(++_transitionAttempt);
  }

  void _checkNextFrame(
    int attempt, [
    ({Rect rect, Size viewport, double max})? previous,
  ]) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          attempt != _transitionAttempt ||
          _revealed ||
          !widget.canLocate ||
          widget.issue != null) {
        return;
      }
      final current = _targetGeometry();
      if (current == null) {
        // 布局回收了目标，交还原有按行查找流程，避免对空窗口逐帧轮询。
        if (_revealing) setState(_cancelTransition);
        _checking = false;
        _reveal.handleLayoutChange(
          isMounted: () => mounted,
          requestRebuild: () => setState(() {}),
        );
        return;
      }
      final changed =
          previous == null ||
          previous.viewport != current.viewport ||
          !_sameBounds(previous.rect, current.rect);
      final complete =
          _transition.isCompleted || wenyouAnimationsDisabled(context);
      // 短尾增长会解除边界限制。字形重排也可能只改变原字符的落点，
      // 因此淡出前后复核书签，不在每一帧遍历正文。
      final recheck =
          changed || previous.max != current.max || !_revealing || complete;
      final moved =
          recheck &&
          alignDiscussionTarget(
            widget.targetKey.currentContext!,
            widget.scrollController,
            offset: widget.targetOffsetResolver?.call() ?? widget.targetOffset,
          );
      if (changed || moved) {
        if (_revealing) {
          setState(_cancelTransition);
          _checking = true;
        }
        if (!moved && !current.rect.overlaps(Offset.zero & current.viewport)) {
          _checking = false;
          return;
        }
        _checkNextFrame(_transitionAttempt, moved ? null : current);
        return;
      }
      if (complete) {
        _completeReveal(attempt);
        return;
      }
      if (!_revealing) {
        setState(() => _revealing = true);
        _transition.forward(from: 0);
      }
      // 淡出期间复用动画帧。即使前后高度变化互相抵消，也能捕获目标偏移。
      _checkNextFrame(attempt, current);
    });
    if (!_revealing) WidgetsBinding.instance.ensureVisualUpdate();
  }

  static bool _sameBounds(Rect a, Rect b) =>
      (a.top - b.top).abs() <= 1 &&
      (a.left - b.left).abs() <= 1 &&
      (a.width - b.width).abs() <= 1 &&
      (a.height - b.height).abs() <= 1;

  void _completeReveal(int attempt) {
    if (!mounted || attempt != _transitionAttempt || _revealed) return;
    _slowTimer?.cancel();
    _checking = false;
    _revealing = false;
    setState(() => _revealed = true);
    // 已揭开的正文由阅读锚点保留位置，迟到图片／字体不重新拉回目标顶端。
    _reveal.releaseForUserNavigation();
    widget.onRevealed?.call();
    if (!mounted || ModalRoute.isCurrentOf(context) == false) return;
    unawaited(
      SemanticsService.sendAnnouncement(
        View.of(context),
        widget.revealedLabel,
        Directionality.of(context),
      ),
    );
  }

  bool _onScroll(ScrollNotification notification) {
    _reveal.handleUserScroll(notification);
    return false;
  }

  bool _onMetrics(ScrollMetricsNotification notification) {
    if (_revealed ||
        _checking ||
        notification.depth != 0 ||
        notification.metrics.axis != Axis.vertical) {
      return false;
    }
    _reveal.handleLayoutChange(
      isMounted: () => mounted,
      requestRebuild: () => setState(() {}),
    );
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final canSeek = widget.canLocate && widget.issue == null;
    if (!_checking && !_revealed && canSeek && widget.targetIndex >= 0) {
      _reveal.schedule(
        targetId: widget.targetId,
        scopeSignature: widget.scope.toString(),
        contentSignature:
            '${widget.scope}:${widget.targetIndex}:${widget.itemCount}',
        targetIndex: widget.targetIndex,
        itemCount: widget.itemCount,
        ready: true,
        targetKey: widget.targetKey,
        itemListKey: widget.itemListKey,
        scrollController: widget.scrollController,
        isMounted: () => mounted,
        requestRebuild: () => setState(() {}),
        onAligned: _onAligned,
        targetOffset: widget.targetOffset,
        targetOffsetResolver: widget.targetOffsetResolver,
      );
    } else {
      final scope = widget.scope;
      final targetId = widget.targetId;
      _pageScheduler.schedule(
        shouldPrefetch:
            !_revealed &&
            canSeek &&
            widget.targetIndex < 0 &&
            widget.hasMore &&
            !widget.isLoadingPage,
        isMounted: () =>
            mounted &&
            widget.scope == scope &&
            widget.targetId == targetId &&
            !_revealed &&
            widget.canLocate &&
            widget.issue == null &&
            widget.targetIndex < 0 &&
            widget.hasMore &&
            !widget.isLoadingPage,
        prefetch: widget.onLoadMore,
      );
    }
    final exhausted =
        canSeek &&
        widget.targetIndex < 0 &&
        !widget.hasMore &&
        !widget.isLoadingPage;
    final tokens = context.wenyouTokens;
    return Stack(
      fit: StackFit.expand,
      children: [
        ExcludeSemantics(
          excluding: !_revealed,
          child: ExcludeFocus(
            excluding: !_revealed,
            child: IgnorePointer(
              ignoring: !_revealed,
              child: NotificationListener<ScrollNotification>(
                onNotification: _onScroll,
                child: NotificationListener<ScrollMetricsNotification>(
                  onNotification: _onMetrics,
                  child: DiscussionTargetVisibility(
                    visible: _revealed,
                    child: RepaintBoundary(child: widget.child),
                  ),
                ),
              ),
            ),
          ),
        ),
        if (!_revealed)
          Positioned.fill(
            child: FadeTransition(
              key: const Key('discussion-target-transition'),
              opacity: _coverOpacity,
              child: AbsorbPointer(
                absorbing: _revealing,
                child: ColoredBox(
                  key: const Key('discussion-target-cover'),
                  color: Theme.of(context).scaffoldBackgroundColor,
                  child: SafeArea(
                    child: SingleChildScrollView(
                      child: WenyouContentFrame(
                        top: tokens.space16,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (widget.issue case final issue?)
                              issue
                            else if (exhausted)
                              WenyouStatusBanner(
                                message: '目标内容已不可见',
                                action: TextButton(
                                  key: const Key('discussion-target-retry'),
                                  onPressed: widget.onRetry,
                                  child: const Text('重新确认'),
                                ),
                              )
                            else
                              DiscussionTargetLoading(
                                label: widget.loadingLabel,
                                slow: _slow,
                              ),
                            if (_slow || widget.issue != null || exhausted) ...[
                              SizedBox(height: tokens.space16),
                              TextButton(
                                key: const Key('discussion-target-return'),
                                onPressed: widget.onBack,
                                child: const Text('返回'),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
