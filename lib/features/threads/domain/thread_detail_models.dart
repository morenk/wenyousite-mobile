import 'package:wenyousite_mobile/core/media/media_audio.dart';
import 'package:wenyousite_mobile/core/media/media_display.dart';
import 'package:wenyousite_mobile/core/models/discussion_content_weight.dart';
import 'package:wenyousite_mobile/features/thread_identity/identity_models.dart';

class ThreadAuthorModel {
  const ThreadAuthorModel({
    required this.id,
    required this.username,
    required this.level,
    this.avatarUrl,
    this.rpIdentity,
  });

  final String id;
  final String username;
  final int level;
  final String? avatarUrl;
  final RpIdentity? rpIdentity;
  String get displayName => rpIdentity?.nickname ?? username;
  String? get displayAvatarUrl =>
      rpIdentity != null ? rpIdentity!.avatarUrl : avatarUrl;
}

enum ThreadDetailStatus {
  recruiting('招募中'),
  closed('已停招'),
  finished('已完结'),
  unknown('状态未知');

  const ThreadDetailStatus(this.label);

  final String label;
}

class ThreadDiceRollModel {
  const ThreadDiceRollModel({
    required this.nodeId,
    required this.notation,
    required this.results,
    required this.total,
  });

  final String nodeId;
  final String notation;
  final List<int> results;
  final int total;
}

class ThreadBodyModel {
  const ThreadBodyModel({
    required this.markdown,
    this.mediaDisplays = const {},
    this.mediaAudios = const {},
    this.mentionLabels = const {},
    this.author,
    this.postId,
    this.version,
    this.diceRolls = const [],
  });

  final String markdown;
  final Map<String, MediaDisplay> mediaDisplays;
  final Map<String, MediaAudio> mediaAudios;
  final Map<String, String> mentionLabels;
  final ThreadAuthorModel? author;
  final String? postId;
  final int? version;
  final List<ThreadDiceRollModel> diceRolls;
  int get contentWeight => discussionContentWeight(
    text: markdown,
    labels: mentionLabels.values,
    mediaCount: mediaDisplays.length + mediaAudios.length,
  );
}

class ThreadTagModel {
  const ThreadTagModel({required this.id, required this.name});

  final String id;
  final String name;
}

class ThreadSubthreadModel {
  const ThreadSubthreadModel({
    required this.id,
    required this.title,
    required this.sortOrder,
    required this.postCount,
    required this.postingPolicyLabel,
    this.lastPostAt,
    this.body,
  });

  final String id;
  final String title;
  final int sortOrder;
  final int postCount;
  final String postingPolicyLabel;
  final DateTime? lastPostAt;
  final ThreadBodyModel? body;
}

class ThreadDetailModel {
  const ThreadDetailModel({
    required this.id,
    required this.title,
    required this.owner,
    required this.status,
    required this.isPrivate,
    required this.isPinned,
    required this.viewCount,
    required this.likeCount,
    required this.tipTotal,
    required this.memberCount,
    required this.playerCount,
    required this.postCount,
    required this.tags,
    required this.subthreads,
    required this.createdAt,
    required this.updatedAt,
    this.isLiked = false,
    this.isBookmarked = false,
    this.bookmarkId,
    this.bookmarkCount,
    this.subscriberCount,
    this.hasAutomaticUpdates = false,
    this.canManageThread = false,
    this.isCurrentUserPlayer = false,
    this.isCurrentUserOwner = false,
    this.currentUserId,
    this.categorySlug,
    this.defaultSubthreadId,
    this.rpIdentityEnabled,
  });

  final String id;
  final String title;
  final ThreadAuthorModel owner;
  final String? categorySlug;
  final ThreadDetailStatus status;
  final bool isPrivate;
  final bool isPinned;
  final int viewCount;
  final int likeCount;
  final bool isLiked;
  final bool isBookmarked;
  final String? bookmarkId;
  final int? bookmarkCount;
  final int? subscriberCount;
  final bool hasAutomaticUpdates;
  final bool canManageThread;
  final bool isCurrentUserPlayer;
  final bool isCurrentUserOwner;
  final String? currentUserId;
  final String tipTotal;
  final int memberCount;
  final int playerCount;
  final int postCount;
  final List<ThreadTagModel> tags;
  final List<ThreadSubthreadModel> subthreads;
  final String? defaultSubthreadId;
  final bool? rpIdentityEnabled;
  bool get supportsRpIdentity => rpIdentityEnabled != null;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// 只更新总数，保留当前互动投影及阅读元信息。
  ThreadDetailModel withActionCounts({
    required int? bookmarkCount,
    required int? subscriberCount,
  }) => ThreadDetailModel(
    id: id,
    title: title,
    owner: owner,
    categorySlug: categorySlug,
    status: status,
    isPrivate: isPrivate,
    isPinned: isPinned,
    viewCount: viewCount,
    likeCount: likeCount,
    isLiked: isLiked,
    isBookmarked: isBookmarked,
    bookmarkId: bookmarkId,
    hasAutomaticUpdates: hasAutomaticUpdates,
    canManageThread: canManageThread,
    isCurrentUserPlayer: isCurrentUserPlayer,
    isCurrentUserOwner: isCurrentUserOwner,
    currentUserId: currentUserId,
    tipTotal: tipTotal,
    memberCount: memberCount,
    playerCount: playerCount,
    postCount: postCount,
    tags: tags,
    subthreads: subthreads,
    defaultSubthreadId: defaultSubthreadId,
    rpIdentityEnabled: rpIdentityEnabled,
    createdAt: createdAt,
    updatedAt: updatedAt,
    bookmarkCount: bookmarkCount,
    subscriberCount: subscriberCount,
  );

  ThreadSubthreadModel? subthreadById(String? id) {
    if (id == null) return null;
    for (final subthread in subthreads) {
      if (subthread.id == id) return subthread;
    }
    return null;
  }

  String? preferredSubthreadId([String? currentId]) {
    if (subthreadById(currentId) != null) return currentId;
    if (subthreadById(defaultSubthreadId) != null) return defaultSubthreadId;
    return subthreads.isEmpty ? null : subthreads.first.id;
  }
}

class ThreadReplyModel {
  const ThreadReplyModel({
    required this.id,
    required this.author,
    required this.body,
    required this.createdAt,
    this.editedAt,
    required this.isDeleted,
    this.version = 1,
    this.replyToUsername,
    this.replyToPostId,
    this.replyNumber,
  });

  final String id;
  final ThreadAuthorModel author;
  final ThreadBodyModel body;
  final DateTime createdAt;
  final DateTime? editedAt;
  final bool isDeleted;
  final int version;
  final String? replyToUsername;
  final String? replyToPostId;
  final int? replyNumber;
}

class ThreadFloorModel {
  const ThreadFloorModel({
    required this.id,
    required this.floorNumber,
    required this.author,
    required this.body,
    required this.createdAt,
    this.editedAt,
    required this.isDeleted,
    required this.replyCount,
    required this.replies,
    this.version = 1,
    this.pinnedAt,
  });

  final String id;
  final int? floorNumber;
  final ThreadAuthorModel author;
  final ThreadBodyModel body;
  final DateTime createdAt;
  final DateTime? editedAt;
  final bool isDeleted;
  final int replyCount;
  final List<ThreadReplyModel> replies;
  final int version;
  final DateTime? pinnedAt;

  bool get isPinned => pinnedAt != null;
  int get contentWeight =>
      body.contentWeight +
      replies.fold(0, (sum, reply) => sum + reply.body.contentWeight);
}

class ThreadPostTargetModel {
  const ThreadPostTargetModel({
    required this.requestedPostId,
    required this.threadId,
    required this.subthreadId,
    required this.floor,
    this.focusedReplyId,
  });

  final String requestedPostId;
  final String threadId;
  final String subthreadId;
  final ThreadFloorModel floor;
  final String? focusedReplyId;
}

class ThreadLatestPostModel {
  const ThreadLatestPostModel({
    required this.id,
    required this.threadId,
    required this.subthreadId,
    required this.createdAt,
    this.parentPostId,
  });

  final String id;
  final String threadId;
  final String subthreadId;
  final String? parentPostId;
  final DateTime createdAt;
}

enum ThreadFloorOrder {
  oldest('OLDEST', '最早在前'),
  newest('NEWEST', '最新在前');

  const ThreadFloorOrder(this.apiValue, this.label);

  final String apiValue;
  final String label;
}

List<ThreadFloorModel> sortThreadFloors(
  Iterable<ThreadFloorModel> floors,
  ThreadFloorOrder order,
) {
  final sorted = floors.toList()
    ..sort((left, right) {
      final leftPinnedAt = left.pinnedAt;
      final rightPinnedAt = right.pinnedAt;
      if (leftPinnedAt != null && rightPinnedAt == null) return -1;
      if (leftPinnedAt == null && rightPinnedAt != null) return 1;
      if (leftPinnedAt != null && rightPinnedAt != null) {
        final comparison = rightPinnedAt.compareTo(leftPinnedAt);
        return comparison != 0 ? comparison : right.id.compareTo(left.id);
      }
      final leftNumber = left.floorNumber;
      final rightNumber = right.floorNumber;
      if (leftNumber == null && rightNumber == null) return 0;
      if (leftNumber == null) return 1;
      if (rightNumber == null) return -1;
      final comparison = leftNumber.compareTo(rightNumber);
      return order == ThreadFloorOrder.oldest ? comparison : -comparison;
    });
  return List.unmodifiable(sorted);
}
