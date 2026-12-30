import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:wenyousite_mobile/app/app_route_access.dart';
import 'package:wenyousite_mobile/app/app_route_locations.dart';
import 'package:wenyousite_mobile/app/internal_location.dart';
import 'package:wenyousite_mobile/app/routes/account_routes.dart';
import 'package:wenyousite_mobile/app/routes/app_shell_routes.dart';
import 'package:wenyousite_mobile/app/routes/auth_routes.dart';
import 'package:wenyousite_mobile/app/routes/content_routes.dart';
import 'package:wenyousite_mobile/app/wenyou_router_delegate.dart';
import 'package:wenyousite_mobile/core/diagnostics/failure_diagnostics.dart';
import 'package:wenyousite_mobile/core/navigation/wenyou_feedback_visibility.dart';
import 'package:wenyousite_mobile/core/network/network_providers.dart';
import 'package:wenyousite_mobile/core/network/session_controller.dart';
import 'package:wenyousite_mobile/features/settings/application/account_deletion_controller.dart';

final feedbackVisibilityProvider = Provider<WenyouFeedbackVisibility>((ref) {
  final visibility = WenyouFeedbackVisibility();
  ref.onDispose(visibility.dispose);
  return visibility;
});

final appRouterProvider = Provider<GoRouter>((ref) {
  final feedbackVisibility = ref.watch(feedbackVisibilityProvider);
  final diagnostics = ref.watch(failureDiagnosticsProvider);
  final router = GoRouter(
    observers: [feedbackVisibility.createObserver()],
    initialLocation: AppRouteLocations.home,
    redirect: (context, state) {
      return resolveSessionRedirect(
        session: ref.read(sessionControllerProvider),
        matchedLocation: state.matchedLocation,
        uri: state.uri,
        accountCleanupPending:
            state.matchedLocation == AppRoutePaths.deleteAccount &&
            ref.read(accountDeletionControllerProvider).remoteDeletionConfirmed,
      );
    },
    routes: [
      buildAppShellRoute(ref, feedbackVisibility: feedbackVisibility),
      ...buildContentRoutes(),
      ...buildAccountRoutes(ref),
      ...buildAuthRoutes(),
    ],
  );
  ref.listen(sessionControllerProvider, (_, _) => router.refresh());
  ref.onDispose(bindRouterDiagnostics(router, diagnostics));
  ref.onDispose(router.dispose);
  return router;
});

final appRouterConfigProvider = Provider<RouterConfig<RouteMatchList>>((ref) {
  final router = ref.watch(appRouterProvider);
  final delegate = WenyouRouterDelegate(router);
  ref.onDispose(delegate.dispose);
  return RouterConfig(
    routeInformationProvider: router.routeInformationProvider,
    routeInformationParser: router.routeInformationParser,
    routerDelegate: delegate,
    backButtonDispatcher: RootBackButtonDispatcher(),
  );
});

void Function() bindRouterDiagnostics(
  GoRouter router,
  FailureDiagnostics diagnostics,
) {
  void updateDiagnosticScreen() {
    // 只记录代码定义的路由名称，不读取 URI、参数、搜索词或实体 ID。
    diagnostics.screen = router.routerDelegate.currentConfiguration.isNotEmpty
        ? router.state.name
        : null;
  }

  router.routerDelegate.addListener(updateDiagnosticScreen);
  updateDiagnosticScreen();
  return () {
    router.routerDelegate.removeListener(updateDiagnosticScreen);
    diagnostics.screen = null;
  };
}

String? resolveSessionRedirect({
  required SessionState session,
  required String matchedLocation,
  required Uri uri,
  bool accountCleanupPending = false,
}) {
  // This route exposes only local cleanup after irreversible deletion. It
  // must remain reachable without credentials when secure storage fails.
  if (accountCleanupPending && matchedLocation == AppRoutePaths.deleteAccount) {
    return null;
  }
  final access = AppRouteAccessPolicy.forLocation(matchedLocation);
  final isGuestOnlyAuth = access == AppRouteAccess.guestOnly;
  // 被撤销的会话仍需通过公开表单申诉，申诉凭据由该页独立获取。
  if (session.status == SessionStatus.invalidated &&
      !isGuestOnlyAuth &&
      matchedLocation != AppRoutePaths.moderationAppeals) {
    return AppRouteLocations.login(returnTo: uri.toString());
  }
  if (!session.isAuthenticated && access == AppRouteAccess.authenticated) {
    return AppRouteLocations.login(returnTo: uri.toString());
  }
  if (session.isAuthenticated && isGuestOnlyAuth) {
    return sanitizeReturnLocation(uri.queryParameters['returnTo']);
  }
  return null;
}
