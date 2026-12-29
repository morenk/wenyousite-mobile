import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:wenyousite_mobile/core/models/cursor_page.dart';
import 'package:wenyousite_mobile/core/network/api_failure.dart';
import 'package:wenyousite_mobile/core/network/network_recovery.dart';
import 'package:wenyousite_mobile/features/notifications/application/notification_controllers.dart';
import 'package:wenyousite_mobile/features/notifications/application/notification_filters.dart';
import 'package:wenyousite_mobile/features/notifications/data/notification_repository.dart';
import 'package:wenyousite_mobile/features/notifications/domain/notification_models.dart';

void main() {
  test('仅看未读与分类叠加，已读消失并用原游标接续，失败恢复原顺序', () async {
    final filter = NotificationFilters.byId('interaction').withUnreadOnly(true);
    var reject = true;
    final repository = _FakeRepository(
      unreadCount: 3,
      setReadOperation: (_) async {
        if (reject) throw const ApiFailure(userMessage: '暂时离线');
      },
      fetchPageOperation: (filter, cursor) async => CursorPage(
        items: [_item(cursor == null ? 'first' : 'second')],
        hasMore: cursor == null,
        cursor: cursor == null ? 'opaque==' : null,
      ),
    );
    final unread = NotificationUnreadController(repository);
    final controller = NotificationListController(repository, unread);
    addTearDown(controller.dispose);
    addTearDown(unread.dispose);
    await _settle();
    await controller.selectFilter(filter);
    final rejected = controller.markRead('first');
    expect(controller.state.items, isEmpty);
    expect(await rejected, isFalse);
    expect(controller.state.items.single.id, 'first');
    expect(controller.state.cursor, 'opaque==');
    reject = false;
    expect(await controller.markRead('first'), isTrue);
    await _settle();
    expect(repository.requests.last, (filter, 'opaque=='));
    expect(controller.state.items.single.id, 'second');
    expect(await controller.markAllRead(), isTrue);
    expect(controller.state.items, isEmpty);
    expect(controller.state.hasMore, isFalse);
    expect(controller.state.cursor, isNull);
    await controller.selectFilter(filter.withUnreadOnly(false));
    expect(repository.requests.last, (
      NotificationFilters.byId('interaction'),
      null,
    ));
  });

  test('切回消息时等待在途首屏，失败可重试，翻页后不打断阅读', () async {
    final initial = Completer<CursorPage<NotificationListItem>>();
    var reads = 0;
    final repository = _FakeRepository(
      fetchPageOperation: (filter, cursor) async {
        if (++reads == 1) return initial.future;
        return CursorPage(
          items: [_item(cursor == null ? 'one' : 'two')],
          cursor: cursor == null ? 'next' : null,
          hasMore: cursor == null,
        );
      },
    );
    final unread = NotificationUnreadController(repository);
    final controller = NotificationListController(repository, unread);
    addTearDown(controller.dispose);
    addTearDown(unread.dispose);
    await controller.refreshOnReturn();
    expect(reads, 1);
    initial.completeError(const ApiFailure(userMessage: '暂时离线'));
    await _settle();
    expect(controller.state.failure, isNotNull);
    await controller.refreshOnReturn();
    expect(controller.state.items.single.id, 'one');
    await controller.loadMore();
    await controller.refreshOnReturn();
    expect(reads, 3);
    expect(controller.state.items.map((item) => item.id), ['one', 'two']);
    await controller.refresh();
    expect(reads, 4);
    expect(controller.state.items.single.id, 'one');
  });

  test('下拉优先于未读轮询，合并连续手势，失败保留原通知和翻页游标', () async {
    final poll = Completer<CursorPage<NotificationListItem>>();
    final pull = Completer<CursorPage<NotificationListItem>>();
    var reads = 0;
    final repository = _FakeRepository(
      fetchPageOperation: (filter, cursor) async => switch (++reads) {
        1 => CursorPage(items: [_item('old')], hasMore: true, cursor: 'next'),
        2 => poll.future,
        3 => pull.future,
        _ => CursorPage(items: [_item('new')], hasMore: false),
      },
    );
    final unread = NotificationUnreadController(repository, autoStart: false);
    final controller = NotificationListController(repository, unread);
    addTearDown(controller.dispose);
    addTearDown(unread.dispose);
    await _settle();
    final background = controller.refreshAfterUnreadPoll(0, 1, () => true);
    final manual = controller.refresh();
    await controller.refresh();
    expect(reads, 3);
    expect(controller.state.items.single.id, 'old');
    poll.complete(CursorPage(items: [_item('stale')], hasMore: false));
    await background;
    await controller.refreshAfterUnreadPoll(1, 2, () => true);
    expect(reads, 3);
    pull.completeError(const ApiFailure(userMessage: '网络不可用'));
    await manual;
    expect(controller.state.items.single.id, 'old');
    expect(controller.state.cursor, 'next');
    expect(controller.state.actionFailure, isNotNull);
    await controller.refresh();
    expect(controller.state.items.single.id, 'new');
    expect(controller.state.hasMore, isFalse);
    expect(controller.state.actionFailure, isNull);
  });

  test('下拉响应不覆盖期间的已读操作或新筛选', () async {
    final first = Completer<CursorPage<NotificationListItem>>();
    final second = Completer<CursorPage<NotificationListItem>>();
    var reads = 0;
    final repository = _FakeRepository(
      fetchPageOperation: (filter, cursor) async => switch (++reads) {
        1 => CursorPage(items: [_item('old')], hasMore: false),
        2 => first.future,
        3 => second.future,
        _ => CursorPage(items: [_item('filtered')], hasMore: false),
      },
    );
    final unread = NotificationUnreadController(repository, autoStart: false);
    final controller = NotificationListController(repository, unread);
    addTearDown(controller.dispose);
    addTearDown(unread.dispose);
    await _settle();
    final pending = controller.refresh();
    expect(await controller.markRead('old'), isTrue);
    first.complete(CursorPage(items: [_item('old')], hasMore: false));
    await pending;
    expect(controller.state.items.single.isRead, isTrue);
    final stale = controller.refresh();
    final system = NotificationFilters.byId('system');
    await controller.selectFilter(system);
    second.completeError(const ApiFailure(userMessage: '旧请求错误'));
    await stale;
    expect(controller.state.filter, system);
    expect(controller.state.items.single.id, 'filtered');
    expect(controller.state.actionFailure, isNull);
  });

  test('首屏和回读期间收到的未读增量随下次成功轮询各补读一次', () async {
    final first = Completer<CursorPage<NotificationListItem>>();
    final second = Completer<CursorPage<NotificationListItem>>();
    var reads = 0;
    final repository = _FakeRepository(
      fetchPageOperation: (filter, cursor) async => switch (++reads) {
        1 => first.future,
        2 => second.future,
        _ => CursorPage(items: [_item('two'), _item('one')], hasMore: false),
      },
    );
    final unread = NotificationUnreadController(repository);
    final controller = NotificationListController(repository, unread);
    addTearDown(controller.dispose);
    addTearDown(unread.dispose);
    await controller.refreshAfterUnreadPoll(0, 1, () => true);
    expect(reads, 1);
    first.complete(const CursorPage(items: [], hasMore: false));
    await _settle();
    final pending = controller.refreshAfterUnreadPoll(1, 1, () => true);
    await controller.refreshAfterUnreadPoll(1, 2, () => true);
    expect(reads, 2);
    second.complete(CursorPage(items: [_item('one')], hasMore: false));
    await pending;
    await controller.refreshAfterUnreadPoll(2, 2, () => true);
    await controller.refreshAfterUnreadPoll(2, 2, () => true);
    expect(reads, 3);
    expect(controller.state.items.map((item) => item.id), ['two', 'one']);
    await controller.refreshAfterUnreadPoll(2, 3, () => false);
    await controller.refreshAfterUnreadPoll(3, 0, () => true);
    expect(reads, 3);
    await controller.refreshAfterUnreadPoll(0, 1, () => false);
    await controller.selectFilter(NotificationFilters.byId('system'));
    await controller.refreshAfterUnreadPoll(1, 1, () => true);
    expect(reads, 4);
  });

  test('前台回读期间允许已读，迟到的新列表不能回滚用户操作', () async {
    final delayed = Completer<CursorPage<NotificationListItem>>();
    final first = CursorPage(items: [_item('old')], hasMore: false);
    var reads = 0;
    var automatic = false;
    final repository = _FakeRepository(
      unreadCount: 1,
      fetchPageOperation: (filter, cursor) async {
        if (++reads == 1) return first;
        automatic = isAutomaticNetworkRequest;
        return delayed.future;
      },
    );
    final unread = NotificationUnreadController(repository);
    final controller = NotificationListController(repository, unread);
    addTearDown(controller.dispose);
    addTearDown(unread.dispose);
    await _settle();
    final inflight = controller.refreshAfterUnreadPoll(0, 1, () => true);
    await controller.refreshAfterUnreadPoll(0, 1, () => true);
    expect(reads, 2);
    expect(automatic, isTrue);
    expect(controller.state.items.single.id, 'old');
    expect(await controller.markRead('old'), isTrue);
    delayed.complete(first);
    await inflight;
    expect(controller.state.items.single.isRead, isTrue);
    expect(controller.state.isBusy, isFalse);
  });

  test('前台回读失败保留列表，错误未处理或已经翻页时不重新读第一页', () async {
    var fail = false;
    final repository = _FakeRepository(
      fetchPageOperation: (filter, cursor) async {
        if (fail) throw const ApiFailure(userMessage: '网络不可用');
        return CursorPage(
          items: [_item(cursor == null ? 'one' : 'two')],
          cursor: cursor == null ? 'next' : null,
          hasMore: cursor == null,
        );
      },
    );
    final unread = NotificationUnreadController(repository);
    final controller = NotificationListController(repository, unread);
    addTearDown(controller.dispose);
    addTearDown(unread.dispose);
    await _settle();
    fail = true;
    await controller.refreshAfterUnreadPoll(0, 1, () => true);
    expect(controller.state.items.single.id, 'one');
    expect(controller.state.cursor, 'next');
    expect(controller.state.actionFailure, isNotNull);
    await controller.refreshOnReturn();
    await controller.refreshAfterUnreadPoll(0, 1, () => true);
    expect(repository.requests, hasLength(2));
    controller.clearActionFailure();
    await controller.loadMore();
    expect(controller.state.loadMoreFailure, isNotNull);
    await controller.refreshAfterUnreadPoll(0, 1, () => true);
    expect(repository.requests, hasLength(3));
    fail = false;
    await controller.loadMore();
    await controller.refreshAfterUnreadPoll(0, 1, () => true);
    expect(repository.requests, hasLength(4));
    expect(controller.state.items.map((item) => item.id), ['one', 'two']);
    await controller.load();
    await controller.refreshAfterUnreadPoll(0, 1, () => true);
    expect(repository.requests, hasLength(6));
  });

  test('通知删除期间不回读旧计数，结算回调只恢复一次', () async {
    final repository = _FakeRepository(unreadCount: 2);
    final unread = NotificationUnreadController(repository, autoStart: false);
    addTearDown(unread.dispose);
    await unread.refresh();
    final settle = unread.beginRemoval(isUnread: true);
    await unread.refresh(force: true);
    expect(unread.state.count, 1);
    repository.unreadFailure = const ApiFailure(userMessage: '网络不可用');
    settle(false);
    settle(false);
    await _settle();
    expect(unread.state.count, 2);
  });

  test('通知删除失败不能恢复后续全部已读清空的角标', () async {
    final repository = _FakeRepository(unreadCount: 2);
    final unread = NotificationUnreadController(repository, autoStart: false);
    addTearDown(unread.dispose);
    await unread.refresh();
    final settle = unread.beginRemoval(isUnread: true);
    unread.clear();
    repository.unreadFailure = const ApiFailure(userMessage: '网络不可用');
    settle(false);
    await _settle();
    expect(unread.state.count, 0);
  });

  test('删除失败且角标回读断网时仍恢复本地未读数', () async {
    final gate = Completer<void>();
    final repository = _FakeRepository(
      unreadCount: 2,
      removeOperation: (_) => gate.future,
      pages: {
        (NotificationFilters.all, null): CursorPage(
          items: [_item('one')],
          hasMore: false,
        ),
      },
    );
    final unread = NotificationUnreadController(repository);
    final controller = NotificationListController(repository, unread);
    addTearDown(controller.dispose);
    addTearDown(unread.dispose);
    await _settle();
    final operation = controller.remove('one');
    expect(unread.state.count, 1);
    repository.unreadFailure = const ApiFailure(userMessage: '网络不可用');
    gate.completeError(const ApiFailure(userMessage: '删除失败'));
    expect(await operation, isFalse);
    await _settle();
    expect(controller.state.items.single.id, 'one');
    expect(unread.state.count, 2);
  });

  test('删除通知立即移除和扣角标，明确失败恢复原位置', () async {
    final gate = Completer<void>();
    final repository = _FakeRepository(
      unreadCount: 2,
      removeOperation: (_) => gate.future,
      pages: {
        (NotificationFilters.all, null): CursorPage(
          items: [_item('one'), _item('two')],
          cursor: 'opaque',
          hasMore: true,
        ),
      },
    );
    final unread = NotificationUnreadController(repository);
    final controller = NotificationListController(repository, unread);
    addTearDown(controller.dispose);
    addTearDown(unread.dispose);
    await _settle();
    final operation = controller.remove('one');
    final during = controller.state;
    final count = unread.state.count;
    gate.completeError(
      const ApiFailure(userMessage: '删除失败', businessCode: 40300),
    );
    expect(await operation, isFalse);
    await _settle();
    expect(during.items.map((item) => item.id), ['two']);
    expect(count, 1);
    expect(controller.state.items.map((item) => item.id), ['one', 'two']);
    expect(controller.state.cursor, 'opaque');
    expect(unread.state.count, 2);
  });

  test('筛选与分页使用各自服务端游标', () async {
    final repository = _FakeRepository(
      pages: {
        (NotificationFilters.all, null): CursorPage(
          items: [_item('all-1')],
          cursor: 'all-1',
          hasMore: true,
        ),
        (NotificationFilters.byId('subscription'), null): CursorPage(
          items: [_item('update-1')],
          cursor: 'update-1',
          hasMore: true,
        ),
        (NotificationFilters.byId('subscription'), 'update-1'): CursorPage(
          items: [_item('update-2')],
          hasMore: false,
        ),
      },
    );
    final unread = NotificationUnreadController(repository, autoStart: false);
    final controller = NotificationListController(repository, unread);
    addTearDown(unread.dispose);
    addTearDown(controller.dispose);
    await _settle();

    await controller.selectFilter(NotificationFilters.byId('subscription'));
    await controller.loadMore();

    expect(controller.state.filter, NotificationFilters.byId('subscription'));
    expect(controller.state.items.map((item) => item.id), [
      'update-1',
      'update-2',
    ]);
    expect(repository.requests, [
      (NotificationFilters.all, null),
      (NotificationFilters.byId('subscription'), null),
      (NotificationFilters.byId('subscription'), 'update-1'),
    ]);
  });

  test('加载更多按通知 ID 去重并保留已有顺序', () async {
    final repository = _FakeRepository(
      pages: {
        (NotificationFilters.all, null): CursorPage(
          items: [_item('notification-1'), _item('notification-2')],
          cursor: 'next-page',
          hasMore: true,
        ),
        (NotificationFilters.all, 'next-page'): CursorPage(
          items: [_item('notification-2'), _item('notification-3')],
          hasMore: false,
        ),
      },
    );
    final unread = NotificationUnreadController(repository, autoStart: false);
    final controller = NotificationListController(repository, unread);
    addTearDown(unread.dispose);
    addTearDown(controller.dispose);
    await _settle();

    await controller.loadMore();

    expect(controller.state.items.map((item) => item.id), [
      'notification-1',
      'notification-2',
      'notification-3',
    ]);
  });

  test('失效游标从当前筛选首页重载', () async {
    var firstPageCalls = 0;
    final subscription = NotificationFilters.byId('subscription');
    final repository = _FakeRepository(
      fetchPageOperation: (filter, cursor) async {
        if (filter == NotificationFilters.all) {
          return const CursorPage(items: [], hasMore: false);
        }
        if (cursor == 'expired-cursor') {
          throw const ApiFailure(
            userMessage: '列表位置已失效，正在重新加载。',
            businessCode: 40007,
            requestId: 'invalid-cursor-request',
          );
        }
        firstPageCalls += 1;
        return firstPageCalls == 1
            ? CursorPage(
                items: [_item('stale-notification')],
                cursor: 'expired-cursor',
                hasMore: true,
              )
            : CursorPage(items: [_item('fresh-notification')], hasMore: false);
      },
    );
    final unread = NotificationUnreadController(repository, autoStart: false);
    final controller = NotificationListController(repository, unread);
    addTearDown(unread.dispose);
    addTearDown(controller.dispose);
    await _settle();
    await controller.selectFilter(subscription);

    await controller.loadMore();

    expect(controller.state.filter, subscription);
    expect(controller.state.items.single.id, 'fresh-notification');
    expect(controller.state.hasMore, isFalse);
    expect(repository.requests, [
      (NotificationFilters.all, null),
      (subscription, null),
      (subscription, 'expired-cursor'),
      (subscription, null),
    ]);
  });

  test('筛选切换后丢弃旧筛选迟到响应', () async {
    final stalePage = Completer<CursorPage<NotificationListItem>>();
    final subscription = NotificationFilters.byId('subscription');
    final repository = _FakeRepository(
      fetchPageOperation: (filter, cursor) {
        if (filter == NotificationFilters.all) return stalePage.future;
        return Future.value(
          CursorPage(items: [_item('fresh-notification')], hasMore: false),
        );
      },
    );
    final unread = NotificationUnreadController(repository, autoStart: false);
    final controller = NotificationListController(repository, unread);
    addTearDown(unread.dispose);
    addTearDown(controller.dispose);
    await _settle();

    await controller.selectFilter(subscription);
    stalePage.complete(
      CursorPage(items: [_item('stale-notification')], hasMore: false),
    );
    await _settle();

    expect(controller.state.filter, subscription);
    expect(controller.state.items.single.id, 'fresh-notification');
  });

  test('普通分页失败保留列表并携带问题编号', () async {
    final repository = _FakeRepository(
      fetchPageOperation: (filter, cursor) async {
        if (cursor == null) {
          return CursorPage(
            items: [_item('notification-1')],
            cursor: 'next-page',
            hasMore: true,
          );
        }
        throw const ApiFailure(
          userMessage: '加载失败',
          requestId: 'load-more-request',
        );
      },
    );
    final unread = NotificationUnreadController(repository, autoStart: false);
    final controller = NotificationListController(repository, unread);
    addTearDown(unread.dispose);
    addTearDown(controller.dispose);
    await _settle();

    await controller.loadMore();

    expect(controller.state.items.single.id, 'notification-1');
    expect(controller.state.cursor, 'next-page');
    expect(controller.state.loadMoreFailure?.requestId, 'load-more-request');
  });

  test('同一分页在途时忽略重复加载请求', () async {
    final pendingPage = Completer<CursorPage<NotificationListItem>>();
    final repository = _FakeRepository(
      fetchPageOperation: (filter, cursor) {
        if (cursor == null) {
          return Future.value(
            CursorPage(
              items: [_item('notification-1')],
              cursor: 'next-page',
              hasMore: true,
            ),
          );
        }
        return pendingPage.future;
      },
    );
    final unread = NotificationUnreadController(repository, autoStart: false);
    final controller = NotificationListController(repository, unread);
    addTearDown(unread.dispose);
    addTearDown(controller.dispose);
    await _settle();

    final first = controller.loadMore();
    final second = controller.loadMore();
    expect(
      repository.requests.where((request) => request.$2 == 'next-page'),
      hasLength(1),
    );
    pendingPage.complete(
      CursorPage(items: [_item('notification-2')], hasMore: false),
    );
    await Future.wait([first, second]);

    expect(controller.state.items.map((item) => item.id), [
      'notification-1',
      'notification-2',
    ]);
  });

  test('单条已读乐观更新；失败回滚并重新校准角标', () async {
    final pending = Completer<void>();
    final repository = _FakeRepository(
      pages: {
        (NotificationFilters.all, null): CursorPage(
          items: [_item('notification-1')],
          hasMore: false,
        ),
      },
      unreadCount: 3,
      setReadOperation: (_) => pending.future,
    );
    final unread = NotificationUnreadController(repository, autoStart: false);
    await unread.refresh();
    final controller = NotificationListController(repository, unread);
    addTearDown(unread.dispose);
    addTearDown(controller.dispose);
    await _settle();

    final operation = controller.markRead('notification-1');
    expect(controller.state.items.single.isRead, isTrue);
    expect(unread.state.count, 2);
    pending.completeError(
      const ApiFailure(userMessage: '标记失败', requestId: 'read-request'),
    );
    expect(await operation, isFalse);
    await _settle();

    expect(controller.state.items.single.isRead, isFalse);
    expect(controller.state.actionFailure?.requestId, 'read-request');
    expect(unread.state.count, 3);
  });

  test('删除未读尾项后保留不透明游标并同步角标', () async {
    final repository = _FakeRepository(
      pages: {
        (NotificationFilters.all, null): CursorPage(
          items: [_item('notification-1'), _item('notification-2')],
          cursor: 'notification-2',
          hasMore: true,
        ),
      },
      unreadCount: 2,
    );
    final unread = NotificationUnreadController(repository, autoStart: false);
    await unread.refresh();
    final controller = NotificationListController(repository, unread);
    addTearDown(unread.dispose);
    addTearDown(controller.dispose);
    await _settle();

    expect(await controller.remove('notification-2'), isTrue);

    expect(controller.state.items.single.id, 'notification-1');
    expect(controller.state.cursor, 'notification-2');
    expect(unread.state.count, 1);
    expect(repository.removedIds, ['notification-2']);
  });

  test('全部已读和角标回读都失败时恢复列表与角标并保留请求 ID', () async {
    final repository = _FakeRepository(
      pages: {
        (NotificationFilters.all, null): CursorPage(
          items: [_item('notification-1')],
          hasMore: false,
        ),
      },
      unreadCount: 1,
      markAllFailure: const ApiFailure(
        userMessage: '全部已读失败',
        requestId: 'all-read-request',
      ),
    );
    final unread = NotificationUnreadController(repository, autoStart: false);
    await unread.refresh();
    final controller = NotificationListController(repository, unread);
    addTearDown(unread.dispose);
    addTearDown(controller.dispose);
    await _settle();

    repository.unreadFailure = const ApiFailure(userMessage: '网络不可用');
    expect(await controller.markAllRead(), isFalse);
    await _settle();

    expect(controller.state.items.single.isRead, isFalse);
    expect(controller.state.actionFailure?.requestId, 'all-read-request');
    expect(unread.state.count, 1);
  });

  test('当前筛选没有未读项时仍可清除全局未读', () async {
    final repository = _FakeRepository(
      pages: {
        (NotificationFilters.all, null): CursorPage(
          items: [_item('already-read', isRead: true)],
          hasMore: false,
        ),
      },
      unreadCount: 3,
    );
    final unread = NotificationUnreadController(repository, autoStart: false);
    await unread.refresh();
    final controller = NotificationListController(repository, unread);
    addTearDown(unread.dispose);
    addTearDown(controller.dispose);
    await _settle();

    expect(controller.state.hasUnread, isFalse);
    expect(await controller.markAllRead(), isTrue);
    expect(repository.markAllCalls, 1);
    expect(unread.state.count, 0);
  });
}

class _FakeRepository implements NotificationRepository {
  _FakeRepository({
    this.pages = const {},
    this.unreadCount = 0,
    this.setReadOperation,
    this.removeOperation,
    this.markAllFailure,
    this.fetchPageOperation,
  });

  final Map<(NotificationFilter, String?), CursorPage<NotificationListItem>>
  pages;
  int unreadCount;
  ApiFailure? unreadFailure;
  final Future<void> Function(String id)? setReadOperation;
  final Future<void> Function(String id)? removeOperation;
  final ApiFailure? markAllFailure;
  final Future<CursorPage<NotificationListItem>> Function(
    NotificationFilter filter,
    String? cursor,
  )?
  fetchPageOperation;
  final List<(NotificationFilter, String?)> requests = [];
  final List<String> removedIds = [];
  int markAllCalls = 0;

  @override
  Future<CursorPage<NotificationListItem>> fetchPage({
    NotificationFilter filter = NotificationFilters.all,
    String? cursor,
  }) async {
    requests.add((filter, cursor));
    if (fetchPageOperation != null) {
      return fetchPageOperation!(filter, cursor);
    }
    return pages[(filter, cursor)]!;
  }

  @override
  Future<int> fetchUnreadCount() async {
    if (unreadFailure != null) throw unreadFailure!;
    return unreadCount;
  }

  @override
  Future<void> markAllRead() async {
    if (markAllFailure != null) throw markAllFailure!;
    markAllCalls += 1;
    unreadCount = 0;
  }

  @override
  Future<void> remove(String id) async {
    await removeOperation?.call(id);
    removedIds.add(id);
    if (unreadCount > 0) unreadCount--;
  }

  @override
  Future<void> setReadStatus(String id, {required bool isRead}) async {
    await setReadOperation?.call(id);
    if (isRead && unreadCount > 0) unreadCount--;
  }
}

NotificationListItem _item(String id, {bool isRead = false}) {
  return NotificationListItem(
    id: id,
    recipientUserId: 'user-1',
    kind: NotificationKind.reply,
    content: '骰子猫回复了你',
    target: const NotificationTarget(kind: NotificationTargetKind.none),
    isRead: isRead,
    createdAt: DateTime.utc(2026, 8, 10),
  );
}

Future<void> _settle() => Future<void>.delayed(Duration.zero);
