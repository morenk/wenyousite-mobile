import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:wenyousite_mobile/features/search/application/search_history_ports.dart';

class SecureSearchHistoryStore implements SearchHistoryStore {
  SecureSearchHistoryStore(this._storage);
  final FlutterSecureStorage _storage;
  Future<void> _pending = Future.value();

  String _key(String account) =>
      'search_v1_${sha256.convert(utf8.encode(account))}';

  @override
  Future<List<SearchHistoryEntry>> read(String account) async {
    await _pending;
    final raw = await _storage.read(key: _key(account));
    if (raw == null) return const [];
    final rows = jsonDecode(raw);
    if (rows is! List<Object?>) return const [];
    return [
      for (final row in rows.take(SearchHistoryStore.capacity))
        if (row case [String? threadId, String query]
            when query.trim().isNotEmpty &&
                query.length <= SearchHistoryStore.maxCodeUnits)
          (threadId: threadId, query: query),
    ];
  }

  @override
  Future<void> write(String account, List<SearchHistoryEntry> entries) {
    final key = _key(account);
    final result = _pending.then(
      (_) => entries.isEmpty
          ? _storage.delete(key: key)
          : _storage.write(
              key: key,
              value: jsonEncode([
                for (final entry in entries) [entry.threadId, entry.query],
              ]),
            ),
    );
    // 当前调用方收到原始异常，后续会话仍能继续读取。
    _pending = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }
}
