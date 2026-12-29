import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wenyousite_mobile/app/app_capabilities.dart';
import 'package:wenyousite_mobile/core/models/cursor_page.dart';
import 'package:wenyousite_mobile/core/network/network_providers.dart';
import 'package:wenyousite_mobile/features/social/domain/post_bookmark.dart';

abstract interface class PostBookmarkRepository {
  Future<CursorPage<PostBookmark>> fetchPage({String? cursor});
  Future<bool> status(String postId);
  Future<void> setSaved(String postId, {required bool saved});
}

final postBookmarkRepositoryProvider = Provider<PostBookmarkRepository>(
  (ref) => throw StateError('楼层收藏仓储尚未绑定。'),
);

final postBookmarksEnabledProvider = Provider<bool>(
  (ref) =>
      ref.watch(
        appCapabilitiesProvider.select((value) => value.readingAndMessages),
      ) &&
      ref.watch(
        sessionControllerProvider.select((session) => session.isAuthenticated),
      ),
  dependencies: [appCapabilitiesProvider, sessionControllerProvider],
);
