import 'package:wenyousite_mobile/features/thread_identity/identity_models.dart';

enum NotificationKind {
  reply,
  mention,
  newPost,
  threadCreated,
  follow,
  like,
  tip,
  levelUp,
  system,
  unknown,
}

enum NotificationTargetKind { post, thread, moment, user, none, unknown }

enum NotificationTargetState {
  active,
  contentDeleted,
  userDeactivated,
  noTarget,
  unknown,
}

class NotificationActor {
  const NotificationActor({
    required this.id,
    required this.username,
    required this.level,
    this.avatarUrl,
    this.isDeleted = false,
  });

  final String id;
  final String username;
  final int level;
  final String? avatarUrl;
  final bool isDeleted;
}

class NotificationPayload {
  const NotificationPayload({
    this.title,
    this.action,
    this.actorName,
    this.rpIdentity,
    this.replyTargetUserId,
    this.replyTargetName,
    this.preview,
    this.subthreadTitle,
    this.threadTitle,
    this.momentTitle,
    this.totalCount,
  });

  final String? title;
  final String? action;
  final String? actorName;
  final RpIdentity? rpIdentity;
  final String? replyTargetUserId;
  final String? replyTargetName;
  final String? preview;
  final String? subthreadTitle;
  final String? threadTitle;
  final String? momentTitle;
  final int? totalCount;
}

class NotificationTarget {
  const NotificationTarget({
    required this.kind,
    this.state = NotificationTargetState.active,
    this.threadId,
    this.postId,
    this.parentPostId,
    this.momentId,
    this.momentCommentId,
    this.userId,
    this.deletedHint,
  });

  final NotificationTargetKind kind;
  final NotificationTargetState state;
  final String? threadId;
  final String? postId;
  final String? parentPostId;
  final String? momentId;
  final String? momentCommentId;
  final String? userId;
  final String? deletedHint;

  static final _threadId = RegExp(r'^[a-zA-Z0-9_-]{1,200}$');

  bool get canOpen =>
      state == NotificationTargetState.active &&
      deletedHint == null &&
      switch (kind) {
        NotificationTargetKind.post => threadId != null && postId != null,
        NotificationTargetKind.thread => _threadId.hasMatch(threadId ?? ''),
        NotificationTargetKind.user => userId != null,
        NotificationTargetKind.moment => momentId != null,
        _ => false,
      };
}

class NotificationListItem {
  const NotificationListItem({
    required this.id,
    required this.recipientUserId,
    required this.kind,
    required this.content,
    required this.target,
    required this.isRead,
    required this.createdAt,
    this.payload,
    this.actor,
  });

  final String id;
  final String recipientUserId;
  final NotificationKind kind;
  final String content;
  final NotificationPayload? payload;
  final NotificationTarget target;
  final NotificationActor? actor;
  final bool isRead;
  final DateTime createdAt;

  NotificationListItem copyWith({bool? isRead}) {
    return NotificationListItem(
      id: id,
      recipientUserId: recipientUserId,
      kind: kind,
      content: content,
      payload: payload,
      target: target,
      actor: actor,
      isRead: isRead ?? this.isRead,
      createdAt: createdAt,
    );
  }
}
