import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';
import 'package:wenyousite_mobile/core/animation/wenyou_motion.dart';
import 'package:wenyousite_mobile/core/navigation/wenyou_card_transition.dart';

export 'package:wenyousite_mobile/core/navigation/wenyou_card_transition.dart'
    show WenyouCardOrigin;

const _pageEnterDuration = WenyouFoundationMotion.slow;
const _pageExitDuration = WenyouFoundationMotion.standard;

/// Transient navigation intent that must never be persisted in a route URL.
enum WenyouRouteTransitionIntent { instantFallback }

/// 页面、卡片和全屏任务共用同一对时长。系统设置变化后新路由立即生效。
class WenyouPageTransitionsBuilder extends PageTransitionsBuilder {
  const WenyouPageTransitionsBuilder();

  @override
  Duration get transitionDuration =>
      _platformAnimationsDisabled ? Duration.zero : _pageEnterDuration;

  @override
  Duration get reverseTransitionDuration =>
      _platformAnimationsDisabled ? Duration.zero : _pageExitDuration;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return WenyouPageExpansion(animation: animation, child: child);
  }
}

/// Creates a declarative page that deliberately has no route transition.
NoTransitionPage<T> wenyouInstantPage<T>({
  required LocalKey key,
  required Widget child,
}) {
  return NoTransitionPage<T>(key: key, child: child);
}

/// 卡片只提供展开的起点，直达、分享、普通链接由主题提供相同的转场。
GoRoute wenyouCardRoute({
  required String path,
  required String name,
  required GoRouterWidgetBuilder builder,
}) => GoRoute(
  path: path,
  name: name,
  pageBuilder: (context, state) {
    final child = Builder(builder: (context) => builder(context, state));
    final origin = state.extra;
    if (origin == WenyouRouteTransitionIntent.instantFallback) {
      return wenyouInstantPage<void>(key: state.pageKey, child: child);
    }
    final arguments = {...state.pathParameters, ...state.uri.queryParameters};
    if (origin is! WenyouCardOrigin ||
        Theme.of(context).platform != TargetPlatform.android) {
      return MaterialPage<Object?>(
        key: state.pageKey,
        name: name,
        arguments: arguments,
        restorationId: state.pageKey.value,
        child: child,
      );
    }
    return CustomTransitionPage<Object?>(
      key: state.pageKey,
      name: name,
      arguments: arguments,
      restorationId: state.pageKey.value,
      transitionDuration: wenyouMotionDuration(context, _pageEnterDuration),
      reverseTransitionDuration: wenyouMotionDuration(
        context,
        _pageExitDuration,
      ),
      transitionsBuilder: (context, animation, _, child) =>
          WenyouCardTransition(
            origin: origin,
            animation: animation,
            child: child,
          ),
      child: child,
    );
  },
);

/// iOS / macOS 仍由平台管理全屏任务。
Future<T?> pushWenyouFullscreenPage<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  RouteSettings? settings,
}) {
  final platform = Theme.of(context).platform;
  final route =
      platform == TargetPlatform.iOS || platform == TargetPlatform.macOS
      ? MaterialPageRoute<T>(
          settings: settings,
          fullscreenDialog: true,
          builder: builder,
        )
      : wenyouFullscreenRoute<T>(
          context: context,
          surface: context.wenyouTokens.imageViewerBackground,
          builder: builder,
          settings: settings,
        );
  return Navigator.of(context).push<T>(route);
}

Route<T> wenyouFullscreenRoute<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  RouteSettings? settings,
  Color? surface,
}) {
  return PageRouteBuilder<T>(
    settings: settings,
    fullscreenDialog: true,
    transitionDuration: wenyouMotionDuration(context, _pageEnterDuration),
    reverseTransitionDuration: wenyouMotionDuration(context, _pageExitDuration),
    pageBuilder: (context, animation, secondaryAnimation) => builder(context),
    transitionsBuilder: (context, animation, secondaryAnimation, child) =>
        WenyouPageExpansion(
          animation: animation,
          surface: surface,
          child: child,
        ),
  );
}

/// 已由外层 Sheet 管理过渡的嵌套任务路由，保持透明且不重复动画。
Route<T> wenyouSheetContentRoute<T>({
  required RouteSettings settings,
  required WidgetBuilder builder,
}) => PageRouteBuilder<T>(
  settings: settings,
  opaque: false,
  transitionDuration: Duration.zero,
  reverseTransitionDuration: Duration.zero,
  pageBuilder: (context, _, _) => builder(context),
);

bool get _platformAnimationsDisabled => WidgetsBinding
    .instance
    .platformDispatcher
    .accessibilityFeatures
    .disableAnimations;
