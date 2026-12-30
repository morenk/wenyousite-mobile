import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wenyousite_mobile/core/network/network_providers.dart';
import 'package:wenyousite_mobile/core/network/session_controller.dart';
import 'package:wenyousite_mobile/features/search/application/search_history.dart';
import 'package:wenyousite_mobile/features/search/data/search_history_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('游客仅在内存保留，切号立即隐藏，重登读取当前账号，单删与清空限制在指定范围', () async {
    FlutterSecureStorage.setMockInitialValues({});
    const secure = FlutterSecureStorage();
    final store = SecureSearchHistoryStore(secure);
    final scope = StateProvider(
      (_) => const SessionScope(accountId: null, generation: 0),
    );
    final container = ProviderContainer(
      overrides: [
        sessionScopeProvider.overrideWith((ref) => ref.watch(scope)),
        searchHistoryStoreProvider.overrideWithValue(store),
      ],
    );
    addTearDown(container.dispose);
    SearchHistoryController controller() =>
        container.read(searchHistoryProvider.notifier);
    List<SearchHistoryEntry> entries() => container.read(searchHistoryProvider);
    void change(String? account) {
      final generation = container.read(scope).generation + 1;
      container.read(scope.notifier).state = SessionScope(
        accountId: account,
        generation: generation,
      );
      expect(entries(), isEmpty);
    }

    await controller().remember('游客输入');
    expect(entries().single.query, '游客输入');
    expect(await secure.readAll(), isEmpty);
    change('account-A');
    await Future.wait([
      controller().remember(' 星海 '),
      controller().remember('港口'),
      controller().remember('同名', threadId: 'first'),
      controller().remember('同名', threadId: 'second'),
      controller().remember('星海'),
    ]);
    expect(entries().map((entry) => entry.query), ['星海', '同名', '同名', '港口']);
    expect((await secure.readAll()).keys.single, isNot(contains('account-A')));
    change('account-B');
    await controller().remember('新账号');
    expect(entries().single.query, '新账号');
    change('account-A');
    await controller().remove(query: '港口');
    expect(entries(), [
      (threadId: null, query: '星海'),
      (threadId: 'second', query: '同名'),
      (threadId: 'first', query: '同名'),
    ]);
    await controller().remove(threadId: 'first');
    await controller().remove();
    expect(entries(), [(threadId: 'second', query: '同名')]);
    await controller().remove(threadId: 'second');
    expect(await store.read('account-A'), isEmpty);
    expect((await store.read('account-B')).single.query, '新账号');
    change(null);
    await controller().remember('访客');
    expect(entries().single.query, '访客');
    expect((await secure.readAll()), hasLength(1));
  });

  test('同一范围最多八项，账号总计最多三十二项，空白不留痕', () async {
    final container = _container(null);
    addTearDown(container.dispose);
    final history = container.read(searchHistoryProvider.notifier);
    expect(await history.remember('   '), isFalse);
    for (var i = 0; i < 11; i++) {
      await history.remember('关键词$i');
    }
    expect(container.read(searchHistoryProvider), hasLength(8));
    expect(container.read(searchHistoryProvider).last.query, '关键词3');
    for (var i = 0; i < 37; i++) {
      await history.remember('关键词', threadId: 'thread-$i');
    }
    expect(container.read(searchHistoryProvider), hasLength(32));
    expect(container.read(searchHistoryProvider).first.threadId, 'thread-36');
  });

  test('安全存储删除失败保留原记录，可再次删除', () async {
    final store = _Store();
    final container = _container(store);
    addTearDown(container.dispose);
    final history = container.read(searchHistoryProvider.notifier);
    await history.remember('星海');
    store.failDelete = true;
    expect(await history.remove(), isFalse);
    expect(container.read(searchHistoryProvider).single.query, '星海');
    store.failDelete = false;
    expect(await history.remove(), isTrue);
    expect(container.read(searchHistoryProvider), isEmpty);
  });

  test('迟到的读取不会在旧会话销毁后回写关键字', () async {
    final store = _Store()..pending = Completer<List<SearchHistoryEntry>>();
    final container = _container(store);
    final history = container.read(searchHistoryProvider.notifier);
    final pending = history.remember('星海');
    container.dispose();
    store.pending!.complete([]);
    expect(await pending, isFalse);
    expect(store.writes, isEmpty);
  });
}

ProviderContainer _container(SearchHistoryStore? store) => ProviderContainer(
  overrides: [
    sessionScopeProvider.overrideWithValue(
      const SessionScope(accountId: 'account', generation: 0),
    ),
    searchHistoryStoreProvider.overrideWithValue(store),
  ],
);

class _Store implements SearchHistoryStore {
  bool failDelete = false;
  Completer<List<SearchHistoryEntry>>? pending;
  final writes = <List<SearchHistoryEntry>>[];
  @override
  Future<List<SearchHistoryEntry>> read(String account) async =>
      pending?.future ?? Future.value([]);
  @override
  Future<void> write(String account, List<SearchHistoryEntry> entries) async {
    if (failDelete && entries.isEmpty) throw StateError('write failed');
    writes.add(entries);
  }
}
