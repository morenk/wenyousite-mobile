enum MentionCandidateRelation { following, player, owner, collaborator }

class MentionCandidate {
  const MentionCandidate({
    required this.id,
    required this.username,
    required this.relation,
    this.rpNickname,
    this.candidateKey,
    this.targetIdentityId,
    this.mentionHref,
    this.mentionLabel,
    this.avatarUrl,
  });

  final String id;
  final String username;
  final MentionCandidateRelation relation;
  final String? rpNickname;
  final String? candidateKey;
  final String? targetIdentityId;
  final String? mentionHref;
  final String? mentionLabel;
  final String? avatarUrl;

  String get key => candidateKey ?? id;
  String get sourceHref => mentionHref ?? '/users/$id';
  bool get isRole => targetIdentityId != null || rpNickname != null;
  bool get isExplicitAccount =>
      mentionHref?.endsWith('?identityMode=ACCOUNT') == true;

  String get displayName => mentionLabel ?? rpNickname ?? username;
  String get label => '@$displayName';
  String get supportingLabel =>
      isRole ? '@$username · $relationLabel' : relationLabel;

  String get relationLabel => switch (relation) {
    MentionCandidateRelation.following => '我关注的人',
    MentionCandidateRelation.player => '帖内玩家',
    MentionCandidateRelation.owner => '楼主',
    MentionCandidateRelation.collaborator => '协作者',
  };
}

class MentionCandidatesResult {
  const MentionCandidatesResult({
    required this.users,
    required this.canMentionAllPlayers,
    this.identitiesUnavailable = false,
  });

  const MentionCandidatesResult.empty()
    : users = const [],
      identitiesUnavailable = false,
      canMentionAllPlayers = false;

  final List<MentionCandidate> users;
  final bool canMentionAllPlayers;
  final bool identitiesUnavailable;

  /// 全体玩家是独立授权项，不受角色新写开关影响。
  bool showAllPlayers(String query) =>
      canMentionAllPlayers && '全体玩家'.contains(query);

  List<MentionCandidate> get visibleUsers =>
      identitiesUnavailable ? const [] : users;
}

class ActiveMentionQuery {
  const ActiveMentionQuery({
    required this.start,
    required this.end,
    required this.query,
  });

  final int start;
  final int end;
  final String query;

  int get length => end - start;

  @override
  bool operator ==(Object other) =>
      other is ActiveMentionQuery &&
      other.start == start &&
      other.end == end &&
      other.query == query;

  @override
  int get hashCode => Object.hash(start, end, query);
}

final _mentionWordPattern = RegExp(r'[\p{L}\p{M}\p{N}_@\\]$', unicode: true);
final _invalidMentionCharacter = RegExp(
  r'[\[\]\\<>\uFFFC\p{Cc}\p{Cs}\p{Zl}\p{Zp}]',
  unicode: true,
);

// 查询最多 24 个码点，另留 @ 和可能占两个 UTF-16 单元的前置字符。
const mentionQueryWindow = 24 * 2 + 1 + 2;

ActiveMentionQuery? detectActiveMentionQuery(String plainText, int cursor) {
  if (cursor <= 0 || cursor > plainText.length) return null;
  // 最近一个 @ 如果不合法，不能回溯到更早的 @ 并吞掉中间正文。
  final at = plainText.lastIndexOf('@', cursor - 1);
  if (at < 0 || cursor - at - 1 > 48) return null;
  if (at > 0 &&
      _mentionWordPattern.hasMatch(
        plainText.substring(at > 1 ? at - 2 : 0, at),
      )) {
    return null;
  }
  final query = plainText.substring(at + 1, cursor);
  if (_invalidMentionCharacter.hasMatch(query) || query.runes.length > 24) {
    return null;
  }
  return ActiveMentionQuery(start: at, end: cursor, query: query);
}
