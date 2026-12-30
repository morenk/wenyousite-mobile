import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:wenyousite_mobile/app/app_theme.dart';
import 'package:wenyousite_mobile/core/navigation/wenyou_page_transitions.dart';
import 'package:wenyousite_mobile/core/widgets/discussion_target_visibility.dart';
import 'package:wenyousite_mobile/core/widgets/reading_search_match.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_search_match.dart';
import 'package:wenyousite_mobile/features/search/domain/search_models.dart';
import 'package:wenyousite_mobile/features/search/presentation/search_post_card.dart';
import 'package:wenyousite_mobile/features/stickers/stickers.dart';

import '../../support/deterministic_test_fonts.dart';

void main() {
  setUpAll(loadDeterministicTestFonts);
  test('摘要以匹配点为中心，保留组合字符与字面符号', () {
    final pattern = literalSearchPattern('A.+星海');
    final text = '${'前' * 200}👩‍🚀a.+星海é🧑‍🚀${'后' * 300}';
    final hit = pattern.firstMatch(text)!;
    expect(centeredSearchExcerpt(text, hit, 11), '…前👩‍🚀a.+星海é🧑‍🚀…');
    expect(pattern.hasMatch('aZZ星海'), isFalse);
    expect(centeredSearchExcerpt(text, hit, 3), '…a.+星海…');
    const atEnd = '星辰大海';
    expect(
      centeredSearchExcerpt(
        atEnd,
        literalSearchPattern('海').firstMatch(atEnd)!,
        8,
      ),
      atEnd,
    );
  });

  for (final isBody in [true, false]) {
    testWidgets('${isBody ? '子贴正文' : '楼层'}只定位匹配帖子，越过长文前缀，主动关闭高亮后文字与选区不变', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 540);
      addTearDown(tester.view.reset);
      final visible = ValueNotifier(isBody);
      addTearDown(visible.dispose);
      final controller = ScrollController();
      addTearDown(controller.dispose);
      const targetKey = Key('target-text');
      final post = SearchPostResult(
        id: 'p',
        isBody: isBody,
        floorNumber: isBody ? null : 5,
        content: '星海',
        preview: '星海',
        authorId: 'u',
        authorName: '作者',
        threadId: 't',
        threadTitle: '标题',
        subthreadId: 's',
        subthreadTitle: '主线',
        createdAt: DateTime.utc(2026, 8, 10),
      );
      Uri? destination;
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => Scaffold(
              body: SearchPostCard(item: post, query: '星海'),
            ),
          ),
          wenyouCardRoute(
            path: '/threads/:threadId',
            name: 'thread-detail',
            builder: (_, state) {
              destination = state.uri;
              return Scaffold(
                bottomNavigationBar: const ReadingSearchControls(),
                body: ValueListenableBuilder<bool>(
                  valueListenable: visible,
                  builder: (_, shown, child) =>
                      DiscussionTargetVisibility(visible: shown, child: child!),
                  child: SingleChildScrollView(
                    controller: controller,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const StickerPostMarkdown(postId: 'other', data: '星海'),
                        const SizedBox(height: 900),
                        const RepaintBoundary(
                          key: targetKey,
                          child: StickerPostMarkdown(
                            postId: 'p',
                            data: '走进**星海**，遇见群星。',
                          ),
                        ),
                        const SizedBox(height: 600),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp.router(
            theme: AppTheme.light,
            routerConfig: router,
          ),
        ),
      );
      await tester.tap(find.byKey(const Key('search-post-p')));
      await tester.pumpAndSettle();
      expect(
        destination.toString(),
        isBody ? '/threads/t?subthread=s' : '/threads/t?post=p',
      );
      if (!isBody) {
        expect(controller.offset, 0);
        await tester.pump(const Duration(seconds: 4));
        visible.value = true;
        await tester.pumpAndSettle();
      }
      expect(controller.offset, greaterThan(400));
      final target = find.byKey(targetKey);
      final area = find.descendant(
        of: target,
        matching: find.byType(SelectionArea),
      );
      final selectionState = tester.state<SelectionAreaState>(area);
      final rect = tester.getRect(target);
      expect(rect.center.dy, inInclusiveRange(0, 540));
      if (isBody) {
        await expectLater(
          target,
          matchesGoldenFile('goldens/reading_hit_light.png'),
        );
      }
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      expect(find.text('1 / 1'), findsOneWidget);
      if (isBody) {
        await expectLater(
          target,
          matchesGoldenFile('goldens/reading_hit_light.png'),
        );
      }
      await tester.tap(find.byTooltip('关闭搜索高亮'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('关闭搜索高亮'), findsNothing);
      if (isBody) {
        await expectLater(
          target,
          matchesGoldenFile('goldens/reading_hit_expired_light.png'),
        );
      }
      expect(tester.state<SelectionAreaState>(area), same(selectionState));
      expect(tester.getRect(target), rect);
      expect(find.text('走进星海，遇见群星。', findRichText: true), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
