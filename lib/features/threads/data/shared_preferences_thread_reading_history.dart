import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wenyousite_mobile/features/threads/application/thread_reading_history_ports.dart';

/// 每个账号单独淘汰最早访问的子贴，排队读写避免快速离开再进入时读到旧位置。
class SharedPreferencesThreadReadingHistory implements ThreadReadingHistory {
  static const capacity = 100;
  final _accounts = <String, Map<ThreadReadingKey, ThreadReadingRecord>>{};
  Future<void> _pending = Future.value();

  String _storageKey(String account) => 'thread_reading_v1:$account';

  Future<Map<ThreadReadingKey, ThreadReadingRecord>> _load(
    String account,
  ) async {
    final cached = _accounts[account];
    if (cached != null) return cached;
    final items = <ThreadReadingKey, ThreadReadingRecord>{};
    try {
      final storage = await SharedPreferences.getInstance();
      final raw = storage.getString(_storageKey(account));
      if ((raw == null ? null : jsonDecode(raw))
          case final List<Object?> list) {
        for (final row in list.take(capacity)) {
          if (row case [
            String thread,
            String subthread,
            int upperBound,
            final rawPoint,
          ] when thread.isNotEmpty && subthread.isNotEmpty && upperBound >= 0) {
            final point = switch (rawPoint) {
              [String post, int number, num offset]
                  when post.isNotEmpty &&
                      number > 0 &&
                      number <= upperBound &&
                      offset.isFinite =>
                (postId: post, number: number, offset: offset.toDouble()),
              _ => null,
            };
            items[(
              accountId: account,
              threadId: thread,
              subthreadId: subthread,
            )] = (
              upperBound: upperBound,
              point: point,
            );
          }
        }
      }
    } on Object catch (error) {
      debugPrint('读取本机阅读位置失败（${error.runtimeType}）');
    }
    return _accounts.putIfAbsent(account, () => items);
  }

  @override
  Future<ThreadReadingRecord?> read(ThreadReadingKey key) async {
    await _pending;
    return (await _load(key.accountId))[key];
  }

  Future<void> _change(
    String account,
    bool Function(Map<ThreadReadingKey, ThreadReadingRecord>) edit,
  ) {
    return _pending = _pending.then((_) async {
      final items = await _load(account);
      if (!edit(items)) return;
      try {
        final storage = await SharedPreferences.getInstance();
        final success = await storage.setString(
          _storageKey(account),
          jsonEncode([
            for (final MapEntry(key: key, value: record) in items.entries)
              [
                key.threadId,
                key.subthreadId,
                record.upperBound,
                if (record.point case final point?)
                  [point.postId, point.number, point.offset]
                else
                  null,
              ],
          ]),
        );
        if (!success) debugPrint('本机阅读位置未能写入，暂时保留在内存中');
      } on Object catch (error) {
        debugPrint('保存本机阅读位置失败（${error.runtimeType}）');
      }
    });
  }

  @override
  Future<void> confirm(ThreadReadingKey key, int upperBound) =>
      _change(key.accountId, (items) {
        final next = confirmReadingBound(items[key], upperBound);
        if (next == items[key] && items.keys.last == key) return false;
        items.remove(key);
        items[key] = next;
        if (items.length > capacity) items.remove(items.keys.first);
        return true;
      });

  @override
  Future<void> save(ThreadReadingKey key, ThreadReadingPoint point) =>
      _change(key.accountId, (items) {
        final current = items[key];
        if (current == null ||
            current.point == point ||
            point.number > current.upperBound) {
          return false;
        }
        items[key] = (upperBound: current.upperBound, point: point);
        return true;
      });

  @override
  Future<void> forget(ThreadReadingKey key, String postId) =>
      _change(key.accountId, (items) {
        final current = items[key];
        if (current == null || current.point?.postId != postId) return false;
        items[key] = (upperBound: current.upperBound, point: null);
        return true;
      });

  @override
  Future<void> forgetThread(String accountId, String threadId) =>
      _change(accountId, (items) {
        final count = items.length;
        items.removeWhere((key, _) => key.threadId == threadId);
        return count != items.length;
      });
}
