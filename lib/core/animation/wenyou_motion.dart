import 'package:flutter/material.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';

/// Foundation motion curves shared by route and in-page state transitions.
const wenyouStandardMotionCurve = Cubic(0.2, 0.8, 0.2, 1);
const wenyouExitMotionCurve = Cubic(0.4, 0, 1, 1);

Duration wenyouMotionDuration(BuildContext context, Duration duration) =>
    wenyouAnimationsDisabled(context) ? Duration.zero : duration;

bool wenyouAnimationsDisabled(BuildContext context) {
  return (MediaQuery.maybeDisableAnimationsOf(context) ?? false) ||
      WidgetsBinding
          .instance
          .platformDispatcher
          .accessibilityFeatures
          .disableAnimations;
}

/// 菜单、对话框和短提示共用轻量过渡。底部面板移动距离更长，
/// 保留系统跟手拖动，只调整松手后的缓动与默认进退时间。
AnimationStyle wenyouOverlayMotion(BuildContext context, {bool sheet = false}) {
  if (wenyouAnimationsDisabled(context)) return AnimationStyle.noAnimation;
  return AnimationStyle(
    curve: wenyouStandardMotionCurve,
    reverseCurve: wenyouExitMotionCurve,
    duration: sheet
        ? WenyouFoundationMotion.slow
        : WenyouFoundationMotion.standard,
    reverseDuration: sheet
        ? WenyouFoundationMotion.standard
        : WenyouFoundationMotion.fast,
  );
}
