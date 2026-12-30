import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wenyousite_mobile/app/app_theme.dart';
import 'package:wenyousite_mobile/core/application/visibility_cache_invalidation.dart';
import 'package:wenyousite_mobile/core/network/session_controller.dart';
import 'package:wenyousite_mobile/features/threads/application/thread_detail_repository_ports.dart';
import 'package:wenyousite_mobile/features/threads/application/thread_reading_history_ports.dart';
import 'package:wenyousite_mobile/features/threads/presentation/recent_reading_page.dart';

import 'thread_detail_page_test_support.dart';

void main() {
  testWidgets('足迹仅重新读取当前账号的可见标题，不显示已删除的子贴，清空需确认', (tester) async {
    final repo = ThreadDetailPageTestFakeThreadDetailRepository();
    final thread = repo.detail;
    final history = MemoryThreadReadingHistory();
    final key = (
      accountId: 'reader',
      threadId: thread.id,
      subthreadId: thread.subthreads.first.id,
    );
    await history.confirm((
      accountId: 'another',
      threadId: 'other',
      subthreadId: 'x',
    ), 1);
    await history.confirm(key, 2);
    await history.confirm((
      accountId: 'reader',
      threadId: thread.id,
      subthreadId: 'missing',
    ), 3);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          viewerScopeProvider.overrideWithValue((
            session: const SessionScope(accountId: 'reader', generation: 1),
            visibilityRevision: 0,
          )),
          threadDetailRepositoryProvider.overrideWithValue(repo),
          threadReadingHistoryProvider.overrideWithValue(history),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const RecentReadingPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(repo.threadCalls, 1);
    expect(find.text(thread.title), findsOneWidget);
    expect(find.text('内容已不可查看'), findsOneWidget);
    await tester.tap(find.byKey(const Key('clear-recent-reading')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(await history.read(key), isNotNull);
    await tester.tap(find.byKey(const Key('clear-recent-reading')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('清空').last);
    await tester.pumpAndSettle();
    expect(find.text('暂无阅读记录'), findsOneWidget);
    expect(await history.read(key), isNull);
    expect(await history.recent('another'), hasLength(1));
  });
}
