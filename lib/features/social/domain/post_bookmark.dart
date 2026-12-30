class PostBookmark {
  const PostBookmark({
    required this.postId,
    required this.threadId,
    required this.threadTitle,
    required this.subthreadTitle,
    required this.preview,
    this.parentPostId,
    this.floorNumber,
    this.replyNumber,
  });

  final String postId;
  final String threadId;
  final String threadTitle;
  final String subthreadTitle;
  final String preview;
  final String? parentPostId;
  final int? floorNumber;
  final int? replyNumber;

  String get locationLabel {
    final floor = floorNumber;
    final reply = replyNumber;
    final parts = [
      if (subthreadTitle.isNotEmpty) subthreadTitle,
      if (floor != null) '第 $floor 楼' else if (parentPostId == null) '楼层',
      if (parentPostId != null) reply == null ? '楼中楼' : '第 $reply 条回复',
    ];
    return parts.join(' · ');
  }
}
