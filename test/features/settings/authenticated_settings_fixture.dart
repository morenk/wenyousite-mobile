import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:wenyousite_mobile/app/app_route_locations.dart';
import 'package:wenyousite_mobile/app/app_theme.dart';
import 'package:wenyousite_mobile/features/users/presentation/me_page.dart';

import '../users/me_page_test_support.dart';

/// 设备偏好保留公开路由，但“我的”中的入口只出现在登录后的账号设置里。
Future<GoRouter> openAuthenticatedSettings(
  WidgetTester tester, {
  required GoRoute preference,
  required List<Override> overrides,
}) async {
  final container = await mePageTestAuthenticatedContainer(
    MePageTestFakeMeProfileRepository(),
    extraOverrides: overrides,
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
      preference,
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
  final settings = find.byKey(const Key('me-open-settings'));
  await tester.ensureVisible(settings);
  await tester.tap(settings);
  await tester.pumpAndSettle();
  expect(find.text('偏好与提醒'), findsOneWidget);
  return router;
}
