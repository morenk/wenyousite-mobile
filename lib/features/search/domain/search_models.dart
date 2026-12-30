import 'package:wenyousite_mobile/core/media/media_audio.dart';
import 'package:wenyousite_mobile/core/media/media_display.dart';
import 'package:wenyousite_mobile/features/thread_feed/thread_feed_models.dart';
import 'package:wenyousite_mobile/features/thread_identity/identity_models.dart';

enum SearchResultTab {
  overview('综合', '一次查看主题、用户和正文摘要'),
  moments('动态', '搜索公开动态标题与正文'),
  threads('主题', '搜索公开主题标题'),
  users('用户', '搜索未注销用户名'),
  posts('楼层', '搜索正文、楼层和楼中楼');

  const SearchResultTab(this.label, this.description);

  final String label;
  final String description;
}

typedef SearchThreadResult = ThreadFeedCardModel;

class SearchUserResult {
  const SearchUserResult({
    required this.id,
    required this.username,
    this.avatarUrl,
    this.bio,
  });

  final String id;
  final String username;
  final String? avatarUrl;
  final String? bio;
}

class SearchPostResult {
  const SearchPostResult({
    required this.id,
    required this.content,
    this.mediaDisplays = const {},
    this.mediaAudios = const {},
    required this.preview,
    required this.authorId,
    required this.authorName,
    this.rpIdentity,
    required this.threadId,
    required this.threadTitle,
    required this.subthreadId,
    required this.subthreadTitle,
    required this.createdAt,
    this.isBody = false,
    this.floorNumber,
    this.parentPostId,
  });

  final String id;
  final bool isBody;
  final int? floorNumber;
  final String? parentPostId;
  final String content;
  final Map<String, MediaDisplay> mediaDisplays;
  final Map<String, MediaAudio> mediaAudios;
  final String preview;
  final String authorId;
  final String authorName;
  final RpIdentity? rpIdentity;
  String get authorDisplayName => rpIdentity?.nickname ?? authorName;
  String get authorLabel =>
      rpIdentity == null ? authorName : '${rpIdentity!.nickname}（$authorName）';
  final String threadId;
  final String threadTitle;
  final String subthreadId;
  final String subthreadTitle;
  final DateTime createdAt;
}

class SearchOverviewResult {
  const SearchOverviewResult({
    required this.threads,
    required this.users,
    required this.posts,
  });

  final List<SearchThreadResult> threads;
  final List<SearchUserResult> users;
  final List<SearchPostResult> posts;

  bool get isEmpty => threads.isEmpty && users.isEmpty && posts.isEmpty;
}
