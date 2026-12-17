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

/// 保留真实来源供更正详情地址时复用。没有来源的路由不会继承上次的卡片。
class WenyouCardTransition extends StatelessWidget {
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
  Widget build(BuildContext context) =>
      WenyouPageExpansion(origin: origin, animation: animation, child: child);
}

/// 全屏页面只改变窗口轮廓和绘制变换。ModalRoute 已缓存正文并提供
/// RepaintBoundary，转场帧不再通过 LayoutBuilder 重新请求布局。
class WenyouPageExpansion extends StatefulWidget {
  const WenyouPageExpansion({
    required this.animation,
    required this.child,
    this.origin,
    this.surface,
    super.key,
  });

  final WenyouCardOrigin? origin;
  final Color? surface;
  final Animation<double> animation;
  final Widget child;

  @override
  State<WenyouPageExpansion> createState() => _WenyouPageExpansionState();
}

class _WenyouPageExpansionState extends State<WenyouPageExpansion> {
  late CurvedAnimation _progress;
  Rect? _bounds;
  bool _opened = false;

  @override
  void initState() {
    super.initState();
    _attach();
  }

  void _attach() {
    _bounds = widget.origin?.bounds;
    _opened = widget.animation.isCompleted;
    _progress = CurvedAnimation(
      parent: widget.animation,
      curve: const _ExpansionCurve(),
      reverseCurve: const _ExpansionCurve(closing: true),
    );
    if (widget.origin != null) {
      widget.animation.addStatusListener(_statusChanged);
    }
  }

  void _detach(WenyouPageExpansion old) {
    if (old.origin != null) old.animation.removeStatusListener(_statusChanged);
    _progress.dispose();
  }

  void _statusChanged(AnimationStatus status) {
    if (status == AnimationStatus.completed) _opened = true;
    if (status == AnimationStatus.reverse && _opened) {
      _bounds = widget.origin?.returnBounds(context);
      _opened = false;
    }
  }

  @override
  void didUpdateWidget(WenyouPageExpansion oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(widget.animation, oldWidget.animation) ||
        widget.origin != oldWidget.origin) {
      _detach(oldWidget);
      _attach();
    }
  }

  @override
  void dispose() {
    _detach(widget);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = wenyouAnimationsDisabled(context) ? 1.0 : _progress.value;
    final tokens = context.wenyouTokens;
    final origin = widget.origin;
    final bounds =
        origin != null && origin.size == MediaQuery.maybeSizeOf(context)
        ? _bounds
        : null;
    final moving = t > 0 && t < 1;
    final outline = _PageOutline(
      bounds,
      bounds == null
          ? BorderRadius.circular(tokens.radiusPanel)
          : origin!.corners,
      t,
    );
    // 双列卡片按宽度展开，详情的标题始终跟随卡片左上角。极窄来源限制最小
    // 绘制比例。正文排版、布局宽度和图片解码尺寸不跟随绘制矩阵变化。
    final remaining = 1 - t;
    final matrix = Matrix4.identity();
    var startScale = _centerScale;
    if (bounds != null) {
      final size = origin!.size;
      final fit = math.max(
        bounds.width / size.width,
        bounds.height / size.height,
      );
      startScale = math.max(.4, fit);
      matrix.translateByDouble(
        bounds.left * remaining,
        bounds.top * remaining,
        0,
        1,
      );
    }
    final scale = 1 - (1 - startScale) * remaining;
    matrix.scaleByDouble(scale, scale, 1, 1);

    // 先遮住旧文字，再撤掉新页面上方的实色遮片。正文只在 0/1 之间切换，
    // 无需让两套文字叠印，或为整页半透明内容申请中间缓冲区。
    final reveal = const Interval(_handoff, .56).transform(t);
    final lift = 4 * t * remaining;
    return ColoredBox(
      color: moving
          ? Theme.of(context).colorScheme.scrim.withValues(alpha: .11 * lift)
          : Colors.transparent,
      child: CustomPaint(
        foregroundPainter: moving
            ? _PageSurface(
                outline,
                widget.surface ?? tokens.background,
                tokens.border,
                reveal,
                lift,
              )
            : null,
        child: ClipRRect(
          clipBehavior: t == 1 ? Clip.none : Clip.antiAlias,
          clipper: outline,
          child: Transform(
            alignment: bounds == null ? Alignment.center : Alignment.topLeft,
            transform: matrix,
            child: IgnorePointer(
              ignoring: reveal < 1,
              child: Opacity(opacity: reveal == 0 ? 0 : 1, child: widget.child),
            ),
          ),
        ),
      ),
    );
  }
}

const _centerScale = .9;
const _handoff = .065;

/// 长行程在起步时渐进加速，再交给 Foundation 缓动收尾。
/// CurvedAnimation 在未完成时折返会保留原方向，轮廓、正文和遮罩共用一条时间线。
class _ExpansionCurve extends Curve {
  const _ExpansionCurve({this.closing = false});
  final bool closing;

  @override
  double transformInternal(double t) => closing
      ? wenyouExitMotionCurve.transform(1 - (1 - t) * (1 - t))
      : wenyouStandardMotionCurve.transform(t * (.08 + .92 * t));
}

class _PageOutline extends CustomClipper<RRect> {
  const _PageOutline(this.source, this.corners, this.progress);

  final Rect? source;
  final BorderRadius corners;
  final double progress;

  @override
  RRect getClip(Size size) {
    final full = Offset.zero & size;
    final start =
        source ??
        Rect.fromCenter(
          center: full.center,
          width: size.width * _centerScale,
          height: size.height * _centerScale,
        );
    return (corners * (1 - progress * progress)).toRRect(
      Rect.lerp(start, full, progress)!,
    );
  }

  @override
  bool shouldReclip(_PageOutline oldClipper) =>
      progress != oldClipper.progress ||
      source != oldClipper.source ||
      corners != oldClipper.corners;
}

class _PageSurface extends CustomPainter {
  const _PageSurface(
    this.outline,
    this.surface,
    this.border,
    this.reveal,
    this.lift,
  );

  final _PageOutline outline;
  final Color surface;
  final Color border;
  final double reveal;
  final double lift;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    final shape = outline.getClip(size);
    if (reveal < 1) {
      final cover = const Interval(0, _handoff).transform(outline.progress);
      paint.color = surface.withValues(alpha: cover * (1 - reveal));
      canvas.drawRRect(shape, paint);
    }
    if (shape.shortestSide <= 2) return;
    // 同色的暗面板以细轮廓区分前后层，不用模糊阴影。
    paint
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = border.withValues(alpha: border.a * .55 * lift);
    canvas.drawRRect(shape, paint);
  }

  @override
  bool shouldRepaint(_PageSurface oldDelegate) =>
      outline.shouldReclip(oldDelegate.outline) ||
      border != oldDelegate.border ||
      surface != oldDelegate.surface;
}
