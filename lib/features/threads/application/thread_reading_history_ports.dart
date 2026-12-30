import 'package:flutter_riverpod/flutter_riverpod.dart';

typedef ThreadReadingKey = ({
  String accountId,
  String threadId,
  String subthreadId,
});
typedef ThreadReadingPoint = ({String postId, int number, double offset});
typedef ThreadReadingRecord = ({int upperBound, ThreadReadingPoint? point});

/// 楼号上界取自可见的未筛选窗口，阅读位置只能来自停稳的视口。
abstract interface class ThreadReadingHistory {
  Future<ThreadReadingRecord?> read(ThreadReadingKey key);
  Future<List<ThreadReadingKey>> recent(String accountId);
  Future<void> clear(String accountId);
  Future<void> confirm(ThreadReadingKey key, int upperBound);
  Future<void> save(ThreadReadingKey key, ThreadReadingPoint point);
  Future<void> forget(ThreadReadingKey key, String postId);
  Future<void> forgetThread(String accountId, String threadId);
}

class MemoryThreadReadingHistory implements ThreadReadingHistory {
  final _records = <ThreadReadingKey, ThreadReadingRecord>{};

  @override
  Future<ThreadReadingRecord?> read(ThreadReadingKey key) async =>
      _records[key];

  @override
  Future<List<ThreadReadingKey>> recent(String accountId) async => _records.keys
      .where((key) => key.accountId == accountId)
      .toList()
      .reversed
      .toList();

  @override
  Future<void> clear(String accountId) async {
    _records.removeWhere((key, _) => key.accountId == accountId);
  }

  @override
  Future<void> confirm(ThreadReadingKey key, int upperBound) async {
    final current = _records.remove(key);
    _records[key] = confirmReadingBound(current, upperBound);
  }

  @override
  Future<void> save(ThreadReadingKey key, ThreadReadingPoint point) async {
    final current = _records[key];
    if (current != null && point.number <= current.upperBound) {
      _records[key] = (upperBound: current.upperBound, point: point);
    }
  }

  @override
  Future<void> forget(ThreadReadingKey key, String postId) async {
    final current = _records[key];
    if (current != null && current.point?.postId == postId) {
      _records[key] = (upperBound: current.upperBound, point: null);
    }
  }

  @override
  Future<void> forgetThread(String accountId, String threadId) async {
    _records.removeWhere(
      (key, _) => key.accountId == accountId && key.threadId == threadId,
    );
  }
}

// 编号不重用。旧页面返回、删除最高楼或相邻窗口晚到都不能让旧楼变成新增。
ThreadReadingRecord confirmReadingBound(
  ThreadReadingRecord? old,
  int upperBound,
) => (
  upperBound: old != null && old.upperBound > upperBound
      ? old.upperBound
      : upperBound,
  point: old?.point,
);

final threadReadingHistoryProvider = Provider<ThreadReadingHistory>(
  (ref) => MemoryThreadReadingHistory(),
);
