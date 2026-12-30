import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wenyousite_mobile/app/app_theme.dart';
import 'package:wenyousite_mobile/app/wenyou_app.dart';
import 'package:wenyousite_mobile/core/network/network_providers.dart';
import 'package:wenyousite_mobile/features/app_shell/application/mobile_update_notice_ports.dart';
import 'package:wenyousite_mobile/features/app_shell/application/startup_controller.dart';
import 'package:wenyousite_mobile/features/auth/application/auth_ports.dart';
import 'package:wenyousite_mobile/features/auth/presentation/reset_password_page.dart';
import 'package:wenyousite_mobile/features/home/data/home_repository.dart';
import 'package:wenyousite_mobile/features/moments/presentation/moment_feed_page.dart';

import '../../app_shell_test_support.dart';
import '../../support/deterministic_test_fonts.dart';
import '../app_shell/mobile_update_notice_test_support.dart';

void main() {
  setUpAll(loadDeterministicTestFonts);
  for (final dark in [false, true]) {
    for (final narrow in [false, true]) {
      final theme = dark ? 'dark' : 'light';
      final name = '${theme}_${narrow ? '320_large' : '390'}';
      testWidgets('游客切换到登录、注册并验证邮箱 $name', (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = narrow
            ? const Size(320, 640)
            : const Size(390, 844);
        tester.view.padding = const FakeViewPadding(top: 24, bottom: 16);
        tester.platformDispatcher.textScaleFactorTestValue = narrow ? 1.5 : 1;
        tester.platformDispatcher.platformBrightnessTestValue = dark
            ? Brightness.dark
            : Brightness.light;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
        const surface = Key('entry-surface');
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              mobileUpdateNoticeStoreProvider.overrideWithValue(
                MemoryNoticeStore(),
              ),
              metaRepositoryProvider.overrideWithValue(
                AppShellTestCompatibleMetaRepository(),
              ),
              tokenStoreProvider.overrideWithValue(
                AppShellTestMemoryTokenStore(),
              ),
              homeRepositoryProvider.overrideWithValue(
                AppShellTestEmptyHomeRepository(),
              ),
              authRepositoryProvider.overrideWithValue(
                AppShellTestSuccessfulAuthRepository(),
              ),
            ],
            child: const RepaintBoundary(key: surface, child: WenyouApp()),
          ),
        );
        await tester.pumpAndSettle();
        Future<void> capture(String page) async {
          expect(tester.takeException(), isNull);
          expect(
            Theme.of(
              tester.element(find.byKey(const Key('auth-brand-mark'))),
            ).brightness,
            dark ? Brightness.dark : Brightness.light,
          );
          await expectLater(
            find.byKey(surface),
            matchesGoldenFile('goldens/${page}_$name.png'),
          );
        }

        Future<void> tap(Finder target) async {
          await tester.ensureVisible(target);
          await tester.pumpAndSettle();
          await tester.tap(target);
          await tester.pumpAndSettle();
        }

        await tap(find.text('我的'));
        await precacheAuthBrandMark(tester);
        await capture('me');
        await tap(find.text('消息'));
        await capture('messages');
        await tap(find.byKey(const Key('notification-login')));
        await capture('login');
        await tap(find.byKey(const Key('login-register')));
        await capture('register');
        await tester.enterText(
          find.byKey(const Key('register-email')),
          'reader@example.com',
        );
        await tap(find.byKey(const Key('register-request-code')));
        expect(find.byKey(const Key('register-code')), findsOneWidget);
        expect(find.textContaining('秒后可重发'), findsOneWidget);
        final resend = find.byKey(const Key('register-resend-code'));
        expect(
          tester
              .widget<OutlinedButton>(
                find.descendant(
                  of: resend,
                  matching: find.byType(OutlinedButton),
                ),
              )
              .onPressed,
          isNull,
        );
        if (!narrow) {
          expect(
            tester.getSemantics(find.bySemanticsLabel('60 秒后可重发')),
            matchesSemantics(
              label: '60 秒后可重发',
              isButton: true,
              hasEnabledState: true,
              isEnabled: false,
              hasTapAction: false,
            ),
          );
          expect(
            tester
                .getRect(resend)
                .overlaps(
                  Rect.fromLTRB(
                    0,
                    tester.getRect(find.byKey(const Key('register-code'))).top,
                    tester.view.physicalSize.width,
                    tester
                        .getRect(find.byKey(const Key('register-code')))
                        .bottom,
                  ),
                ),
            isTrue,
          );
        }
        await capture('verify');
        await tap(find.byKey(const Key('register-login')));
        expect(find.byKey(const Key('login-submit')), findsOneWidget);
        await tap(find.byKey(const Key('login-forgot-password')));
        if (!narrow) await capture('forgot');
        await tap(find.byKey(const Key('forgot-password-login')));
        await tap(find.byKey(const Key('login-submit')));
        expect(find.text('请输入邮箱或用户名'), findsOneWidget);
        if (narrow) await capture('errors');
      });

      testWidgets('游客关注和密码重置 $name', (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = narrow
            ? const Size(320, 640)
            : const Size(390, 844);
        tester.view.padding = const FakeViewPadding(top: 24, bottom: 16);
        tester.platformDispatcher.textScaleFactorTestValue = narrow ? 1.5 : 1;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        Future<void> capture(String page, Widget view) async {
          await tester.pumpWidget(
            ProviderScope(
              child: MaterialApp(
                theme: dark ? AppTheme.dark : AppTheme.light,
                debugShowCheckedModeBanner: false,
                home: view,
              ),
            ),
          );
          await tester.pumpAndSettle();
          await precacheAuthBrandMark(tester);
          expect(tester.takeException(), isNull);
          await expectLater(
            find.byType(MaterialApp),
            matchesGoldenFile('goldens/${page}_$name.png'),
          );
        }

        await capture('following', const MomentFeedPage(openFollowing: true));
        expect(find.byKey(const Key('moment-following-login')), findsOneWidget);
        expect(find.text('注册账号'), findsOneWidget);
        await capture(
          'reset',
          const ResetPasswordPage(
            initialEmail: 'reader@example.com',
            codeRecentlySent: true,
          ),
        );
        expect(find.text('r***@example.com'), findsOneWidget);
        expect(find.textContaining('有效期'), findsNothing);
        await tester.pumpWidget(const SizedBox.shrink());
      });
    }
  }
}
