typedef NoteKey = ({String accountId, String postId});

abstract interface class BookmarkNotes {
  Future<String?> read(NoteKey key);
  Future<void> set(NoteKey key, String note);
}
