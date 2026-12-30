import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wenyou_api/wenyou_api.dart';
import 'package:wenyousite_mobile/core/markdown/markdown_content.dart';
import 'package:wenyousite_mobile/core/models/cursor_page.dart';
import 'package:wenyousite_mobile/core/network/api_call.dart';
import 'package:wenyousite_mobile/core/network/api_failure.dart';
import 'package:wenyousite_mobile/core/network/api_request_policy.dart';
import 'package:wenyousite_mobile/core/network/media_audio_mapper.dart';
import 'package:wenyousite_mobile/core/network/media_display_mapper.dart';
import 'package:wenyousite_mobile/core/network/network_providers.dart';
import 'package:wenyousite_mobile/features/moments/data/moment_search_mapper.dart';
import 'package:wenyousite_mobile/features/moments/domain/moment_models.dart';
import 'package:wenyousite_mobile/features/search/application/search_repository_ports.dart';
import 'package:wenyousite_mobile/features/search/domain/search_models.dart';
import 'package:wenyousite_mobile/features/thread_feed/thread_feed_mapping.dart';
import 'package:wenyousite_mobile/features/thread_feed/thread_feed_models.dart';
import 'package:wenyousite_mobile/features/thread_identity/identity_mapping.dart';

export 'package:wenyousite_mobile/features/search/application/search_repository_ports.dart'
    show SearchRepository, searchRepositoryProvider;

class ApiSearchRepository implements SearchRepository {
  ApiSearchRepository(this._api);

  final SearchApi _api;

  @override
  Future<SearchOverviewResult> searchOverview(String query) {
    return runApiCall(() async {
      final data = (await _api.searchSearch(
        q: _query(query),
        extra: ApiRequestPolicy.standard.extra,
      )).data?.data;
      if (data == null) {
        throw const ApiFailure(userMessage: '搜索失败，请稍后重试。');
      }
      return SearchOverviewResult(
        threads: List.unmodifiable(data.threads.map(_mapThread)),
        users: List.unmodifiable(data.users.map(_mapUser)),
        posts: List.unmodifiable(data.posts.map(_mapPost)),
      );
    });
  }

  @override
  Future<CursorPage<MomentCard>> searchMoments(
    String query, {
    String? cursor,
    int limit = 20,
  }) {
    _validatePage(limit);
    return runApiCall(() async {
      final envelope = (await _api.searchSearchMoments(
        q: _contentQuery(query),
        cursor: _optionalText(cursor),
        limit: limit,
      )).data;
      if (envelope == null) {
        throw const ApiFailure(userMessage: '动态搜索失败，请稍后重试。');
      }
      final items = envelope.data
          .map(MomentSearchMapper.map)
          .toList(growable: false);
      _validateUnique(items.map((item) => item.id), '动态搜索结果');
      return CursorPage(
        items: List.unmodifiable(items),
        cursor: _pageCursor(envelope.meta.cursor, envelope.meta.hasMore),
        hasMore: envelope.meta.hasMore,
      );
    });
  }

  @override
  Future<CursorPage<SearchThreadResult>> searchThreads(
    String query, {
    String? cursor,
    int limit = 20,
  }) {
    _validatePage(limit);
    return runApiCall(() async {
      final envelope = (await _api.searchSearchThreads(
        q: _query(query),
        cursor: _optionalText(cursor),
        limit: limit,
        extra: ApiRequestPolicy.standard.extra,
      )).data;
      if (envelope == null) {
        throw const ApiFailure(userMessage: '主题搜索失败，请稍后重试。');
      }
      final items = envelope.data.map(_mapThread).toList(growable: false);
      _validateUnique(items.map((item) => item.id), '主题搜索结果');
      return CursorPage(
        items: List.unmodifiable(items),
        cursor: _pageCursor(envelope.meta.cursor, envelope.meta.hasMore),
        hasMore: envelope.meta.hasMore,
      );
    });
  }

  @override
  Future<List<SearchUserResult>> searchUsers(String query) {
    return runApiCall(() async {
      final response = await _api.searchSearchUsers(
        q: _query(query),
        extra: ApiRequestPolicy.standard.extra,
      );
      final data = response.data?.data;
      if (data == null) {
        throw const ApiFailure(userMessage: '用户搜索失败，请稍后重试。');
      }
      return List.unmodifiable(data.map(_mapUser));
    });
  }

  @override
  Future<CursorPage<SearchPostResult>> searchPosts(
    String query, {
    String? cursor,
    int limit = 20,
  }) {
    _validatePage(limit);
    return runApiCall(() async {
      final response = await _api.searchSearchPosts(
        includeBody: true,
        q: _contentQuery(query),
        cursor: _optionalText(cursor),
        limit: limit,
        extra: ApiRequestPolicy.standard.extra,
      );
      final envelope = response.data;
      if (envelope == null) {
        throw const ApiFailure(userMessage: '正文搜索失败，请稍后重试。');
      }
      final items = envelope.data
          .map((dto) => _mapPost(dto, includeBody: true))
          .toList(growable: false);
      _validateUnique(items.map((item) => item.id), '正文搜索结果');
      return CursorPage(
        items: List.unmodifiable(items),
        cursor: _pageCursor(envelope.meta.cursor, envelope.meta.hasMore),
        hasMore: envelope.meta.hasMore,
      );
    });
  }

  @override
  Future<CursorPage<SearchPostResult>> searchThreadPosts(
    String threadId,
    String query, {
    String? cursor,
    int limit = 20,
  }) {
    final id = _requiredText(threadId, '主题 ID');
    _validatePage(limit);
    return runApiCall(() async {
      final envelope = (await _api.threadSearchSearchPosts(
        includeBody: true,
        threadId: id,
        q: _contentQuery(query),
        cursor: _optionalText(cursor),
        limit: limit,
      )).data;
      if (envelope == null) {
        throw const ApiFailure(userMessage: '主题内搜索失败，请稍后重试。');
      }
      final items = envelope.data
          .map((dto) => _mapPost(dto, includeBody: true))
          .toList(growable: false);
      if (items.any((item) => item.threadId != id)) {
        throw const ApiFailure(userMessage: '搜索结果已经变化，请重新搜索。');
      }
      _validateUnique(items.map((item) => item.id), '主题内搜索结果');
      return CursorPage(
        items: List.unmodifiable(items),
        cursor: _pageCursor(envelope.meta.cursor, envelope.meta.hasMore),
        hasMore: envelope.meta.hasMore,
      );
    });
  }

  SearchThreadResult _mapThread(SearchThreadResponseDto dto) {
    final preview = dto.preview.trim();
    return SearchThreadResult(
      id: dto.id,
      title: dto.title.trim().isEmpty ? '未命名主题' : dto.title.trim(),
      categorySlug: dto.category,
      status: _mapThreadStatus(dto.status),
      isPinned: dto.pinned,
      isPrivate:
          dto.visibility == SearchThreadResponseDtoVisibilityEnum.PRIVATE,
      isPublished: dto.published,
      ownerId: dto.owner.id,
      ownerName: dto.owner.username,
      ownerAvatarUrl: _safeHttpUrl(
        mapAvatarDisplayUrl(dto.owner.avatar, dto.owner.avatarDisplay),
      ),
      ownerLevel: dto.owner.level.toInt(),
      createdAt: dto.createdAt,
      lastActivityAt: latestThreadActivityAt(
        updatedAt: dto.updatedAt,
        defaultSubthreadLastPostAt: dto.defaultSubthread?.lastPostAt,
      ),
      preview: preview.isEmpty ? null : preview,
      tags: dto.topicTags
          .map(
            (relation) =>
                ThreadFeedTag(id: relation.tag.id, name: relation.tag.name),
          )
          .toList(growable: false),
      memberCount: dto.count.members.toInt(),
      playerCount: dto.count.players.toInt(),
      postCount: dto.count.posts.toInt(),
      tipTotal: dto.tipTotal,
      coverImageUrls: dto.coverImages
          .map(_safeHttpUrl)
          .whereType<String>()
          .take(1)
          .toList(growable: false),
      coverMedia: mapThreadFeedCoverMedia(dto.coverMedia, dto.coverImages),
    );
  }

  ThreadFeedStatus _mapThreadStatus(SearchThreadResponseDtoStatusEnum value) {
    if (value == SearchThreadResponseDtoStatusEnum.RECRUITING) {
      return ThreadFeedStatus.recruiting;
    }
    if (value == SearchThreadResponseDtoStatusEnum.CLOSED) {
      return ThreadFeedStatus.closed;
    }
    if (value == SearchThreadResponseDtoStatusEnum.FINISHED) {
      return ThreadFeedStatus.finished;
    }
    return ThreadFeedStatus.unknown;
  }

  SearchUserResult _mapUser(SearchUserResponseDto dto) {
    final bio = dto.bio?.trim();
    return SearchUserResult(
      id: dto.id,
      username: dto.username,
      avatarUrl: _safeHttpUrl(
        mapAvatarDisplayUrl(dto.avatar, dto.avatarDisplay),
      ),
      bio: bio == null || bio.isEmpty ? null : bio,
    );
  }

  SearchPostResult _mapPost(
    SearchPostResponseDto dto, {
    bool includeBody = false,
  }) {
    final body = dto.kind == SearchPostResponseDtoKindEnum.BODY;
    if ((body &&
            (!includeBody ||
                dto.floorNumber != null ||
                dto.parentPostId != null)) ||
        (!body && dto.kind != SearchPostResponseDtoKindEnum.FLOOR) ||
        dto.id.trim().isEmpty ||
        dto.thread.id.trim().isEmpty ||
        dto.subthread.id.trim().isEmpty) {
      throw ApiFailure.contractViolation(
        userMessage: '搜索结果已变化，请重新搜索。',
        diagnosticCode: 'search.invalid_target',
      );
    }
    return SearchPostResult(
      isBody: body,
      id: dto.id,
      floorNumber: dto.floorNumber?.toInt(),
      parentPostId: dto.parentPostId,
      content: dto.content,
      mediaDisplays: mapMarkdownMediaDisplays(dto.mediaDisplays),
      mediaAudios: mapMediaAudios(dto.mediaAudios),
      preview: MarkdownContent.toPlainTextPreview(
        dto.content,
        // 摘要在排版时按实际宽度截取。预先截取前 180 字会漏掉后文命中。
        maxLength: 10000,
        mentionLabels: mapMentionIdentityLabels(dto.mentionIdentities),
      ),
      authorId: dto.author.id,
      authorName: dto.author.username,
      rpIdentity: mapRpIdentity(dto.author.rpIdentity),
      threadId: dto.thread.id,
      threadTitle: dto.thread.title,
      subthreadId: dto.subthread.id,
      subthreadTitle: dto.subthread.title,
      createdAt: dto.createdAt,
    );
  }

  String? _safeHttpUrl(String? value) {
    if (value == null) return null;
    final uri = Uri.tryParse(value);
    if (uri == null || (uri.scheme != 'https' && uri.scheme != 'http')) {
      return null;
    }
    return value;
  }

  String _query(String value) {
    final query = value.trim();
    if (query.isEmpty || query.runes.length > 100) {
      throw const ApiFailure(userMessage: '搜索关键词需要 1～100 个字符。');
    }
    return query;
  }

  String _contentQuery(String value) {
    final query = _query(value);
    if (query.runes.length < 2) {
      throw const ApiFailure(userMessage: '正文和动态搜索至少需要 2 个字符。');
    }
    return query;
  }

  String _requiredText(String value, String label) {
    final normalized = value.trim();
    if (normalized.isEmpty) throw ApiFailure(userMessage: '$label不能为空。');
    return normalized;
  }

  String? _optionalText(String? value) {
    // 空白游标不能继续加载；有效游标必须原样交还。
    return value == null || value.trim().isEmpty ? null : value;
  }

  void _validatePage(int limit) {
    if (limit < 1 || limit > 20) {
      throw const ApiFailure(userMessage: '搜索结果暂时无法显示，请重新搜索。');
    }
  }

  String? _pageCursor(String? cursor, bool hasMore) {
    final safe = _optionalText(cursor);
    if (hasMore && safe == null) {
      throw const ApiFailure(userMessage: '搜索结果已失效，请重新搜索。');
    }
    return safe;
  }

  void _validateUnique(Iterable<String> ids, String label) {
    final list = ids.toList(growable: false);
    if (list.toSet().length != list.length) {
      throw ApiFailure(userMessage: '$label暂时无法显示，请重新搜索。');
    }
  }
}

final apiSearchRepositoryProvider = Provider<SearchRepository>((ref) {
  return ApiSearchRepository(ref.watch(wenyouApiProvider).getSearchApi());
});
