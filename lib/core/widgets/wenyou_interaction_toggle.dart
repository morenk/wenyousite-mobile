import 'dart:async';

import 'package:flutter/material.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/wenyou_text_styles.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';
import 'package:wenyousite_mobile/core/animation/wenyou_motion.dart';
import 'package:wenyousite_mobile/core/storage/interaction_feedback.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_compact_action_content.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_progress_indicator.dart';

enum WenyouInteractionKind { like, bookmark }

class WenyouInteractionToggle extends StatelessWidget {
  const WenyouInteractionToggle({
    required this.kind,
    required this.selected,
    required this.semanticLabel,
    this.pending = false,
    this.onPressed,
    this.supporting,
    this.iconSize = 20,
    this.padding,
    this.expand = false,
    this.stackSupporting = false,
    this.interactive = true,
    super.key,
  });

  final WenyouInteractionKind kind;
  final bool selected;
  final bool pending;
  final VoidCallback? onPressed;
  final String semanticLabel;
  final Widget? supporting;
  final double iconSize;
  final EdgeInsetsGeometry? padding;
  final bool expand;
  final bool stackSupporting;
  final bool interactive;

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    final visualSelected = interactive && selected;
    final foreground = visualSelected
        ? kind == WenyouInteractionKind.like
              ? tokens.like
              : tokens.bookmark
        : tokens.mutedText;
    final enabled = interactive && onPressed != null && !pending;
    final inlineContent = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Stack(
          clipBehavior: Clip.none,
          children: [
            WenyouInteractionIcon(
              kind: kind,
              selected: visualSelected,
              size: iconSize,
              color: foreground,
            ),
            if (pending)
              Positioned(
                right: -4,
                top: -4,
                child: SizedBox.square(
                  dimension: 9,
                  child: WenyouCircularProgressIndicator(
                    strokeWidth: 1.5,
                    color: foreground,
                  ),
                ),
              ),
          ],
        ),
        if (supporting != null) ...[
          SizedBox(width: tokens.space4),
          DefaultTextStyle.merge(
            style: Theme.of(context).textTheme.wenyouCaption.copyWith(
              color: visualSelected ? tokens.text : tokens.mutedText,
            ),
            child: supporting!,
          ),
        ],
      ],
    );
    final content = stackSupporting
        ? WenyouCompactActionContent(
            icon: inlineContent.children.first,
            supporting: supporting == null ? null : inlineContent.children.last,
          )
        : inlineContent;
    return Semantics(
      button: interactive,
      enabled: interactive ? enabled : null,
      toggled: interactive ? selected : null,
      label: semanticLabel,
      excludeSemantics: true,
      child: Opacity(
        opacity: interactive && onPressed == null && !pending
            ? WenyouIconControlContract.disabledContentOpacity
            : 1,
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(tokens.radiusControl),
          child: InkWell(
            onTap: enabled
                ? () {
                    unawaited(InteractionFeedback.device.pulse());
                    onPressed!();
                  }
                : null,
            borderRadius: BorderRadius.circular(tokens.radiusControl),
            overlayColor: WidgetStateProperty.resolveWith((states) {
              if (states.contains(WidgetState.pressed)) {
                return foreground.withValues(
                  alpha: WenyouIconControlContract.pressedStateLayerOpacity,
                );
              }
              if (states.contains(WidgetState.hovered) ||
                  states.contains(WidgetState.focused)) {
                return foreground.withValues(
                  alpha: WenyouIconControlContract.hoverStateLayerOpacity,
                );
              }
              return null;
            }),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minWidth: tokens.minimumTouchTarget,
                minHeight: tokens.minimumTouchTarget,
              ),
              child: Padding(
                padding:
                    padding ?? EdgeInsets.symmetric(horizontal: tokens.space8),
                child: content,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class WenyouInteractionIcon extends StatelessWidget {
  const WenyouInteractionIcon({
    required this.kind,
    required this.selected,
    required this.color,
    this.size = 20,
    super.key,
  });

  final WenyouInteractionKind kind;
  final bool selected;
  final Color color;
  final double size;

  String get semanticId => kind == WenyouInteractionKind.like
      ? WenyouIconIds.actionLike
      : WenyouIconIds.actionBookmark;

  @override
  Widget build(BuildContext context) {
    final icon = WenyouIcon(
      semanticId,
      size: size,
      color: color,
      variant: selected ? WenyouIconVariant.filled : WenyouIconVariant.outline,
    );
    if (wenyouAnimationsDisabled(context)) return icon;
    // 切换时只轻抬图标，保持计数、命中区域和读屏状态即时更新。
    return TweenAnimationBuilder<double>(
      tween: Tween(end: selected ? 1 : 0),
      duration: WenyouFoundationMotion.standard,
      curve: wenyouStandardMotionCurve,
      child: icon,
      builder: (context, t, child) => Transform.scale(
        scale: 1 + .28 * t * (1 - t),
        transformHitTests: false,
        child: child,
      ),
    );
  }
}
