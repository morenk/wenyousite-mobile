import 'package:dio/dio.dart';
import 'package:flutter/material.dart' hide SearchController;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:wenyou_api/wenyou_api.dart';
import 'package:wenyousite_mobile/app/app_theme.dart';
import 'package:wenyousite_mobile/core/network/api_failure.dart';
import 'package:wenyousite_mobile/features/moments/data/moment_search_mapper.dart';
import 'package:wenyousite_mobile/features/search/application/search_controller.dart';
import 'package:wenyousite_mobile/features/search/data/search_repository.dart';
import 'package:wenyousite_mobile/features/search/presentation/thread_post_search_page.dart';
import 'package:wenyousite_mobile/features/thread_feed/thread_feed_models.dart';

import '../../support/thread_cover_fixtures.dart';

void main() {
  testWidgets('楼层搜索完整字体和彩色正文经真实仓储和列表只展示默认摘要', (tester) async {
    const source =
        '<span data-wenyou-font-v1="wenkai" data-wenyou-color-v1="#D14343">**中文😀** [链接](https://example.com) `a < b`</span>';
    final api = _MockSearchApi();
    when(
      () => api.searchSearch(q: '中文', extra: const {}),
    ).thenAnswer((_) async => _overviewResponse(content: source));
    when(
      () => api.searchSearchPosts(
        includeBody: true,
        q: '中文',
        cursor: null,
        limit: 20,
        extra: const {},
      ),
    ).thenAnswer((_) async => _postsResponse(content: source));
    when(
      () => api.threadSearchSearchPosts(
        includeBody: true,
        threadId: 'thread-1',
        q: '中文',
        cursor: null,
        limit: 20,
      ),
    ).thenAnswer((_) async => _threadPostsResponse(content: source));
    final repository = ApiSearchRepository(api);
    final overview = await repository.searchOverview('中文');
    final global = await repository.searchPosts('中文');
    final thread = await repository.searchThreadPosts('thread-1', '中文');
    for (final result in [
      overview.posts.single,
      global.items.single,
      thread.items.single,
    ]) {
      expect(result.content, source);
      expect(result.preview, '中文😀 链接 a < b');
    }
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          threadPostSearchControllerProvider.overrideWith(
            (ref, id) => ThreadPostSearchController(repository, id),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const ThreadPostSearchPage(threadId: 'thread-1'),
        ),
      ),
    );
    await tester.enterText(
      find.byKey(const Key('thread-search-query-input')),
      '中文',
    );
    await tester.tap(find.byKey(const Key('thread-search-submit')));
    await tester.pumpAndSettle();
    expect(find.text('中文😀 链接 a < b'), findsOneWidget);
    expect(find.textContaining('data-wenyou-color-v1'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  test('仅全站和帖内正文请求启用 BODY，末尾命中保留可见文案，拒绝无效目标', () async {
    final source = '${'前文' * 120}**星海**';
    final api = _MockSearchApi();
    final repository = ApiSearchRepository(api);
    final body = _postDto(content: source).rebuild(
      (b) => b
        ..kind = SearchPostResponseDtoKindEnum.BODY
        ..floorNumber = null,
    );
    var result = body;
    when(
      () => api.searchSearchPosts(
        q: '星海',
        includeBody: true,
        cursor: null,
        limit: 20,
        extra: const {},
      ),
    ).thenAnswer((_) async => _postsResponse(post: result));
    when(
      () => api.threadSearchSearchPosts(
        q: '星海',
        threadId: 'thread-1',
        includeBody: true,
        cursor: null,
        limit: 20,
      ),
    ).thenAnswer((_) async => _threadPostsResponse(post: result));
    for (final page in [
      await repository.searchPosts('星海'),
      await repository.searchThreadPosts('thread-1', '星海'),
    ]) {
      expect(page.items.single.isBody, isTrue);
      expect(page.items.single.floorNumber, isNull);
      expect(page.items.single.subthreadId, 'subthread-1');
      expect(page.items.single.preview, endsWith('星海'));
    }
    for (final invalid in [
      body.rebuild((b) => b.floorNumber = 7),
      body.rebuild((b) => b.parentPostId = 'parent'),
      body.rebuild((b) => b.subthread.id = ''),
      body.rebuild(
        (b) => b.kind = SearchPostResponseDtoKindEnum.unknownDefaultOpenApi,
      ),
    ]) {
      result = invalid;
      await expectLater(
        repository.searchPosts('星海'),
        throwsA(isA<ApiFailure>()),
      );
      await expectLater(
        repository.searchThreadPosts('thread-1', '星海'),
        throwsA(isA<ApiFailure>()),
      );
    }
  });

  test('动态搜索保留后端只读互动权限', () {
    final dto = _momentsResponse().data!.data.single.rebuild(
      (b) => b.canInteract = false,
    );
    expect(MomentSearchMapper.map(dto).canInteract, isFalse);
  });
  test('动态搜索接收后端合法40码点标题', () {
    final title = '😀' * 40;
    final dto = _momentsResponse().data!.data.single.rebuild(
      (b) => b.title = title,
    );
    expect(MomentSearchMapper.map(dto).title, title);
  });
  test('搜索仓库映射综合、动态、分类与主题内结果契约', () async {
    final api = _MockSearchApi();
    when(
      () => api.searchSearch(q: '星海', extra: const {}),
    ).thenAnswer((_) async => _overviewResponse());
    when(
      () =>
          api.searchSearchMoments(q: '星海', cursor: 'moment-cursor-1', limit: 6),
    ).thenAnswer((_) async => _momentsResponse());
    when(
      () => api.searchSearchThreads(
        q: '星海',
        cursor: ' 上一页 ',
        limit: 20,
        extra: const {},
      ),
    ).thenAnswer((_) async => _threadsResponse());
    when(
      () => api.searchSearchUsers(q: '星海', extra: const {}),
    ).thenAnswer((_) async => _usersResponse());
    when(
      () => api.searchSearchPosts(
        includeBody: true,
        q: '星海',
        cursor: 'cursor-1',
        limit: 7,
        extra: const {},
      ),
    ).thenAnswer((_) async => _postsResponse());
    when(
      () => api.threadSearchSearchPosts(
        includeBody: true,
        threadId: 'thread-1',
        q: '星海',
        cursor: 'cursor-1',
        limit: 7,
      ),
    ).thenAnswer((_) async => _threadPostsResponse());
    final repository = ApiSearchRepository(api);

    final overview = await repository.searchOverview('  星海  ');
    final moments = await repository.searchMoments(
      '  星海  ',
      cursor: 'moment-cursor-1',
      limit: 6,
    );
    final threads = await repository.searchThreads('  星海  ', cursor: ' 上一页 ');
    final users = await repository.searchUsers('  星海  ');
    final posts = await repository.searchPosts(
      '  星海  ',
      cursor: 'cursor-1',
      limit: 7,
    );
    final threadPosts = await repository.searchThreadPosts(
      ' thread-1 ',
      '  星海  ',
      cursor: 'cursor-1',
      limit: 7,
    );

    expect(overview.threads.single.title, '星海旅团');
    expect(overview.users.single.username, '温柔测试员');
    expect(overview.posts.single.id, 'post-7');
    expect(moments.items.single.title, '星海动态');
    expect(moments.items.single.author.level, 3);
    expect(moments.cursor, 'moment-cursor-2');
    expect(threads.cursor, '下一页');
    expect(threads.hasMore, isTrue);
    expect(threads.items.single.title, '星海旅团');
    expect(threads.items.single.ownerName, '已注销用户');
    expect(threads.items.single.status, ThreadFeedStatus.recruiting);
    expect(threads.items.single.preview, '向星海出发');
    expect(threads.items.single.tags.single.name, '太空歌剧');
    expect(threads.items.single.coverImageUrls, [
      'https://cdn.example.com/cover.jpg',
    ]);
    expect(threads.items.single.memberCount, 5);
    expect(threads.items.single.coverMedia?.previewVariants.single.width, 480);
    expect(
      overview.threads.single.coverMedia?.previewVariants.single.width,
      480,
    );
    expect(
      threads.items.single.coverMedia?.animationUrl,
      'https://cdn.example.com/cover.jpg',
    );
    expect(
      overview.threads.single.coverMedia?.staticUrl,
      'https://cdn.example.com/cover_poster.webp',
    );
    expect(users.single.username, '温柔测试员');
    expect(users.single.avatarUrl, isNull);
    expect(users.single.bio, isNull);
    expect(posts.cursor, 'cursor-2');
    expect(posts.hasMore, isTrue);
    expect(posts.items.single.floorNumber, 7);
    expect(posts.items.single.preview, '星海正文 [图片]');
    expect(posts.items.single.threadTitle, '星海旅团');
    expect(threadPosts.items.single.threadId, 'thread-1');
  });

  test('动态搜索拒绝不安全封面，主题内搜索拒绝跨主题结果', () async {
    final api = _MockSearchApi();
    when(
      () => api.searchSearchMoments(q: '星海', cursor: null, limit: 20),
    ).thenAnswer((_) async => _momentsResponse(unsafeCover: true));
    when(
      () => api.threadSearchSearchPosts(
        includeBody: true,
        threadId: 'thread-1',
        q: '星海',
        cursor: null,
        limit: 20,
      ),
    ).thenAnswer((_) async => _threadPostsResponse(postThreadId: 'thread-2'));
    final repository = ApiSearchRepository(api);

    await expectLater(
      repository.searchMoments('星海'),
      throwsA(isA<ApiFailure>()),
    );
    await expectLater(
      repository.searchThreadPosts('thread-1', '星海'),
      throwsA(isA<ApiFailure>()),
    );
  });
}

class _MockSearchApi extends Mock implements SearchApi {}

Response<SearchSearchThreads200Response> _threadsResponse() {
  return Response(
    requestOptions: RequestOptions(path: '/api/v1/search/threads'),
    data: SearchSearchThreads200Response(
      (response) => response
        ..code = ApiSuccessEnvelopeCodeEnum.number0
        ..message = 'ok'
        ..meta.update(
          (meta) => meta
            ..cursor = '下一页'
            ..hasMore = true,
        )
        ..data.add(_threadDto()),
    ),
  );
}

Response<SearchSearchUsers200Response> _usersResponse() {
  return Response(
    requestOptions: RequestOptions(path: '/api/v1/search/users'),
    data: SearchSearchUsers200Response(
      (response) => response
        ..code = ApiSuccessEnvelopeCodeEnum.number0
        ..message = 'ok'
        ..data.add(_userDto()),
    ),
  );
}

Response<SearchSearchPosts200Response> _postsResponse({
  String? content,
  SearchPostResponseDto? post,
}) {
  return Response(
    requestOptions: RequestOptions(path: '/api/v1/search/posts'),
    data: SearchSearchPosts200Response(
      (response) => response
        ..code = ApiSuccessEnvelopeCodeEnum.number0
        ..message = 'ok'
        ..meta.update(
          (meta) => meta
            ..cursor = 'cursor-2'
            ..hasMore = true,
        )
        ..data.add(post ?? _postDto(content: content)),
    ),
  );
}

Response<SearchSearch200Response> _overviewResponse({String? content}) {
  return Response(
    requestOptions: RequestOptions(path: '/api/v1/search'),
    data: SearchSearch200Response(
      (response) => response
        ..code = ApiSuccessEnvelopeCodeEnum.number0
        ..message = 'ok'
        ..data.update(
          (data) => data
            ..threads.add(_threadDto())
            ..users.add(_userDto())
            ..posts.add(_postDto(content: content)),
        ),
    ),
  );
}

Response<SearchSearchMoments200Response> _momentsResponse({
  bool unsafeCover = false,
}) {
  return Response(
    requestOptions: RequestOptions(path: '/api/v1/search/moments'),
    data: SearchSearchMoments200Response(
      (response) => response
        ..code = ApiSuccessEnvelopeCodeEnum.number0
        ..message = 'ok'
        ..meta.update(
          (meta) => meta
            ..cursor = 'moment-cursor-2'
            ..hasMore = true,
        )
        ..data.add(
          MomentSearchResponseDto(
            (moment) => moment
              ..id = 'moment-1'
              ..authorId = 'user-1'
              ..author.update(
                (author) => author
                  ..id = 'user-1'
                  ..username = '温柔测试员'
                  ..avatar = null
                  ..level = 3,
              )
              ..title = '星海动态'
              ..contentExcerpt = '一起看星海'
              ..coverType = unsafeCover
                  ? MomentSearchResponseDtoCoverTypeEnum.IMAGE
                  : MomentSearchResponseDtoCoverTypeEnum.TEXT
              ..textCoverTheme = MomentSearchResponseDtoTextCoverThemeEnum.ROSE
              ..coverMedia = unsafeCover
                  ? MomentMediaResponseDto(
                      (media) => media
                        ..id = 'media-1'
                        ..url = 'file:///private/cover.jpg'
                        ..thumbnailUrl = null
                        ..feedUrl = null
                        ..mediumUrl = null
                        ..width = 640
                        ..height = 480
                        ..animated = false,
                    ).toBuilder()
                  : null
              ..imageCount = unsafeCover ? 1 : 0
              ..likeCount = 2
              ..commentCount = 1
              ..bookmarkCount = 1
              ..tipTotal = '0'
              ..viewerLiked = false
              ..viewerBookmarked = false
              ..createdAt = DateTime.utc(2026, 8, 10)
              ..updatedAt = DateTime.utc(2026, 8, 10)
              ..relevance = 0.9,
          ),
        ),
    ),
  );
}

Response<ThreadSearchSearchPosts200Response> _threadPostsResponse({
  SearchPostResponseDto? post,
  String postThreadId = 'thread-1',
  String? content,
}) {
  return Response(
    requestOptions: RequestOptions(
      path: '/api/v1/threads/thread-1/search/posts',
    ),
    data: ThreadSearchSearchPosts200Response(
      (response) => response
        ..code = ApiSuccessEnvelopeCodeEnum.number0
        ..message = 'ok'
        ..meta.update(
          (meta) => meta
            ..cursor = null
            ..hasMore = false,
        )
        ..data.add(post ?? _postDto(threadId: postThreadId, content: content)),
    ),
  );
}

SearchThreadResponseDto _threadDto() {
  return SearchThreadResponseDto(
    (thread) => thread
      ..id = 'thread-1'
      ..title = '  星海旅团  '
      ..category = 'RPG'
      ..status = SearchThreadResponseDtoStatusEnum.RECRUITING
      ..visibility = SearchThreadResponseDtoVisibilityEnum.PUBLIC
      ..published = true
      ..pinned = false
      ..tipTotal = '0'
      ..createdAt = DateTime.utc(2026, 8, 10)
      ..updatedAt = DateTime.utc(2026, 8, 10)
      ..defaultSubthread.update(
        (subthread) => subthread
          ..id = 'subthread-1'
          ..title = '主线'
          ..lastPostAt = DateTime.utc(2026, 8, 11),
      )
      ..topicTags.add(
        ThreadTagRelationResponseDto(
          (relation) => relation
            ..id = 'relation-1'
            ..threadId = 'thread-1'
            ..tagId = 'tag-1'
            ..tag.update(
              (tag) => tag
                ..id = 'tag-1'
                ..name = '太空歌剧'
                ..sortOrder = 1
                ..isActive = true,
            ),
        ),
      )
      ..preview = '  向星海出发  '
      ..owner.update(
        (owner) => owner
          ..id = 'user-1'
          ..username = '已注销用户'
          ..avatar = 'javascript:alert(1)'
          ..level = 1,
      )
      ..count.update(
        (count) => count
          ..members = 5
          ..players = 2
          ..posts = 12,
      )
      ..coverMedia = animatedThreadCoverFixture().toBuilder()
      ..coverImages.addAll([
        'https://cdn.example.com/cover.jpg',
        'https://cdn.example.com/ignored-second-cover.jpg',
      ]),
  );
}

SearchUserResponseDto _userDto() {
  return SearchUserResponseDto(
    (user) => user
      ..id = 'user-1'
      ..username = '温柔测试员'
      ..avatar = 'file:///private/avatar.png'
      ..bio = '   ',
  );
}

SearchPostResponseDto _postDto({
  String threadId = 'thread-1',
  String? content,
}) {
  return SearchPostResponseDto(
    (post) => post
      ..id = 'post-7'
      ..kind = SearchPostResponseDtoKindEnum.FLOOR
      ..floorNumber = 7
      ..content = content ?? '**星海正文** ![航图](https://cdn.example.com/map.jpg)'
      ..createdAt = DateTime.utc(2026, 8, 10)
      ..author.update(
        (author) => author
          ..id = 'user-1'
          ..username = '温柔测试员',
      )
      ..thread.update(
        (thread) => thread
          ..id = threadId
          ..title = '星海旅团',
      )
      ..subthread.update(
        (subthread) => subthread
          ..id = 'subthread-1'
          ..title = '主线',
      ),
  );
}
