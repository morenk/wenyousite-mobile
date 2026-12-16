import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wenyousite_mobile/core/network/network_providers.dart';
import 'package:wenyousite_mobile/core/widgets/reading_quick_scroll.dart';
import '../../../integration_test/reading_profile_fixture.dart';
import '../../support/deterministic_test_fonts.dart';
import '../moments/moment_animation_fixture.dart';
import 'thread_detail_page_test_support.dart';

void main() {
  setUpAll(loadDeterministicTestFonts);
  testWidgets('千层长短混排跳到长楼和最末楼，单次读取并返回点击前的阅读行', (tester) async {
    tester.view.devicePixelRatio = 3;
    tester.view.physicalSize = const Size(1200, 2608);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final root = ProviderContainer(
      overrides: [
        tokenStoreProvider.overrideWithValue(
          ThreadDetailPageTestMemoryTokenStore(),
        ),
        sessionRemoteProvider.overrideWithValue(
          ThreadDetailPageTestFakeSessionRemote(),
        ),
      ],
    );
    addTearDown(root.dispose);
    final repository = ReadingProfileRepository(
      'https://synthetic.invalid/still',
    );
    await MomentAnimationFixture.run(tester, (_) async {
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: root,
          child: threadDetailPageTestDetailApp(repository),
        ),
      );
      await _frames(tester, 1000);
      final viewport = find.byType(ReadingProgressViewport);
      final reading = tester
          .widget<ReadingProgressViewport>(viewport)
          .controller;
      await tester.fling(viewport, const Offset(0, -650), 1100);
      await _frames(tester, 1200);
      int targetReads() => repository.requests
          .where((request) => request['target'] == true)
          .length;
      final start = reading.captureBookmark()!;
      for (final number in [46, 594, 1200]) {
        repository.slow = number == 594;
        final reads = targetReads();
        await tester.tap(find.byKey(const Key('discussion-position-button')));
        await _frames(tester, 300);
        await tester.enterText(
          find.byKey(const Key('discussion-number-input')),
          '$number',
        );
        await _frames(tester, 300);
        final before = reading.captureBookmark()!;
        expect(before.id, start.id);
        await tester.tap(find.byKey(const Key('discussion-number-submit')));
        await _waitForTarget(tester, '$number');
        expect(targetReads(), reads + 1);
        expect(find.text('回到刚才'), findsOneWidget);
        await tester.tap(find.text('回到刚才'));
        await _waitForTarget(tester, before.id);
        expect(targetReads(), reads + 2);
        final returned = reading.captureBookmark()!;
        expect(returned.id, before.id);
        expect(returned.offset, closeTo(before.offset, 2));
        expect(returned.offset, closeTo(start.offset, 2));
        expect(tester.takeException(), isNull);
      }
    }, resources: {'sentinel': Uint8List(0)});
  });
}

Future<void> _waitForTarget(WidgetTester tester, String id) async {
  final target = find.byKey(Key('thread-floor-card-$id'));
  final cover = find.byKey(const Key('discussion-target-cover'));
  final input = find.byKey(const Key('discussion-number-input'));
  final viewport = find.byType(ReadingProgressViewport);
  for (var frame = 0; frame < 250; frame++) {
    await tester.pump(const Duration(milliseconds: 16));
    if (target.evaluate().isNotEmpty &&
        cover.evaluate().isEmpty &&
        input.evaluate().isEmpty &&
        tester.getRect(viewport).overlaps(tester.getRect(target))) {
      await _frames(tester, 300);
      expect(tester.getRect(viewport).overlaps(tester.getRect(target)), isTrue);
      expect(cover, findsNothing);
      return;
    }
  }
  fail('未在可见范围定位到第 $id 层');
}

Future<void> _frames(WidgetTester tester, int milliseconds) async {
  for (var elapsed = 0; elapsed < milliseconds; elapsed += 16) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}
