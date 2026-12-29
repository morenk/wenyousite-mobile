import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/core/animation/wenyou_motion.dart';
import 'package:wenyousite_mobile/core/navigation/wenyou_card_transition.dart';

export 'package:wenyousite_mobile/core/navigation/wenyou_card_transition.dart'
    show WenyouCardOrigin;

/// Transient navigation intent that must never be persisted in a route URL.
enum WenyouRouteTransitionIntent { instantFallback }

/// The single page transition used by ordinary Android navigation routes.
class WenyouPageTransitionsBuilder extends PageTransitionsBuilder {
  const WenyouPageTransitionsBuilder();

  @override
  Duration get transitionDuration => _platformAnimationsDisabled
      ? Duration.zero
      : WenyouFoundationMotion.standard;

  @override
  Duration get reverseTransitionDuration => transitionDuration;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (wenyouAnimationsDisabled(context)) return child;

    return _WenyouRouteTransition(animation: animation, child: child);
  }
}

/// Creates a declarative page that deliberately has no route transition.
NoTransitionPage<T> wenyouInstantPage<T>({
  required LocalKey key,
  required Widget child,
}) {
  return NoTransitionPage<T>(key: key, child: child);
}

/// 仅本次点击携带的阅读上下文，不写入地址、历史参数或分享链接。
abstract interface class WenyouCardNavigation {
  WenyouCardOrigin? get origin;
  Widget wrap(Widget child);
}

/// 同一个详情入口可以来自列表、分享链接或通知。只有显式携带卡片来源
/// 的点击才展开。页面身份、业务参数、返回结果都沿用 go_router。
GoRoute wenyouCardRoute({
  required String path,
  required String name,
  required GoRouterWidgetBuilder builder,
}) => GoRoute(
  path: path,
  name: name,
  pageBuilder: (context, state) {
    final page = Builder(builder: (context) => builder(context, state));
    final intent = state.extra;
    final child = intent is WenyouCardNavigation ? intent.wrap(page) : page;
    final origin = intent is WenyouCardNavigation ? intent.origin : intent;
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
      transitionDuration: wenyouMotionDuration(
        context,
        WenyouFoundationMotion.slow,
      ),
      reverseTransitionDuration: wenyouMotionDuration(
        context,
        WenyouFoundationMotion.standard,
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

/// Pushes a full-screen task with the shared lightweight modal transition.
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
          builder: builder,
          settings: settings,
        );
  return Navigator.of(context).push<T>(route);
}

Route<T> wenyouFullscreenRoute<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  RouteSettings? settings,
}) {
  final duration = wenyouAnimationsDisabled(context)
      ? Duration.zero
      : WenyouFoundationMotion.fast;
  return PageRouteBuilder<T>(
    settings: settings,
    fullscreenDialog: true,
    transitionDuration: duration,
    reverseTransitionDuration: duration,
    pageBuilder: (context, animation, secondaryAnimation) => builder(context),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (wenyouAnimationsDisabled(context)) return child;
      return _WenyouRouteTransition(
        animation: animation,
        fullscreen: true,
        child: child,
      );
    },
  );
}

/// 路由每帧都可能调用 transitionsBuilder。复用 CurvedAnimation 的方向
/// 状态和父级监听，保证进入途中返回也沿原曲线折返。
class _WenyouRouteTransition extends StatefulWidget {
  const _WenyouRouteTransition({
    required this.animation,
    required this.child,
    this.fullscreen = false,
  });

  final Animation<double> animation;
  final Widget child;
  final bool fullscreen;

  @override
  State<_WenyouRouteTransition> createState() => _WenyouRouteTransitionState();
}

class _WenyouRouteTransitionState extends State<_WenyouRouteTransition> {
  late CurvedAnimation _curve;
  late Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();
    _attach();
  }

  @override
  void didUpdateWidget(_WenyouRouteTransition oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(widget.animation, oldWidget.animation)) {
      _curve.dispose();
      _attach();
    }
  }

  void _attach() {
    _curve = CurvedAnimation(
      parent: widget.animation,
      curve: wenyouStandardMotionCurve,
      reverseCurve: wenyouExitMotionCurve,
    );
    _slide = _curve.drive(Tween(begin: const Offset(1, 0), end: Offset.zero));
  }

  @override
  void dispose() {
    _curve.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.fullscreen
      ? FadeTransition(opacity: _curve, child: widget.child)
      : SlideTransition(
          position: _slide,
          textDirection: Directionality.of(context),
          child: widget.child,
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
