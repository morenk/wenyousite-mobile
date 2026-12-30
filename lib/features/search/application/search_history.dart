import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wenyousite_mobile/core/network/network_providers.dart';
import 'package:wenyousite_mobile/features/search/application/search_history_ports.dart';

export 'search_history_ports.dart';

final searchHistoryStoreProvider = Provider<SearchHistoryStore?>((ref) => null);

final searchHistoryProvider =
    NotifierProvider<SearchHistoryController, List<SearchHistoryEntry>>(
      SearchHistoryController.new,
      dependencies: [sessionScopeProvider, searchHistoryStoreProvider],
    );

/// 每个会话独立持有历史，未识别出账号时不访问持久层。
class SearchHistoryController extends Notifier<List<SearchHistoryEntry>> {
  int _generation = 0;
  late String? _account;
  late SearchHistoryStore? _store;
  late Future<void> _tail;

  @override
  List<SearchHistoryEntry> build() {
    ref.onDispose(() => _generation++);
    _account = ref.watch(sessionScopeProvider).accountId;
    _store = ref.watch(searchHistoryStoreProvider);
    _tail = _load(_generation);
    return const [];
  }

  Future<void> _load(int generation) async {
    final account = _account;
    final store = _store;
    if (account == null || account.isEmpty || store == null) return;
    try {
      final stored = await store.read(account);
      if (_generation == generation) state = stored;
    } on Object catch (error) {
      debugPrint('无法读取搜索历史（${error.runtimeType}）');
    }
  }

  Future<bool> remember(String input, {String? threadId}) {
    final query = input.trim();
    if (query.isEmpty || query.length > SearchHistoryStore.maxCodeUnits) {
      return Future.value(false);
    }
    final entry = (threadId: threadId, query: query);
    return _change((old) {
      var count = 1;
      return [
        entry,
        for (final item in old)
          if (item != entry &&
              (item.threadId != threadId ||
                  count++ < SearchHistoryStore.perScope))
            item,
      ].take(SearchHistoryStore.capacity).toList(growable: false);
    });
  }

  Future<bool> remove({String? threadId, String? query}) => _change(
    (old) => [
      for (final item in old)
        if (item.threadId != threadId || (query != null && item.query != query))
          item,
    ],
  );

  Future<bool> _change(
    List<SearchHistoryEntry> Function(List<SearchHistoryEntry>) edit,
  ) {
    final generation = _generation;
    final result = _tail.then((_) async {
      if (_generation != generation) return false;
      final updated = edit(state);
      if (listEquals(updated, state)) return true;
      final account = _account;
      try {
        if (account != null && account.isNotEmpty) {
          await _store?.write(account, updated);
        }
      } on Object catch (error) {
        debugPrint('无法保存搜索历史（${error.runtimeType}）');
        return false;
      }
      if (_generation != generation) return false;
      state = updated;
      return true;
    });
    _tail = result.then<void>((_) {});
    return result;
  }
}
