import 'package:flutter/material.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/core/animation/wenyou_motion.dart';

/// 保持卡片的布局、转场起点和整块命中区不动，只让内容轻微下沉。
/// 由 InkWell 仲裁滚动与子按钮手势，避免划过列表时整排卡片跟着缩放。
class WenyouCardButton extends StatefulWidget {
  const WenyouCardButton({
    required this.onTap,
    required this.child,
    this.borderRadius,
    this.excludeFromSemantics = false,
    super.key,
  });

  final VoidCallback? onTap;
  final Widget child;
  final BorderRadius? borderRadius;
  final bool excludeFromSemantics;

  @override
  State<WenyouCardButton> createState() => _WenyouCardButtonState();
}

class _WenyouCardButtonState extends State<WenyouCardButton> {
  bool _pressed = false;
  bool _opening = false;

  void _highlight(bool value) {
    if (!mounted || _pressed == value) return;
    setState(() => _pressed = value);
  }

  void _activate() {
    final onTap = widget.onTap;
    if (onTap == null || _opening || ModalRoute.isCurrentOf(context) == false) {
      return;
    }
    // 首次点击立即响应。仅合并导航树更新前同一帧内的重复激活。
    _opening = true;
    WidgetsBinding.instance.addPostFrameCallback((_) => _opening = false);
    WidgetsBinding.instance.ensureVisualUpdate();
    onTap();
  }

  @override
  Widget build(BuildContext context) {
    final animate = widget.onTap != null && !wenyouAnimationsDisabled(context);
    return InkWell(
      borderRadius: widget.borderRadius,
      onTap: widget.onTap == null ? null : _activate,
      excludeFromSemantics: widget.excludeFromSemantics,
      splashFactory: NoSplash.splashFactory,
      onHighlightChanged: _highlight,
      child: AnimatedScale(
        scale: animate && _pressed ? .987 : 1,
        duration: !animate
            ? Duration.zero
            : _pressed
            ? WenyouFoundationMotion.fast
            : WenyouFoundationMotion.standard,
        curve: wenyouStandardMotionCurve,
        // 只更新按压变换，避免每帧重画卡片内的封面、正文和图标。
        child: RepaintBoundary(child: widget.child),
      ),
    );
  }
}
