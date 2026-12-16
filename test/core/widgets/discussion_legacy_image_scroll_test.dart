import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as image;
import 'package:wenyousite_mobile/core/widgets/discussion_sliver_list.dart';
import 'package:wenyousite_mobile/core/widgets/reading_quick_scroll.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_discussion_scroll_policy.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_markdown_image.dart';

import '../../features/moments/moment_animation_fixture.dart';

void main() {
  for (final leading in [false, true]) {
    for (final sameReply in [false, true]) {
      final section = leading ? '子贴与原楼层' : '列表';
      testWidgets('$section 旧图解码不能打断正在拖动的${sameReply ? '本条后文' : '下一条回复'}', (
        tester,
      ) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(400, 700);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        final url = 'https://cdn.example/legacy-scroll-$leading-$sameReply.png';
        final bytes = Uint8List.fromList(
          image.encodePng(image.Image(width: 800, height: 400)),
        );
        final scroll = ScrollController();
        final reading = ReadingQuickScrollController(
          scrollController: scroll,
          onUserNavigation: () {},
        )..synchronize(scope: 'replies', enabled: true);
        addTearDown(scroll.dispose);
        addTearDown(reading.dispose);
        await MomentAnimationFixture.run(tester, (fixture) async {
          const marker = Text('正在看的这段话', key: Key('reading-line'));
          final media = WenyouMarkdownImage(uri: Uri.parse(url));
          final rows = <Widget>[
            const SizedBox(height: 600),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                media,
                const SizedBox(height: 60),
                if (sameReply) ...[marker, const SizedBox(height: 950)],
              ],
            ),
            if (!sameReply)
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [marker, SizedBox(height: 950)],
              ),
            const SizedBox(height: 1100),
          ];
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: ReadingProgressViewport(
                  controller: reading,
                  child: CustomScrollView(
                    controller: scroll,
                    physics: ReadingQuickScrollPhysics(controller: reading),
                    scrollCacheExtent: discussionScrollCacheExtent,
                    slivers: [
                      if (leading)
                        DiscussionSliverList(
                          leading: true,
                          onCorrection: reading.applyLayoutCorrection,
                          scope: 'body',
                          delegate: SliverChildListDelegate([
                            rows[0],
                            ReadingPositionAnchor(
                              controller: reading,
                              label: section,
                              child: rows[1],
                            ),
                          ]),
                        ),
                      DiscussionSliverList(
                        onCorrection: reading.applyLayoutCorrection,
                        scope: 'replies',
                        delegate: SliverChildBuilderDelegate(
                          (context, i) => ReadingPositionAnchor(
                            key: ValueKey(i),
                            controller: reading,
                            label: '回复 $i',
                            postId: 'id-$i',
                            child: rows[leading ? i + 2 : i],
                          ),
                          childCount: rows.length - (leading ? 2 : 0),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
          final picture = find.byKey(
            ValueKey('markdown-image-$url'),
            skipOffstage: false,
          );
          final text = find.byKey(
            const Key('reading-line'),
            skipOffstage: false,
          );
          final before = tester.getSize(picture);
          scroll.jumpTo(tester.getTopLeft(text).dy + 42);
          await tester.pump();
          final gesture = await tester.startGesture(const Offset(220, 320));
          await gesture.moveBy(const Offset(0, 38));
          await tester.pump(const Duration(milliseconds: 16));
          final oldTop = tester.getTopLeft(text).dy;
          for (var i = 1; i <= 30; i++) {
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 30)),
            );
            await gesture.moveBy(const Offset(0, 2));
            await tester.pump(const Duration(milliseconds: 16));
            expect(tester.getTopLeft(text).dy, closeTo(oldTop + i * 2, 1));
            if (tester.getSize(picture) != before) break;
          }
          expect(fixture.requests, [url]);
          expect(tester.getSize(picture).aspectRatio, closeTo(2, .01));
          expect(tester.getSize(picture).height, lessThan(before.height));
          await gesture.up();
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }, resources: {url: bytes});
      });
    }
  }
}
