import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wenyousite_mobile/app/app_theme.dart';
import 'package:wenyousite_mobile/core/storage/interaction_feedback.dart';
import 'package:wenyousite_mobile/core/widgets/bookmark_browser.dart';

void main() {
  testWidgets('本机触感默认关闭，用户开启后可持续使用，关闭后不再发出振动请求', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final calls = <Object?>[];
    final binary = tester.binding.defaultBinaryMessenger;
    binary.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') calls.add(call.arguments);
      return null;
    });
    addTearDown(
      () => binary.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    final feedback = InteractionFeedback();
    await feedback.load();
    await feedback.pulse();
    expect(calls, isEmpty);
    expect(await feedback.change(true), isTrue);
    final next = InteractionFeedback();
    await next.load();
    await next.pulse();
    expect(calls, ['HapticFeedbackType.selectionClick']);
    expect(await next.change(false), isTrue);
    await next.pulse();
    expect(calls, hasLength(1));
  });

  testWidgets('每次检索最多自动补五页，继续需明确点按，关闭搜索后恢复列表分页', (tester) async {
    var requests = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, update) => BookmarkBrowser<String>(
              items: const ['旧城'],
              searchText: (item) => item,
              title: (item) => item,
              hasMore: true,
              busy: false,
              failed: false,
              loadMore: () async {
                update(() => requests++);
              },
              builder: (_, view) => view.managedPaging
                  ? const SizedBox.shrink()
                  : const Text('加载更多'),
            ),
          ),
        ),
      ),
    );
    final input = find.byKey(const Key('bookmark-search'));
    await tester.enterText(input, '海');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(requests, 5);
    expect(find.text('加载更多'), findsNothing);
    expect(find.text('没有匹配的收藏'), findsNothing);
    await tester.tap(find.text('继续检索其余收藏'));
    await tester.pumpAndSettle();
    expect(requests, 10);
    await tester.tap(find.byTooltip('清空搜索'));
    await tester.pumpAndSettle();
    expect(find.text('加载更多'), findsOneWidget);
    expect(find.text('继续检索其余收藏'), findsNothing);
  });

  testWidgets('搜索沿原收藏游标补页、支持排序、清空和切换目录，不改写数据源', (tester) async {
    final items = ['Bravo', 'Alpha'];
    var requests = 0;
    var folder = '1';
    late StateSetter update;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              update = setState;
              return BookmarkBrowser<String>(
                key: ValueKey(folder),
                items: items,
                title: (row) => row,
                searchText: (row) => row,
                hasMore: requests == 0,
                busy: false,
                failed: false,
                loadMore: () async {
                  setState(() {
                    requests++;
                    items.add('Charlie');
                  });
                },
                builder: (visible, filtering) => Text(visible.join('/')),
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(requests, 0);
    final input = find.byKey(const Key('bookmark-search'));
    await tester.enterText(input, 'char');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(requests, 1);
    expect(find.text('Charlie'), findsOneWidget);
    await tester.tap(find.byTooltip('清空搜索'));
    await tester.pumpAndSettle();
    expect(find.text('Bravo/Alpha/Charlie'), findsOneWidget);
    await tester.tap(find.byKey(const Key('bookmark-order')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('标题').last);
    await tester.pumpAndSettle();
    expect(find.text('Alpha/Bravo/Charlie'), findsOneWidget);
    expect(items.first, 'Bravo');
    await tester.enterText(input, 'unknown');
    await tester.pumpAndSettle();
    expect(find.text('没有匹配的收藏'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Alpha/Bravo/Charlie'), findsOneWidget);
    await tester.enterText(input, 'next');
    await tester.pumpAndSettle();
    update(() => folder = '2');
    await tester.pumpAndSettle();
    expect(find.text('Bravo/Alpha/Charlie'), findsOneWidget);
  });
}
