import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:wenyousite_mobile/app/app_route_locations.dart';
import 'package:wenyousite_mobile/core/navigation/wenyou_feedback_visibility.dart';
import 'package:wenyousite_mobile/core/navigation/wenyou_page_transitions.dart';
import 'package:wenyousite_mobile/features/app_shell/application/maintenance_notice_controller.dart';
import 'package:wenyousite_mobile/features/app_shell/presentation/app_scaffold.dart';
import 'package:wenyousite_mobile/features/app_shell/presentation/maintenance_notice_banner.dart';
import 'package:wenyousite_mobile/features/app_shell/presentation/message_center_page.dart';
import 'package:wenyousite_mobile/features/app_shell/presentation/mobile_update_settings_link.dart';
import 'package:wenyousite_mobile/features/home/presentation/home_page.dart';
import 'package:wenyousite_mobile/features/moments/application/moment_controllers.dart';
import 'package:wenyousite_mobile/features/moments/domain/moment_models.dart';
import 'package:wenyousite_mobile/features/moments/presentation/moment_feed_page.dart';
import 'package:wenyousite_mobile/features/users/presentation/me_content_dashboard.dart';
import 'package:wenyousite_mobile/features/users/presentation/me_page.dart';

RouteBase buildAppShellRoute(
  Ref ref, {
  required WenyouFeedbackVisibility feedbackVisibility,
}) {
  return StatefulShellRoute.indexedStack(
    pageBuilder: (context, state, navigationShell) => wenyouInstantPage<void>(
      key: state.pageKey,
      child: AppScaffold(navigationShell: navigationShell),
    ),
    branches: [
      StatefulShellBranch(
        observers: [feedbackVisibility.createObserver()],
        routes: [
          GoRoute(
            path: AppRoutePaths.home,
            name: AppRouteNames.home,
            builder: (context, state) => HomePage(
              announcement: const MaintenanceNoticeBanner(),
              onRefreshAnnouncement: () => ref
                  .read(maintenanceNoticeControllerProvider.notifier)
                  .refresh(),
            ),
          ),
        ],
      ),
      StatefulShellBranch(
        observers: [feedbackVisibility.createObserver()],
        routes: [
          GoRoute(
            path: AppRoutePaths.moments,
            name: AppRouteNames.moments,
            builder: (context, state) => const MomentFeedPage(),
          ),
        ],
      ),
      StatefulShellBranch(
        observers: [feedbackVisibility.createObserver()],
        routes: [
          GoRoute(
            path: AppRoutePaths.notifications,
            name: AppRouteNames.notifications,
            builder: (context, state) => MessageCenterPage(
              requestedSection: state.uri.queryParameters['section'],
              requestEntry: switch (state.extra) {
                final MessageRequestEntry entry => entry,
                _ => null,
              },
            ),
          ),
        ],
      ),
      StatefulShellBranch(
        observers: [feedbackVisibility.createObserver()],
        routes: [
          GoRoute(
            path: AppRoutePaths.me,
            name: AppRouteNames.me,
            builder: (context, state) => MePage(
              updateSettingsEntry: const MobileUpdateSettingsLink(),
              userMoments: MeUserMomentsIntegration(
                builder: (userId) => MomentFeedList(
                  target: MomentFeedTarget.user(userId),
                  emptyTitle: '还没有发布动态',
                  emptyMessage: '',
                  pullToRefreshEnabled: false,
                ),
                refresh: (userId) => ref
                    .read(
                      momentFeedControllerProvider(
                        MomentFeedTarget.user(userId),
                      ).notifier,
                    )
                    .refresh(),
              ),
            ),
          ),
        ],
      ),
    ],
  );
}
