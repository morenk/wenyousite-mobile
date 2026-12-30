import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wenyousite_mobile/app/app_router.dart';
import 'package:wenyousite_mobile/app/app_theme.dart';
import 'package:wenyousite_mobile/app/wenyou_app.dart';
import 'package:wenyousite_mobile/core/models/cursor_page.dart';
import 'package:wenyousite_mobile/core/network/api_failure.dart';
import 'package:wenyousite_mobile/core/network/network_providers.dart';
import 'package:wenyousite_mobile/core/storage/token_store.dart';
import 'package:wenyousite_mobile/features/app_shell/application/mobile_update_notice_ports.dart';
import 'package:wenyousite_mobile/features/app_shell/application/startup_controller.dart';
import 'package:wenyousite_mobile/features/app_shell/presentation/message_center_page.dart';
import 'package:wenyousite_mobile/features/auth/application/auth_ports.dart';
import 'package:wenyousite_mobile/features/auth/presentation/login_page.dart';
import 'package:wenyousite_mobile/features/auth/presentation/registration_page.dart';
import 'package:wenyousite_mobile/features/direct_messages/application/direct_message_controllers.dart';
import 'package:wenyousite_mobile/features/direct_messages/data/direct_message_repository.dart';
import 'package:wenyousite_mobile/features/direct_messages/domain/direct_message_models.dart';
import 'package:wenyousite_mobile/features/home/data/home_repository.dart';
import 'package:wenyousite_mobile/features/moments/presentation/moment_feed_page.dart';
import 'package:wenyousite_mobile/features/notifications/data/notification_repository.dart';
import 'package:wenyousite_mobile/features/users/application/user_repository_ports.dart';
import 'package:wenyousite_mobile/features/users/presentation/me_page.dart';
import 'package:wenyousite_mobile/features/wallet/data/wallet_repository.dart';

import '../../app_shell_test_support.dart';
import '../../support/deterministic_test_fonts.dart';
import '../app_shell/mobile_update_notice_test_support.dart';
import '../direct_messages/direct_conversation_page_test_support.dart';
import '../users/me_page_test_support.dart';

void main() {
  setUpAll(loadDeterministicTestFonts);

  bool focused(WidgetTester tester, String key) => tester
      .widget<EditableText>(
        find.descendant(
          of: find.byKey(Key(key)),
          matching: find.byType(EditableText),
        ),
      )
      .focusNode
      .hasFocus;

  testWidgets('验证页按实际缺失条件提示，定位首个无效字段，密码满足时移除缺项', (tester) async {
    final auth = _DeliveryRepository();
    await _pumpRegistration(tester, auth);
    final password = find.byKey(const Key('register-password'));
    await tester.enterText(password, 'abcdefgh');
    await tester.pump();
    expect(find.text('还需数字'), findsOneWidget);
    await tester.enterText(password, 'abc12345');
    await tester.pump();
    expect(find.text('密码符合要求'), findsOneWidget);
    expect(find.text('还需数字'), findsNothing);
    final submit = find.byKey(const Key('register-complete'));
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(focused(tester, 'register-code'), isTrue);
    expect(find.text('请输入 6 位数字验证码'), findsOneWidget);
    expect(auth.completions, 0);
    await tester.enterText(find.byKey(const Key('register-code')), '123456');
    await tester.pumpAndSettle();
    expect(find.text('请输入 6 位数字验证码'), findsNothing);
  });

  testWidgets('有效期未结束时继续验证，回车不会因冷却结束而重发', (tester) async {
    final auth = _DeliveryRepository();
    await _pumpRegistration(tester, auth);
    await tester.pump(const Duration(seconds: 61));
    expect(find.text('重新发送验证码'), findsOneWidget);
    expect(find.textContaining('验证码有效期剩余'), findsOneWidget);
    await tester.tap(find.byKey(const Key('register-edit-email')));
    await tester.pumpAndSettle();
    expect(find.text('继续验证'), findsOneWidget);
    await tester.showKeyboard(find.byKey(const Key('register-email')));
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('register-code')), findsOneWidget);
    expect(auth.calls, 1);
    await tester.pump(const Duration(minutes: 15));
    expect(find.text('验证码已过期，请重新发送'), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    expect(auth.calls, 1);
  });

  testWidgets('登录注册切换使用独立按钮，找回密码有图标，热区至少 48dp', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(theme: AppTheme.light, home: const LoginPage()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.widgetWithText(FilledButton, '登录'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, '注册账号'), findsOneWidget);
    expect(find.text('找回密码'), findsOneWidget);
    for (final key in [
      'login-submit',
      'login-register',
      'login-forgot-password',
      'login-open-appeals',
    ]) {
      expect(
        tester.getSize(find.byKey(Key(key))).shortestSide,
        greaterThanOrEqualTo(48),
      );
    }
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.light,
          home: const RegistrationPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.widgetWithText(FilledButton, '发送验证码'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, '返回登录'), findsOneWidget);
  });

  testWidgets('窄屏双倍字号打开键盘仍能滚动到密码和主操作，宽屏限制表单宽度', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    tester.view.viewInsets = const FakeViewPadding(bottom: 280);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(theme: AppTheme.dark, home: const LoginPage()),
      ),
    );
    await tester.pumpAndSettle();
    final password = find.byKey(const Key('login-password'));
    await tester.ensureVisible(password);
    await tester.showKeyboard(password);
    await tester.pumpAndSettle();
    expect(password.hitTestable(), findsOneWidget);
    final submit = find.byKey(const Key('login-submit'));
    await tester.ensureVisible(submit);
    await tester.pumpAndSettle();
    expect(submit.hitTestable(), findsOneWidget);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.text('请输入密码'), findsOneWidget);
    expect(tester.takeException(), isNull);
    tester.view.resetViewInsets();
    tester.view.physicalSize = const Size(1280, 900);
    await tester.pumpAndSettle();
    expect(tester.getSize(submit).width, lessThanOrEqualTo(480));
    expect(tester.getCenter(submit).dx, closeTo(640, 1));
  });

  testWidgets('注册发码冷却期键盘回车无法重复发送，计时结束也不自动发送', (tester) async {
    final auth = _CoolingRegistration();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [authRepositoryProvider.overrideWithValue(auth)],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const RegistrationPage(),
        ),
      ),
    );
    final email = find.byKey(const Key('register-email'));
    await tester.enterText(email, 'reader@example.com');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.textContaining('秒后重试'), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    await tester.showKeyboard(email);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump(const Duration(seconds: 61));
    expect(auth.calls, 1);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNotNull,
    );
  });

  testWidgets('注册修改邮箱时原地址只能继续验证，新地址可主动发送', (tester) async {
    final auth = _DeliveryRepository();
    await _pumpRegistration(tester, auth);
    final edit = find.byKey(const Key('register-edit-email'));
    await tester.ensureVisible(edit);
    await tester.tap(edit);
    await tester.pumpAndSettle();
    final email = find.byKey(const Key('register-email'));
    await tester.enterText(email, 'Reader@Example.COM');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(auth.calls, 1);
    expect(find.byKey(const Key('register-request-code')), findsNothing);
    await tester.tap(find.text('继续验证'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('register-code')), findsOneWidget);
    expect(auth.calls, 1);
    await tester.ensureVisible(edit);
    await tester.tap(edit);
    await tester.pumpAndSettle();
    await tester.enterText(email, 'second@example.com');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('register-request-code')));
    await tester.pumpAndSettle();
    expect(auth.calls, 2);
    expect(find.textContaining('second@example.com'), findsOneWidget);
  });

  testWidgets('注册发码结果不明后验证码错误仍可见且不会重复提交', (tester) async {
    final auth = _DeliveryRepository(uncertain: true);
    await _pumpRegistration(tester, auth);
    expect(find.text('邮件可能已经发出'), findsOneWidget);
    for (final entry in {
      'register-code': '000000',
      'register-username': 'reader',
      'register-password': 'next-pass9',
      'register-confirm-password': 'next-pass9',
    }.entries) {
      await tester.enterText(find.byKey(Key(entry.key)), entry.value);
    }
    final complete = find.byKey(const Key('register-complete'));
    await tester.ensureVisible(complete);
    await tester.tap(complete);
    await tester.pumpAndSettle();
    expect(find.text('验证码不正确，请检查后重试。'), findsOneWidget);
    expect(focused(tester, 'register-code'), isTrue);
    expect(find.text('邮件可能已经发出'), findsNothing);
    expect(find.textContaining('验证码已发送'), findsNothing);
    expect(find.text('000000'), findsOneWidget);
    expect(auth.calls, 1);
    expect(auth.completions, 1);
  });

  testWidgets('恢复会话期间三个分支都不闪现上个账号的资料、消息或登录按钮', (tester) async {
    final store = _PendingStore();
    final container = ProviderContainer(
      overrides: [tokenStoreProvider.overrideWithValue(store)],
    );
    addTearDown(container.dispose);
    final recovery = container
        .read(sessionControllerProvider.notifier)
        .restore();
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const IndexedStack(
            children: [
              MePage(),
              MessageCenterPage(),
              MomentFeedPage(openFollowing: true),
            ],
          ),
        ),
      ),
    );
    expect(
      find.byType(CircularProgressIndicator, skipOffstage: false),
      findsNWidgets(3),
    );
    expect(
      find.byKey(const Key('me-profile-header'), skipOffstage: false),
      findsNothing,
    );
    expect(
      find.byKey(const Key('message-section-tabs'), skipOffstage: false),
      findsNothing,
    );
    expect(find.text('登录', skipOffstage: false), findsNothing);
    store.pending.complete(null);
    await recovery;
    await tester.pumpAndSettle();
    expect(find.text('登录', skipOffstage: false), findsNWidgets(3));
  });

  testWidgets('游客分支不挂载私有数据，登录与注册保留所属目标', (tester) async {
    final inbox = _Inbox();
    final notices = _Notifications();
    final profile = MePageTestFakeMeProfileRepository();
    final container = ProviderContainer(
      overrides: [
        mobileUpdateNoticeStoreProvider.overrideWithValue(MemoryNoticeStore()),
        metaRepositoryProvider.overrideWithValue(
          AppShellTestCompatibleMetaRepository(),
        ),
        tokenStoreProvider.overrideWithValue(AppShellTestMemoryTokenStore()),
        homeRepositoryProvider.overrideWithValue(
          AppShellTestEmptyHomeRepository(),
        ),
        directMessagesEnabledProvider.overrideWithValue(true),
        directMessageRepositoryProvider.overrideWithValue(inbox),
        notificationRepositoryProvider.overrideWithValue(notices),
        meProfileRepositoryProvider.overrideWithValue(profile),
        walletRepositoryProvider.overrideWithValue(
          AppShellTestNoopWalletRepository(),
        ),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const WenyouApp()),
    );
    await tester.pumpAndSettle();
    final router = container.read(appRouterProvider);
    for (final path in [
      '/notifications?section=directMessages',
      '/moments?tab=following',
      '/me',
      '/notifications',
    ]) {
      router.go(path);
      await tester.pumpAndSettle();
      expect(find.byType(NavigationBar), findsOneWidget);
      for (final key in [
        'message-section-tabs',
        'notification-mark-all-read',
        'notification-filter-menu',
        'me-profile-header',
        'me-open-settings',
        'me-open-wallet',
        'me-open-bookmarks',
      ]) {
        expect(find.byKey(Key(key), skipOffstage: false), findsNothing);
      }
      expect(find.text('外观'), path == '/me' ? findsOneWidget : findsNothing);
      for (final label in ['登录', '注册账号']) {
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
        final current = router.state.uri;
        expect(current.path, label == '登录' ? '/auth/login' : '/auth/register');
        expect(current.queryParameters['returnTo'], path);
        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle();
      }
    }
    expect(
      (
        notices.fetchCalls,
        notices.unreadReads,
        inbox.unreadReads,
        profile.fetchCalls,
      ),
      (0, 0, 0, 0),
    );
  });

  testWidgets('退出时已保活的我的与消息不重读私有列表，旧角标和资料消失', (tester) async {
    final notices = _Notifications();
    final inbox = _Inbox();
    final profile = MePageTestFakeMeProfileRepository();
    final container = ProviderContainer(
      overrides: [
        tokenStoreProvider.overrideWithValue(
          AppShellTestMemoryTokenStore(appShellTestTokens),
        ),
        meProfileRepositoryProvider.overrideWithValue(profile),
        notificationRepositoryProvider.overrideWithValue(notices),
        directMessagesEnabledProvider.overrideWithValue(true),
        directMessageRepositoryProvider.overrideWithValue(inbox),
        walletRepositoryProvider.overrideWithValue(
          AppShellTestNoopWalletRepository(),
        ),
      ],
    );
    addTearDown(container.dispose);
    final session = container.read(sessionControllerProvider.notifier);
    await session.restore();
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const IndexedStack(children: [MePage(), MessageCenterPage()]),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(profile.fetchCalls, greaterThan(0));
    expect(notices.fetchCalls, greaterThan(0));
    container.listen(
      directConversationListControllerProvider(DirectConversationView.inbox),
      (_, _) {},
    );
    await tester.pumpAndSettle();
    expect(inbox.listReads, 1);
    expect(container.read(directUnreadControllerProvider).counts.total, 2);
    final before = (
      profile.fetchCalls,
      inbox.listReads,
      inbox.unreadReads,
      notices.fetchCalls,
      notices.unreadReads,
    );
    await session.logoutLocally();
    await tester.pumpAndSettle();
    expect((
      profile.fetchCalls,
      inbox.listReads,
      inbox.unreadReads,
      notices.fetchCalls,
      notices.unreadReads,
    ), before);
    expect(
      find.byKey(const Key('me-profile-header'), skipOffstage: false),
      findsNothing,
    );
    expect(
      find.byKey(const Key('notification-filter-menu'), skipOffstage: false),
      findsNothing,
    );
    expect(find.text('注册账号', skipOffstage: false), findsNWidgets(2));
    expect(container.read(directUnreadControllerProvider).counts.total, 0);
  });
}

class _Notifications extends AppShellTestEmptyNotificationRepository {
  int unreadReads = 0;
  @override
  Future<int> fetchUnreadCount() async {
    unreadReads++;
    return 7;
  }
}

class _Inbox extends DirectConversationPageTestFakeRepository {
  int unreadReads = 0;
  int listReads = 0;
  @override
  Future<CursorPage<DirectConversation>> fetchConversations({
    required DirectConversationView view,
    String? cursor,
    int limit = 20,
  }) async {
    listReads++;
    return CursorPage(items: const [], hasMore: false);
  }

  @override
  Future<DirectUnreadCounts> fetchUnreadCounts() async {
    unreadReads++;
    return const DirectUnreadCounts(unreadMessages: 2, pendingRequests: 0);
  }
}

Future<void> _pumpRegistration(
  WidgetTester tester,
  _DeliveryRepository auth,
) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [authRepositoryProvider.overrideWithValue(auth)],
      child: MaterialApp(theme: AppTheme.light, home: const RegistrationPage()),
    ),
  );
  await tester.enterText(
    find.byKey(const Key('register-email')),
    'reader@example.com',
  );
  await tester.tap(find.byKey(const Key('register-request-code')));
  await tester.pumpAndSettle();
}

class _DeliveryRepository extends AppShellTestSuccessfulAuthRepository {
  _DeliveryRepository({this.uncertain = false});
  final bool uncertain;
  int calls = 0;
  int completions = 0;
  @override
  Future<RegistrationCodeInfo> requestRegistrationCode({
    required String email,
  }) async {
    calls++;
    if (uncertain) {
      throw const ApiFailure(
        userMessage: '稍后重试',
        businessCode: 42900,
        requestId: 'send-attempt',
      );
    }
    return const RegistrationCodeInfo(expiresIn: Duration(minutes: 15));
  }

  @override
  Future<SessionTokens> completeRegistration({
    required String email,
    required String code,
    required String username,
    required String password,
  }) async {
    completions++;
    throw const ApiFailure(
      userMessage: '验证码不正确，请检查后重试。',
      businessCode: 40112,
      requestId: 'complete-attempt',
    );
  }
}

class _CoolingRegistration extends AppShellTestSuccessfulAuthRepository {
  int calls = 0;
  @override
  Future<RegistrationCodeInfo> requestRegistrationCode({
    required String email,
  }) async {
    calls++;
    throw const ApiFailure(
      userMessage: '请稍后重试',
      retryAfter: Duration(seconds: 60),
    );
  }
}

class _PendingStore extends AppShellTestMemoryTokenStore {
  final pending = Completer<SessionTokens?>();
  @override
  Future<SessionTokens?> read() => pending.future;
}
