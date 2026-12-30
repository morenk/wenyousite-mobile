import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:wenyou_api/wenyou_api.dart';
import 'package:wenyousite_mobile/core/network/api_failure.dart';
import 'package:wenyousite_mobile/features/social/data/post_bookmark_repository.dart';

class _Api extends Mock implements PostBookmarksApi {}

void main() {
  final options = RequestOptions(path: '/api/v1/post-bookmarks');
  test('楼层收藏原样传递分页游标，映射父楼、楼中楼坐标及纯文本预览', () async {
    final api = _Api();
    when(
      () => api.postBookmarksFindAll(cursor: 'opaque==', limit: 20),
    ).thenAnswer(
      (_) async => Response(
        requestOptions: options,
        data: PostBookmarksFindAll200Response(
          (builder) => builder
            ..code = ApiSuccessEnvelopeCodeEnum.number0
            ..message = 'ok'
            ..meta.update(
              (meta) => meta
                ..cursor = 'opaque-next'
                ..hasMore = true,
            )
            ..data.add(
              PostBookmarkResponseDto(
                (post) => post
                  ..threadId = 'thread'
                  ..postId = 'reply'
                  ..parentPostId = 'floor'
                  ..subthreadId = 'sub'
                  ..threadTitle = '主题'
                  ..subthreadTitle = '分线'
                  ..floorNumber = 12
                  ..replyNumber = 3
                  ..createdAt = DateTime.utc(2026)
                  ..preview = '晴空',
              ),
            ),
        ),
      ),
    );
    final page = await ApiPostBookmarkRepository(
      api,
    ).fetchPage(cursor: 'opaque==');
    expect(page.cursor, 'opaque-next');
    expect(page.items.single.postId, 'reply');
    expect(page.items.single.parentPostId, 'floor');
    expect(page.items.single.locationLabel, '分线 · 第 12 楼 · 第 3 条回复');
  });

  test('读写核验目标楼层与最终状态，禁止沿用其他帖子结果', () async {
    final api = _Api();
    final repo = ApiPostBookmarkRepository(api);
    PostBookmarkStateResponseDto result(String id, bool saved) =>
        PostBookmarkStateResponseDto(
          (builder) => builder
            ..postId = id
            ..isBookmarked = saved,
        );
    when(() => api.postBookmarksStatus(postId: 'reply')).thenAnswer(
      (_) async => Response(
        requestOptions: options,
        data: PostBookmarksStatus200Response(
          (builder) => builder
            ..code = ApiSuccessEnvelopeCodeEnum.number0
            ..message = 'ok'
            ..data.replace(result('reply', false)),
        ),
      ),
    );
    when(() => api.postBookmarksSave(postId: 'reply')).thenAnswer(
      (_) async => Response(
        requestOptions: options,
        data: PostBookmarksSave200Response(
          (builder) => builder
            ..code = ApiSuccessEnvelopeCodeEnum.number0
            ..message = 'ok'
            ..data.replace(result('reply', true)),
        ),
      ),
    );
    when(() => api.postBookmarksRemove(postId: 'reply')).thenAnswer(
      (_) async => Response(
        requestOptions: options,
        data: PostBookmarksRemove200Response(
          (builder) => builder
            ..code = ApiSuccessEnvelopeCodeEnum.number0
            ..message = 'ok'
            ..data.replace(result('other', false)),
        ),
      ),
    );
    expect(await repo.status('reply'), isFalse);
    await repo.setSaved('reply', saved: true);
    await expectLater(
      repo.setSaved('reply', saved: false),
      throwsA(
        isA<ApiFailure>()
            .having(
              (error) => error.reason,
              'reason',
              FailureReason.contractViolation,
            )
            .having(
              (error) => error.recoveryAction,
              'recoveryAction',
              FailureRecoveryAction.refresh,
            ),
      ),
    );
  });
}
