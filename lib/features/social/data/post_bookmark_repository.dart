import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wenyou_api/wenyou_api.dart';
import 'package:wenyousite_mobile/core/models/cursor_page.dart';
import 'package:wenyousite_mobile/core/network/api_failure.dart';
import 'package:wenyousite_mobile/core/network/network_providers.dart';
import 'package:wenyousite_mobile/features/social/application/post_bookmark_repository_ports.dart';
import 'package:wenyousite_mobile/features/social/domain/post_bookmark.dart';

export 'package:wenyousite_mobile/features/social/application/post_bookmark_repository_ports.dart'
    show postBookmarkRepositoryProvider;

final apiPostBookmarkRepositoryProvider = Provider<PostBookmarkRepository>(
  (ref) => ApiPostBookmarkRepository(
    ref.watch(wenyouApiProvider).getPostBookmarksApi(),
  ),
);

class ApiPostBookmarkRepository implements PostBookmarkRepository {
  ApiPostBookmarkRepository(this._api);
  final PostBookmarksApi _api;

  @override
  Future<CursorPage<PostBookmark>> fetchPage({String? cursor}) async {
    try {
      final page = (await _api.postBookmarksFindAll(
        cursor: cursor,
        limit: 20,
      )).data;
      if (page == null ||
          (page.meta.hasMore &&
              (page.meta.cursor == null ||
                  page.meta.cursor!.isEmpty ||
                  page.meta.cursor == cursor))) {
        throw const ApiFailure.invalidResponse(
          diagnosticCode: 'post_bookmarks_invalid_page',
        );
      }
      return CursorPage(
        items: page.data
            .map((item) {
              if (item.postId.isEmpty ||
                  item.threadId.isEmpty ||
                  item.parentPostId == '' ||
                  item.parentPostId == item.postId) {
                throw const ApiFailure.invalidResponse(
                  diagnosticCode: 'post_bookmarks_invalid_target',
                );
              }
              return PostBookmark(
                postId: item.postId,
                threadId: item.threadId,
                parentPostId: item.parentPostId,
                floorNumber: item.floorNumber?.toInt(),
                replyNumber: item.replyNumber?.toInt(),
                threadTitle: item.threadTitle,
                subthreadTitle: item.subthreadTitle,
                preview: item.preview,
              );
            })
            .toList(growable: false),
        cursor: page.meta.cursor,
        hasMore: page.meta.hasMore,
      );
    } on DioException catch (error) {
      throw ApiFailure.fromDio(error);
    }
  }

  @override
  Future<bool> status(String postId) async {
    try {
      final result = (await _api.postBookmarksStatus(
        postId: postId,
      )).data?.data;
      if (result == null || result.postId != postId) {
        throw const ApiFailure.invalidResponse(
          diagnosticCode: 'post_bookmarks_invalid_status',
        );
      }
      return result.isBookmarked;
    } on DioException catch (error) {
      throw ApiFailure.fromDio(error);
    }
  }

  @override
  Future<void> setSaved(String postId, {required bool saved}) async {
    try {
      final result = saved
          ? (await _api.postBookmarksSave(postId: postId)).data?.data
          : (await _api.postBookmarksRemove(postId: postId)).data?.data;
      if (result == null ||
          result.postId != postId ||
          result.isBookmarked != saved) {
        throw const ApiFailure.invalidResponse(
          diagnosticCode: 'post_bookmarks_invalid_write',
        );
      }
    } on DioException catch (error) {
      throw ApiFailure.fromDio(error);
    }
  }
}
