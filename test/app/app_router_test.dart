import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:wenyousite_mobile/app/app_router.dart';
import 'package:wenyousite_mobile/core/diagnostics/failure_diagnostics.dart';
import 'package:wenyousite_mobile/core/network/session_controller.dart';

void main() {
  testWidgets('诊断跟随页面名称，不保留路径参数和查询词，销毁时释放监听', (tester) async {
    final diagnostics = FailureDiagnostics();
    final router = GoRouter(
      initialLocation: '/threads/private-id?q=private-query',
      routes: [
        GoRoute(
          path: '/threads/:id',
          name: 'thread-detail',
          builder: (_, _) => const SizedBox(),
        ),
        GoRoute(
          path: '/appearance',
          name: 'appearance',
          builder: (_, _) => const SizedBox(),
        ),
      ],
    );
    final unbind = bindRouterDiagnostics(router, diagnostics);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();
    expect(diagnostics.screen, 'thread-detail');
    diagnostics.capture(StateError('private-body'));
    await diagnostics.settled;
    expect(diagnostics.export(), isNot(contains('private-')));
    router.go('/appearance');
    await tester.pumpAndSettle();
    expect(diagnostics.screen, 'appearance');
    unbind();
    expect(diagnostics.screen, isNull);
    await tester.pumpWidget(const SizedBox());
    router.dispose();
    diagnostics.dispose();
  });
  test('清理失败仅放行已确认注销页，不放行其他账号页面', () {
    for (final path in ['/me/security/delete-account', '/me/edit']) {
      expect(
        resolveSessionRedirect(
          session: const SessionState.guest(),
          matchedLocation: path,
          uri: Uri.parse(path),
          accountCleanupPending: true,
        ),
        path.endsWith('delete-account') ? isNull : isNotNull,
      );
    }
    expect(
      resolveSessionRedirect(
        session: const SessionState.guest(),
        matchedLocation: '/me/security/delete-account',
        uri: Uri.parse('/me/security/delete-account'),
      ),
      isNotNull,
    );
  });

  test('游客可直接进入外观设置', () {
    expect(
      resolveSessionRedirect(
        session: const SessionState.guest(),
        matchedLocation: '/appearance',
        uri: Uri.parse('/appearance'),
      ),
      isNull,
    );
  });

  test('失效会话仍可进入找回与重置密码公开路由', () {
    const session = SessionState.invalidated(
      SessionInvalidationReason.refreshFailed,
    );

    expect(
      resolveSessionRedirect(
        session: session,
        matchedLocation: '/auth/forgot-password',
        uri: Uri.parse('/auth/forgot-password?returnTo=%2Fcompose%2Fthread'),
      ),
      isNull,
    );
    expect(
      resolveSessionRedirect(
        session: session,
        matchedLocation: '/auth/reset-password',
        uri: Uri.parse('/auth/reset-password?returnTo=%2Fcompose%2Fthread'),
      ),
      isNull,
    );
  });

  test('失效会话只放行公开申诉入口，不放行相似路径和私有深链', () {
    String? redirect(String path) => resolveSessionRedirect(
      session: const SessionState.invalidated(
        SessionInvalidationReason.revoked,
      ),
      matchedLocation: path,
      uri: Uri.parse(path),
    );
    expect(redirect('/appeals'), isNull);
    for (final path in [
      '/appeals/new',
      '/appeals-private',
      '/me/security/sessions',
    ]) {
      expect(redirect(path), startsWith('/auth/login?'));
    }
  });

  test('失效会话访问业务页会带完整目标回到登录', () {
    final redirect = resolveSessionRedirect(
      session: const SessionState.invalidated(
        SessionInvalidationReason.revoked,
      ),
      matchedLocation: '/threads/thread-id',
      uri: Uri.parse('/threads/thread-id?post=post-id'),
    );

    expect(
      Uri.parse(redirect!).queryParameters['returnTo'],
      '/threads/thread-id?post=post-id',
    );
  });

  test('已登录用户访问游客认证页恢复安全目标', () {
    final redirect = resolveSessionRedirect(
      session: const SessionState.authenticated(),
      matchedLocation: '/auth/reset-password',
      uri: Uri.parse('/auth/reset-password?returnTo=%2Fcompose%2Fthread'),
    );

    expect(redirect, '/compose/thread');
  });

  test('游客访问私有页面进入登录并拒绝认证页回跳循环', () {
    final redirect = resolveSessionRedirect(
      session: const SessionState.guest(),
      matchedLocation: '/me/security/password',
      uri: Uri.parse('/me/security/password'),
    );
    expect(
      Uri.parse(redirect!).queryParameters['returnTo'],
      '/me/security/password',
    );

    expect(
      resolveSessionRedirect(
        session: const SessionState.authenticated(),
        matchedLocation: '/auth/login',
        uri: Uri.parse('/auth/login?returnTo=%2Fauth%2Fforgot-password'),
      ),
      '/home',
    );
  });

  test('私聊中心、会话与新会话路由均受登录保护', () {
    for (final location in [
      '/messages',
      '/messages/conversation-1',
      '/messages/new/user-2',
    ]) {
      final redirect = resolveSessionRedirect(
        session: const SessionState.guest(),
        matchedLocation: location,
        uri: Uri.parse(location),
      );
      expect(Uri.parse(redirect!).queryParameters['returnTo'], location);
      expect(
        resolveSessionRedirect(
          session: const SessionState.authenticated(),
          matchedLocation: location,
          uri: Uri.parse(location),
        ),
        isNull,
      );
    }
  });

  test('账号注销页受会话保护且已登录时保持可达', () {
    final redirect = resolveSessionRedirect(
      session: const SessionState.guest(),
      matchedLocation: '/me/security/delete-account',
      uri: Uri.parse('/me/security/delete-account'),
    );
    expect(
      Uri.parse(redirect!).queryParameters['returnTo'],
      '/me/security/delete-account',
    );
    expect(
      resolveSessionRedirect(
        session: const SessionState.authenticated(),
        matchedLocation: '/me/security/delete-account',
        uri: Uri.parse('/me/security/delete-account'),
      ),
      isNull,
    );
  });

  test('温油钱包受会话保护并完整保留目标', () {
    final redirect = resolveSessionRedirect(
      session: const SessionState.guest(),
      matchedLocation: '/me/wallet',
      uri: Uri.parse('/me/wallet'),
    );
    expect(Uri.parse(redirect!).queryParameters['returnTo'], '/me/wallet');
    expect(
      resolveSessionRedirect(
        session: const SessionState.authenticated(),
        matchedLocation: '/me/wallet',
        uri: Uri.parse('/me/wallet'),
      ),
      isNull,
    );
  });

  test('收藏总览和收藏夹内容页均受会话保护', () {
    for (final location in [
      '/me/bookmarks',
      '/me/bookmarks/threads',
      '/me/bookmarks/moments',
      '/me/bookmarks/threads/folders/folder-1',
      '/me/bookmarks/moments/folders/folder-1',
      '/me/bookmarks/folders/folder-1',
    ]) {
      final redirect = resolveSessionRedirect(
        session: const SessionState.guest(),
        matchedLocation: location,
        uri: Uri.parse(location),
      );
      expect(Uri.parse(redirect!).queryParameters['returnTo'], location);
      expect(
        resolveSessionRedirect(
          session: const SessionState.authenticated(),
          matchedLocation: location,
          uri: Uri.parse(location),
        ),
        isNull,
      );
    }
  });

  test('主题管理页受会话保护并保留动态主题目标', () {
    final redirect = resolveSessionRedirect(
      session: const SessionState.guest(),
      matchedLocation: '/threads/thread-1/manage',
      uri: Uri.parse('/threads/thread-1/manage'),
    );
    expect(
      Uri.parse(redirect!).queryParameters['returnTo'],
      '/threads/thread-1/manage',
    );
    expect(
      resolveSessionRedirect(
        session: const SessionState.authenticated(),
        matchedLocation: '/threads/thread-1/manage',
        uri: Uri.parse('/threads/thread-1/manage'),
      ),
      isNull,
    );

    final membersRedirect = resolveSessionRedirect(
      session: const SessionState.guest(),
      matchedLocation: '/threads/thread-1/manage/members',
      uri: Uri.parse('/threads/thread-1/manage/members'),
    );
    expect(
      Uri.parse(membersRedirect!).queryParameters['returnTo'],
      '/threads/thread-1/manage/members',
    );

    final subthreadsRedirect = resolveSessionRedirect(
      session: const SessionState.guest(),
      matchedLocation: '/threads/thread-1/manage/subthreads',
      uri: Uri.parse('/threads/thread-1/manage/subthreads'),
    );
    expect(
      Uri.parse(subthreadsRedirect!).queryParameters['returnTo'],
      '/threads/thread-1/manage/subthreads',
    );

    final tagsRedirect = resolveSessionRedirect(
      session: const SessionState.guest(),
      matchedLocation: '/threads/thread-1/manage/tags',
      uri: Uri.parse('/threads/thread-1/manage/tags'),
    );
    expect(
      Uri.parse(tagsRedirect!).queryParameters['returnTo'],
      '/threads/thread-1/manage/tags',
    );

    for (final location in [
      '/threads/thread-1/manage/subthreads/new',
      '/threads/thread-1/manage/subthreads/sub-1/edit',
    ]) {
      final redirect = resolveSessionRedirect(
        session: const SessionState.guest(),
        matchedLocation: location,
        uri: Uri.parse(location),
      );
      expect(Uri.parse(redirect!).queryParameters['returnTo'], location);
    }
  });

  test('公开标签主题页不要求登录', () {
    expect(
      resolveSessionRedirect(
        session: const SessionState.guest(),
        matchedLocation: '/tags/tag-1',
        uri: Uri.parse('/tags/tag-1'),
      ),
      isNull,
    );
  });

  test('公开主题内搜索保留游客可达性', () {
    expect(
      resolveSessionRedirect(
        session: const SessionState.guest(),
        matchedLocation: '/threads/thread-1/search',
        uri: Uri.parse('/threads/thread-1/search'),
      ),
      isNull,
    );
  });

  test('动态详情与用户动态公开，发布编辑与收藏受登录保护', () {
    for (final location in ['/moments/moment-1', '/users/user-1/moments']) {
      expect(
        resolveSessionRedirect(
          session: const SessionState.guest(),
          matchedLocation: location,
          uri: Uri.parse(location),
        ),
        isNull,
      );
    }
    for (final location in [
      '/compose/moment',
      '/moments/moment-1/edit',
      '/moments/bookmarks',
    ]) {
      final redirect = resolveSessionRedirect(
        session: const SessionState.guest(),
        matchedLocation: location,
        uri: Uri.parse(location),
      );
      expect(Uri.parse(redirect!).queryParameters['returnTo'], location);
      expect(
        resolveSessionRedirect(
          session: const SessionState.authenticated(),
          matchedLocation: location,
          uri: Uri.parse(location),
        ),
        isNull,
      );
    }
  });

  test('私密邀请预览要求登录并完整保留不透明 token', () {
    const location = '/join/Abcd_1234-efGh56';
    final redirect = resolveSessionRedirect(
      session: const SessionState.guest(),
      matchedLocation: location,
      uri: Uri.parse(location),
    );

    expect(Uri.parse(redirect!).queryParameters['returnTo'], location);
    expect(
      resolveSessionRedirect(
        session: const SessionState.authenticated(),
        matchedLocation: location,
        uri: Uri.parse(location),
      ),
      isNull,
    );
  });
}
