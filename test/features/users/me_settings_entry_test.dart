import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:wenyousite_mobile/app/app_route_locations.dart';
import 'package:wenyousite_mobile/app/app_theme.dart';
import 'package:wenyousite_mobile/features/users/domain/me_profile_models.dart';
import 'package:wenyousite_mobile/features/users/presentation/me_page.dart';
import 'package:wenyousite_mobile/features/users/presentation/me_personal_tools.dart';

import '../../support/deterministic_test_fonts.dart';
import 'me_page_test_support.dart';

void main() {
  setUpAll(loadDeterministicTestFonts);

  for (final state in ['ready', 'loading', 'failed', 'without-stickers']) {
    testWidgets('资料 $state 时设置入口唯一可用，原工具入口不再显示', (tester) async {
      final repository = MePageTestFakeMeProfileRepository(
        failFetchOnce: state == 'failed',
      );
      if (state == 'loading') {
        repository.deferNextFetch(Completer<MeProfileModel>());
      }
      final container = await mePageTestAuthenticatedContainer(
        repository,
        stickersEnabled: state != 'without-stickers',
      );
      addTearDown(container.dispose);
      final router = GoRouter(
        initialLocation: '/me',
        routes: [
          GoRoute(path: '/me', builder: (_, _) => const MePage()),
          GoRoute(
            path: AppRoutePaths.meSettings,
            name: AppRouteNames.meSettings,
            builder: (_, _) => const MeSettingsPage(),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(
            theme: AppTheme.light,
            routerConfig: router,
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      final entry = find.byKey(const Key('me-open-settings'));
      expect(find.text('工具箱'), findsNothing);
      expect(entry, findsOneWidget);
      final ready = state == 'ready' || state == 'without-stickers';
      final area = ready
          ? find.byKey(const Key('me-personal-tools'))
          : find.byType(AppBar);
      expect(find.descendant(of: area, matching: entry), findsOneWidget);
      if (ready) {
        expect(find.bySemanticsLabel('设置'), findsOneWidget);
        expect(
          find.byKey(const Key('me-open-stickers')),
          state == 'ready' ? findsOneWidget : findsNothing,
        );
        final wallet = find.byKey(const Key('me-open-wallet'));
        expect(
          tester.getCenter(entry).dx,
          greaterThan(tester.getCenter(wallet).dx),
        );
      }
      expect(tester.getSize(entry).shortestSide, greaterThanOrEqualTo(48));
      await tester.tap(entry.hitTestable());
      await tester.pumpAndSettle();
      expect(find.text('账号设置'), findsOneWidget);
      expect(find.text('偏好与提醒'), findsOneWidget);
      await tester.pageBack();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(entry.hitTestable(), findsOneWidget);
      expect(repository.updateCalls, 0);
      expect(tester.takeException(), isNull);
    });
  }

  for (final stickers in [true, false]) {
    testWidgets('手机放大字号后设置仍紧邻油卡，表情包开关 $stickers', (tester) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      for (final width in [320.0, 360.0, 390.0, 400.0, 412.0, 430.0]) {
        tester.view.physicalSize = Size(width, 800);
        for (final scale in [1.0, 1.15, 1.3, 1.5, 1.7, 1.85, 2.0]) {
          await tester.pumpWidget(
            MaterialApp(
              theme: AppTheme.light,
              home: Scaffold(
                body: MediaQuery(
                  data: MediaQueryData(
                    size: Size(width, 800),
                    textScaler: TextScaler.linear(scale),
                  ),
                  child: MePersonalTools(stickersEnabled: stickers),
                ),
              ),
            ),
          );
          final reason = '${width}dp，字号 $scale';
          expect(tester.takeException(), isNull, reason: reason);
          Rect item(String key) =>
              tester.getRect(find.byKey(Key('me-open-$key')).hitTestable());
          final wallet = item('wallet');
          final settings = item('settings');
          expect(settings.left, closeTo(wallet.right, 0.01), reason: reason);
          expect(
            settings.center.dy,
            closeTo(wallet.center.dy, 1),
            reason: reason,
          );
          expect(
            settings.shortestSide,
            greaterThanOrEqualTo(48),
            reason: reason,
          );
          final bookmarks = item('bookmarks');
          expect(
            settings.width,
            closeTo(bookmarks.width, 0.01),
            reason: reason,
          );
          final recent = tester.getRect(
            find.byKey(const Key('me-recent-reading')).hitTestable(),
          );
          expect(recent.top, bookmarks.top, reason: reason);
          expect(recent.left, closeTo(bookmarks.right, 0.01), reason: reason);
          expect(recent.shortestSide, greaterThanOrEqualTo(48), reason: reason);
          if (stickers) {
            expect(item('stickers').top, bookmarks.top, reason: reason);
          } else if (wallet.top == bookmarks.top) {
            expect(wallet.left, closeTo(recent.right, 0.01), reason: reason);
          } else {
            // 窄屏大字改成两行后，上排收藏夹、足迹，下排油卡、设置。
            expect(
              wallet.top,
              greaterThanOrEqualTo(bookmarks.bottom),
              reason: reason,
            );
            expect(wallet.left, closeTo(bookmarks.left, 0.01), reason: reason);
            expect(settings.left, closeTo(recent.left, 0.01), reason: reason);
          }
        }
      }
    });
  }

  for (final visual in const [
    (width: 400.0, height: 860.0, scale: 1.0, dark: false, name: '400_light'),
    (width: 400.0, height: 860.0, scale: 1.0, dark: true, name: '400_dark'),
    (
      width: 320.0,
      height: 800.0,
      scale: 2.0,
      dark: false,
      name: '320_2x_light',
    ),
    (width: 320.0, height: 800.0, scale: 2.0, dark: true, name: '320_2x_dark'),
  ]) {
    testWidgets('游客只显示登录、注册和外观 ${visual.name}', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(visual.width, visual.height);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: visual.dark ? AppTheme.dark : AppTheme.light,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(visual.scale)),
              child: child!,
            ),
            home: const RepaintBoundary(
              key: Key('guest-visual'),
              child: MePage(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('工具箱'), findsNothing);
      expect(find.byKey(const Key('me-open-settings')), findsNothing);
      expect(find.text('登录').hitTestable(), findsOneWidget);
      expect(find.text('注册账号').hitTestable(), findsOneWidget);
      expect(find.text('偏好'), findsNothing);
      expect(
        find.byKey(const Key('open-appearance-settings')).hitTestable(),
        findsOneWidget,
      );
      await precacheAuthBrandMark(tester);
      expect(find.text('帮助'), findsNothing);
      expect(tester.takeException(), isNull);
      await expectLater(
        find.byKey(const Key('guest-visual')),
        matchesGoldenFile('goldens/me_guest_${visual.name}.png'),
      );
    });
  }
}
