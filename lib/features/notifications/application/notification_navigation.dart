import 'package:wenyousite_mobile/app/app_route_locations.dart';
import 'package:wenyousite_mobile/features/notifications/domain/notification_models.dart';

String? notificationTargetLocation(NotificationTarget target) {
  if (!target.canOpen) return null;
  return switch (target.kind) {
    NotificationTargetKind.post => AppRouteLocations.postTarget(
      target.threadId!,
      target.postId!,
      parentPostId: target.parentPostId,
    ),
    NotificationTargetKind.thread => AppRouteLocations.thread(target.threadId!),
    NotificationTargetKind.moment => AppRouteLocations.moment(
      target.momentId!,
      commentId: target.momentCommentId,
    ),
    NotificationTargetKind.user => AppRouteLocations.user(target.userId!),
    NotificationTargetKind.none || NotificationTargetKind.unknown => null,
  };
}
