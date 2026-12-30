import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:wenyousite_mobile/features/social/application/bookmark_note_ports.dart';

/// 只在本机安全存储中保留本人填写的文本，不包含楼层标题、原文或附件。
class SecureBookmarkNotes implements BookmarkNotes {
  const SecureBookmarkNotes(this._storage);
  final FlutterSecureStorage _storage;

  String _key(NoteKey key) =>
      'post_note_v1.${base64Url.encode(utf8.encode(jsonEncode([key.accountId, key.postId])))}';
  @override
  Future<String?> read(NoteKey key) => _storage.read(key: _key(key));

  @override
  Future<void> set(NoteKey key, String note) {
    final trimmed = note.trim();
    if (trimmed.isEmpty) return _storage.delete(key: _key(key));
    return _storage.write(key: _key(key), value: trimmed);
  }
}
