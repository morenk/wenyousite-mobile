import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/core/animation/wenyou_motion.dart';

Color wenyouSectionSurface(BuildContext context) {
  // 已访问的主栏会复用子树。即使 Scaffold 显式设置了底色，也要订阅主题变更。
  final theme = Theme.of(context);
  return Scaffold.maybeOf(context)?.widget.backgroundColor ??
      theme.scaffoldBackgroundColor;
}

/// 同级内容在原位接替。只绘制当前栏，不复制保活列表，不同时播放两栏的媒体。
/// 外部刷新、重新选择当前栏和首次展示都不重播。
class WenyouSectionTransition extends StatefulWidget {
  const WenyouSectionTransition({
    required this.selection,
    required this.child,
    super.key,
  });

  final Object? selection;
  final Widget child;

  @override
  State<WenyouSectionTransition> createState() =>
      _WenyouSectionTransitionState();
}

class _WenyouSectionTransitionState extends State<WenyouSectionTransition>
    with SingleTickerProviderStateMixin {
  late final _entry = AnimationController(
    vsync: this,
    value: 1,
    duration: WenyouFoundationMotion.standard,
  );
  bool _disabled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _disabled = wenyouAnimationsDisabled(context);
    if (_disabled && !_entry.isCompleted) _entry.value = 1;
  }

  @override
  void didUpdateWidget(WenyouSectionTransition oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 快速连续改选时让尚未结束的过渡自然完成，避免反复退回起始比例。
    if (widget.selection != oldWidget.selection &&
        !_disabled &&
        !_entry.isAnimating) {
      _entry.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _entry.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final surface = wenyouSectionSurface(context);
    return AnimatedBuilder(
      animation: _entry,
      child: RepaintBoundary(child: widget.child),
      builder: (context, child) {
        final remaining = 1 - wenyouStandardMotionCurve.transform(_entry.value);
        return Transform.scale(
          scale: 1 - .014 * remaining,
          alignment: Alignment.topCenter,
          child: CustomPaint(
            foregroundPainter: remaining > 0
                ? _SectionTint(surface.withValues(alpha: .22 * remaining))
                : null,
            child: child,
          ),
        );
      },
    );
  }
}

// 一次浅色/暗色覆盖代替对整栏图片和文字做分组透明度混合。
class _SectionTint extends CustomPainter {
  const _SectionTint(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) =>
      canvas.drawRect(Offset.zero & size, Paint()..color = color);
  @override
  bool shouldRepaint(_SectionTint oldDelegate) => oldDelegate.color != color;
}

/// Adds adjacent-tab switching to a page's content region.
///
/// The horizontal recognizer does not claim vertical drags, so feed scrolling
/// and pull-to-refresh remain owned by the child. Keep horizontally scrollable
/// tab bars outside this region when their own drag interaction is required.
class WenyouSwipeTabRegion<T> extends StatefulWidget {
  const WenyouSwipeTabRegion({
    required this.values,
    required this.selected,
    required this.onSelected,
    required this.child,
    this.minimumDragDistance = 48,
    super.key,
  }) : assert(minimumDragDistance > 0);

  final List<T> values;
  final T selected;
  final ValueChanged<T> onSelected;
  final Widget child;
  final double minimumDragDistance;

  @override
  State<WenyouSwipeTabRegion<T>> createState() =>
      _WenyouSwipeTabRegionState<T>();
}

class _WenyouSwipeTabRegionState<T> extends State<WenyouSwipeTabRegion<T>>
    with SingleTickerProviderStateMixin {
  late final _shift = AnimationController.unbounded(vsync: this);
  late final _position = _shift.drive(
    Tween(begin: Offset.zero, end: const Offset(1, 0)),
  );
  bool _dragging = false;
  bool _disabled = false;
  double _distance = 0;
  double _start = 0;
  double _width = 1;
  int? _swipeTarget;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _disabled = wenyouAnimationsDisabled(context);
    if (_disabled) _shift.value = 0;
  }

  @override
  void didUpdateWidget(covariant WenyouSwipeTabRegion<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selected == widget.selected) return;
    _dragging = false;
    final target = _swipeTarget;
    _swipeTarget = null;
    if (_disabled ||
        target == null ||
        widget.values.indexOf(widget.selected) != target) {
      _shift.value = 0;
      return;
    }
    // 只有手指横拖切换时才延续方向。入场位移按松手时的实际行程衰减，
    // 不再让宽屏、点按或地址同步额外飞入一段固定的屏宽比例。
    _shift.value = -_shift.value * .45;
    _settle(WenyouFoundationMotion.standard);
  }

  void _settle(Duration duration) {
    if (_shift.value == 0) return;
    _shift.animateTo(0, duration: duration, curve: wenyouStandardMotionCurve);
  }

  int? _target() {
    final current = widget.values.indexOf(widget.selected);
    if (current < 0 || _distance == 0) return null;
    final next = current + (_distance < 0 ? 1 : -1);
    return next >= 0 && next < widget.values.length ? next : null;
  }

  void _dragStart(DragStartDetails details) {
    _swipeTarget = null;
    _dragging = true;
    _distance = 0;
    _width = math.max(1.0, context.size?.width ?? 1);
    _shift.stop();
    _start = _shift.value;
  }

  void _dragUpdate(DragUpdateDetails details) {
    if (!_dragging) return;
    _distance += details.primaryDelta ?? 0;
    if (_disabled) return;
    // 手指直接驱动位移，接近上限时逐渐加大阻力。边界不露出虚构页面。
    final limit = math.min(_width * .09, 36.0);
    final follow = _distance.abs() / (_distance.abs() + limit * 2);
    final offset = _target() == null ? 0.0 : _distance.sign * limit / _width;
    _shift.value = _start + (offset - _start) * follow;
  }

  void _finishDrag([DragEndDetails? details]) {
    if (!_dragging) return;
    _dragging = false;
    _settle(WenyouFoundationMotion.fast);
    final target = _target();
    if (details == null || target == null) return;
    final velocity = details.primaryVelocity ?? 0;
    final flick = velocity.abs() >= 550;
    if (flick && velocity.sign != _distance.sign) return;
    final threshold = widget.minimumDragDistance * (flick ? 2 / 3 : 1);
    if (_distance.abs() < threshold) return;
    _swipeTarget = target;
    widget.onSelected(widget.values[target]);
  }

  @override
  void dispose() {
    _shift.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // 已赢得手势的横拖被系统中断时，Flutter 仍会发送一次 dragEnd。
    // 先处理原始取消事件，避免松开前误切到相邻栏。
    return Listener(
      onPointerCancel: (_) => _finishDrag(),
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        dragStartBehavior: DragStartBehavior.down,
        onHorizontalDragStart: _dragStart,
        onHorizontalDragUpdate: _dragUpdate,
        onHorizontalDragCancel: _finishDrag,
        onHorizontalDragEnd: _finishDrag,
        child: ClipRect(
          child: ColoredBox(
            color: wenyouSectionSurface(context),
            child: SlideTransition(
              position: _position,
              child: WenyouSectionTransition(
                selection: widget.selected,
                child: widget.child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
