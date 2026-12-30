import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wenyousite_mobile/core/application/visibility_cache_invalidation.dart';
import 'package:wenyousite_mobile/features/social/application/bookmark_note_ports.dart';

export 'package:wenyousite_mobile/features/social/application/bookmark_note_ports.dart';

final bookmarkNotesProvider = Provider<BookmarkNotes>(
  (ref) => throw StateError('本机收藏备注存储尚未绑定'),
);

final bookmarkNoteProvider = FutureProvider.autoDispose
    .family<String?, NoteKey>((ref, key) async {
      if (ref.watch(viewerScopeProvider).session.accountId != key.accountId) {
        return null;
      }
      return ref.watch(bookmarkNotesProvider).read(key);
    });
