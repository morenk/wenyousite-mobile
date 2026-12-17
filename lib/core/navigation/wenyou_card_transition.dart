import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';
import 'package:wenyousite_mobile/core/animation/wenyou_motion.dart';

/// 仅由卡片的主操作在点击时采样。坐标相对根导航层，不能从其他点击或路由继承。
@immutable
class WenyouCardOrigin {
  const WenyouCardOrigin._(this.bounds, this.size, this.corners, this._source);

  final Rect bounds;
  final Size size;
  final BorderRadius corners;
  final WeakReference<RenderBox> _source;

  /// 旧回复核对归属、删除定位目标时只更正当前详情地址，沿用本页的来处。
  static WenyouCardOrigin? forReplacement(BuildContext context) =>
      context.findAncestorWidgetOfExactType<WenyouCardTransition>()?.origin;

  static WenyouCardOrigin? capture(
    BuildContext context, {
    BorderRadius? corners,
  }) {
    final overlay = Navigator.maybeOf(
      context,
      rootNavigator: true,
    )?.overlay?.context.findRenderObject();
    final box = context.findRenderObject();
    if (box is! RenderBox ||
        overlay is! RenderBox ||
        !overlay.attached ||
        !box.attached ||
        !box.hasSize ||
        !overlay.hasSize) {
      return null;
    }
    final bounds = _visibleBounds(box, overlay);
    if (bounds == null) return null;
    return WenyouCardOrigin._(
      bounds,
      overlay.size,
      corners ?? BorderRadius.circular(context.wenyouTokens.radiusCard),
      WeakReference(box),
    );
  }

  static Rect? _visibleBounds(RenderBox box, RenderBox overlay) {
    Rect inOverlay(RenderBox current) => MatrixUtils.transformRect(
      current.getTransformTo(overlay),
      Offset.zero & current.size,
    );
    var visible = inOverlay(box).intersect(Offset.zero & overlay.size);
    final RenderObject? viewport = RenderAbstractViewport.maybeOf(box);
    if (viewport is RenderBox && viewport.hasSize) {
      visible = visible.intersect(inOverlay(viewport));
    }
    return visible.isFinite && !visible.isEmpty ? visible : null;
  }

  /// 返回时列表可能已经换页、滚动或删掉来源项，不向失效的卡片收拢。
  Rect? returnBounds(BuildContext context) {
    final box = _source.target;
    final overlay = Navigator.maybeOf(
      context,
      rootNavigator: true,
    )?.overlay?.context.findRenderObject();
    if (box == null ||
        !box.attached ||
        !box.hasSize ||
        overlay is! RenderBox ||
        !overlay.attached ||
        !overlay.hasSize ||
        overlay.size != size) {
      return null;
    }
    return _visibleBounds(box, overlay);
  }

  // go_router 恢复历史记录时不应重放上一次屏幕的几何信息。
  Object? toJson() => null;
}

/// 详情始终按全屏排版，只在合成阶段改变可见轮廓和内容位置。
/// 避免逐帧改变正文宽度，触发重排、图片重复解码和滚动位置跳动。
class WenyouCardTransition extends StatefulWidget {
  const WenyouCardTransition({
    required this.origin,
    required this.animation,
    required this.child,
    super.key,
  });

  final WenyouCardOrigin origin;
  final Animation<double> animation;
  final Widget child;

  @override
  State<WenyouCardTransition> createState() => _WenyouCardTransitionState();
}

class _WenyouCardTransitionState extends State<WenyouCardTransition> {
  late CurvedAnimation _progress;
  Rect? _bounds;
  bool _opened = false;

  @override
  void initState() {
    super.initState();
    _attach();
  }

  void _attach() {
    _bounds = widget.origin.bounds;
    _opened = widget.animation.isCompleted;
    _progress = CurvedAnimation(
      parent: widget.animation,
      curve: wenyouStandardMotionCurve,
      reverseCurve: wenyouExitMotionCurve,
    );
    widget.animation.addStatusListener(_statusChanged);
  }

  void _statusChanged(AnimationStatus status) {
    if (status == AnimationStatus.completed) _opened = true;
    if (status == AnimationStatus.reverse && _opened) {
      _bounds = widget.origin.returnBounds(context);
      _opened = false;
    }
  }

  @override
  void didUpdateWidget(WenyouCardTransition oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.animation != oldWidget.animation) {
      oldWidget.animation.removeStatusListener(_statusChanged);
      _progress.dispose();
      _attach();
    }
  }

  @override
  void dispose() {
    widget.animation.removeStatusListener(_statusChanged);
    _progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    final disabled = wenyouAnimationsDisabled(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        final full = Offset.zero & size;
        final start = size == widget.origin.size ? _bounds : null;
        final t = disabled ? 1.0 : _progress.value;
        final rect = Rect.lerp(start ?? full, full, t)!;
        final scale = math.max(
          rect.width / size.width,
          rect.height / size.height,
        );
        final corners = widget.origin.corners * (1 - t * t);
        final outline = corners.toRRect(rect);
        final expanding = start != null && t > 0 && t < 1;
        // 先盖住原卡片的文字再显出正文。退场沿同一路径，避免两层字叠印。
        const cover = Interval(0, .16);
        const content = Interval(.16, .8);
        final reveal = start == null ? t : content.transform(t);
        final matrix = Matrix4.identity()
          ..translateByDouble(
            rect.center.dx - size.width * scale / 2,
            rect.top,
            0,
            1,
          )
          ..scaleByDouble(scale, scale, 1, 1);
        return ColoredBox(
          color: Theme.of(context).colorScheme.scrim.withValues(
            alpha: start == null ? 0 : .4 * t * (1 - t),
          ),
          child: ClipRRect(
            clipBehavior: t == 1 || start == null ? Clip.none : Clip.antiAlias,
            clipper: _CardOutline(outline),
            // 夜间列表和详情可能同色。沿原卡片轮廓画一条短暂的内边，
            // 无需模糊阴影，也不在逐帧变化的矩形内重新排版。
            child: CustomPaint(
              foregroundPainter: expanding && rect.shortestSide > 2
                  ? _CardEdge(
                      outline,
                      tokens.border.withValues(
                        alpha: tokens.border.a * 2.4 * t * (1 - t),
                      ),
                    )
                  : null,
              child: ColoredBox(
                color: expanding
                    ? Color.lerp(
                        tokens.panel,
                        tokens.background,
                        t,
                      )!.withValues(alpha: cover.transform(t))
                    : Colors.transparent,
                child: Transform(
                  transform: matrix,
                  child: IgnorePointer(
                    ignoring: reveal < 1,
                    child: Opacity(opacity: reveal, child: widget.child),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _CardOutline extends CustomClipper<RRect> {
  const _CardOutline(this.shape);
  final RRect shape;

  @override
  RRect getClip(Size size) => shape;

  @override
  bool shouldReclip(_CardOutline oldClipper) => shape != oldClipper.shape;
}

class _CardEdge extends CustomPainter {
  const _CardEdge(this.shape, this.color);
  final RRect shape;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRRect(
      shape.deflate(.5),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_CardEdge oldDelegate) =>
      shape != oldDelegate.shape || color != oldDelegate.color;
}
