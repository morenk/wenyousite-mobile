import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:wenyou_api/wenyou_api.dart';
import 'package:wenyousite_mobile/app/app_router.dart';
import 'package:wenyousite_mobile/app/app_theme.dart';
import 'package:wenyousite_mobile/app/routes/content_routes.dart';
import 'package:wenyousite_mobile/core/network/api_failure.dart';
import 'package:wenyousite_mobile/core/network/network_providers.dart';
import 'package:wenyousite_mobile/features/app_shell/presentation/message_center_page.dart';
import 'package:wenyousite_mobile/features/direct_messages/application/direct_unread_controller.dart';
import 'package:wenyousite_mobile/features/notifications/application/notification_controllers.dart';
import 'package:wenyousite_mobile/features/notifications/data/notification_repository.dart';
import 'package:wenyousite_mobile/features/social/data/thread_interaction_repository.dart';
import 'package:wenyousite_mobile/features/social/data/thread_subscription_repository.dart';
import 'package:wenyousite_mobile/features/stickers/application/sticker_collection_controller.dart';
import 'package:wenyousite_mobile/features/threads/data/thread_detail_repository.dart';
import 'package:wenyousite_mobile/features/threads/domain/thread_detail_models.dart';

import '../threads/thread_detail_page_test_support.dart';

/// 离线模拟 HTTP 投递和回执，保留真实生成客户端、仓库、页面和路由。
class NotificationDeliveryInbox {
  NotificationDeliveryInbox(this.items) {
    final dio = Dio(BaseOptions(baseUrl: 'https://offline.invalid'));
    addTearDown(() => dio.close(force: true));
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          requests.add(options);
          final isList = options.path == '/api/v1/notifications';
          final page = isList ? List.of(items) : null;
          if (isList && holdNextList != null) {
            final wait = holdNextList;
            holdNextList = null;
            await wait;
          }
          handler.resolve(
            Response(
              requestOptions: options,
              statusCode: 200,
              data: {
                'code': 0,
                'message': 'ok',
                if (isList) 'meta': {'cursor': null, 'hasMore': false},
                'data': isList
                    ? page
                    : options.path == '/api/v1/notifications/unread'
                    ? {'unreadCount': unread ?? (writes.isEmpty ? 1 : 0)}
                    : {'message': 'ok'},
              },
            ),
          );
        },
      ),
    );
    repository = ApiNotificationRepository(
      WenyouApi(dio: dio, interceptors: const []).getNotificationsApi(),
    );
  }

  final List<Map<String, Object?>> items;
  int? unread;
  Future<void>? holdNextList;
  final requests = <RequestOptions>[];
  Iterable<RequestOptions> get listReads => requests.where(
    (request) =>
        request.method == 'GET' && request.path == '/api/v1/notifications',
  );
  late final ProviderContainer container;

  Future<void> pollUnread(WidgetTester tester) async {
    final done = container
        .read(notificationUnreadControllerProvider.notifier)
        .refresh();
    await tester.pumpAndSettle();
    expect(await done, isTrue);
  }

  late final ApiNotificationRepository repository;
  Iterable<RequestOptions> get writes =>
      requests.where((request) => request.method != 'GET');

  Future<GoRouter> open(
    WidgetTester tester, {
    String accountId = 'viewer-1',
    bool useAppShell = false,
    ThreadDetailModel? detail,
    ApiFailure? threadFailure,
    bool dark = false,
    Size size = const Size(390, 844),
    double textScale = 1,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    container = ProviderContainer(
      overrides: [
        directMessagesEnabledProvider.overrideWithValue(false),
        stickersEnabledProvider.overrideWithValue(false),
        tokenStoreProvider.overrideWithValue(
          ThreadDetailPageTestMemoryTokenStore(),
        ),
        sessionRemoteProvider.overrideWithValue(
          ThreadDetailPageTestFakeSessionRemote(),
        ),
        notificationRepositoryProvider.overrideWithValue(repository),
        threadDetailRepositoryProvider.overrideWithValue(
          ThreadDetailPageTestFakeThreadDetailRepository(
            threadFailure: threadFailure,
            detail: detail,
          ),
        ),
        threadInteractionRepositoryProvider.overrideWithValue(
          ThreadDetailPageTestFakeThreadInteractionRepository(),
        ),
        threadSubscriptionRepositoryProvider.overrideWithValue(
          ThreadDetailPageTestFakeThreadSubscriptionRepository(),
        ),
      ],
    );
    addTearDown(container.dispose);
    await container
        .read(sessionControllerProvider.notifier)
        .authenticate(threadDetailPageTestTokensFor(accountId));

    final router = useAppShell
        ? (container.read(appRouterProvider)..go('/notifications'))
        : GoRouter(
            initialLocation: '/notifications',
            routes: [
              GoRoute(
                path: '/notifications',
                builder: (_, _) => const MessageCenterPage(),
              ),
              ...buildContentRoutes(),
            ],
          );
    if (!useAppShell) addTearDown(router.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          theme: dark ? AppTheme.dark : AppTheme.light,
          routerConfig: router,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return router;
  }
}
