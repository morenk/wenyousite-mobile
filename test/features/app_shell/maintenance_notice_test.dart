import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wenyou_api/wenyou_api.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/wenyou_app.dart';
import 'package:wenyousite_mobile/core/network/network_providers.dart';
import 'package:wenyousite_mobile/features/app_shell/application/startup_controller.dart';
import 'package:wenyousite_mobile/features/app_shell/data/meta_repository.dart';
import 'package:wenyousite_mobile/features/home/data/home_repository.dart';

import '../../app_shell_test_support.dart';
import '../../support/deterministic_test_fonts.dart';
import '../threads/thread_detail_page_test_support.dart';

const _noticeTitle = '周五夜间维护';
const _noticeBody = '预计维护一小时，请提前保存草稿。';
const _dismiss = Key('home-notice-dismiss');
const _toggle = Key('home-notice-toggle');

void main() {
  setUpAll(loadDeterministicTestFonts);

  testWidgets('公开公告经生成客户端、真实启动和首页展示，展开关闭不阻挡发布', (tester) async {
    final meta = _Meta(_notice());
    await meta.open(tester);
    expect(find.text(_noticeTitle), findsOneWidget);
    expect(find.text(_noticeBody), findsNothing);
    await tester.tap(find.byKey(_toggle));
    await tester.pumpAndSettle();
    expect(find.text(_noticeBody), findsOneWidget);
    expect(
      find.byKey(const Key('global-publish')).hitTestable(),
      findsOneWidget,
    );
    await tester.tap(find.byKey(_dismiss));
    await tester.pumpAndSettle();
    expect(find.text(_noticeTitle), findsNothing);

    await _resume(tester);
    expect(meta.calls, 2);
    expect(find.text(_noticeTitle), findsNothing);
    meta.notice = _notice(title: '维护时间调整');
    await _resume(tester);
    expect(find.text('维护时间调整'), findsOneWidget);
    expect(find.text(_noticeBody), findsNothing);

    meta.offline = true;
    await _resume(tester);
    expect(find.text('维护时间调整'), findsOneWidget);
    meta.offline = false;
    meta.notice = null;
    await _resume(tester);
    expect(find.byKey(_toggle), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('公告到期自动移除，首页下拉读取新公告', (tester) async {
    final meta = _Meta(
      _notice(end: DateTime.now().toUtc().add(const Duration(minutes: 1))),
    );
    await meta.open(tester);
    expect(find.byKey(_toggle), findsOneWidget);
    await tester.pump(const Duration(minutes: 2));
    await tester.pumpAndSettle();
    expect(find.byKey(_toggle), findsNothing);
    expect(meta.calls, 1);

    meta.notice = _notice(title: '维护已结束');
    await tester.drag(
      find.byKey(const PageStorageKey('home-feed-scroll')),
      const Offset(0, 370),
    );
    await tester.pumpAndSettle();
    expect(meta.calls, 2);
    expect(find.text('维护已结束'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('迟到的首页刷新不覆盖回到前台后的新公告，也不恢复已关闭公告', (tester) async {
    final meta = _Meta(_notice());
    await meta.open(tester);
    Future<void> pull() async {
      await tester.drag(
        find.byKey(const PageStorageKey('home-feed-scroll')),
        const Offset(0, 370),
      );
      await tester.pumpAndSettle();
    }

    final oldRefresh = meta.delayNext = Completer<void>();
    await pull();
    expect(meta.calls, 2);
    meta.notice = _notice(title: '新维护安排');
    await _resume(tester);
    expect(find.text('新维护安排'), findsOneWidget);
    oldRefresh.complete();
    await tester.pumpAndSettle();
    expect(find.text('新维护安排'), findsOneWidget);
    expect(find.text(_noticeTitle), findsNothing);

    final beforeDismiss = meta.delayNext = Completer<void>();
    await pull();
    await tester.tap(find.byKey(_dismiss));
    await tester.pumpAndSettle();
    beforeDismiss.complete();
    await tester.pumpAndSettle();
    await pull();
    expect(meta.calls, 5);
    expect(find.byKey(_toggle), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('旧响应及空白、无效或超期公告不会阻止启动', (tester) async {
    final meta = _Meta();
    await meta.open(tester);
    for (final notice in [
      {},
      _notice(title: '  '),
      _notice(content: '  '),
      _notice()..['title'] = 10,
      _notice()..['endsAt'] = 'bad-time',
      _notice(start: DateTime.now().toUtc().add(const Duration(minutes: 5))),
      _notice(end: DateTime.now().toUtc().subtract(const Duration(minutes: 5))),
    ]) {
      meta.notice = notice;
      await _resume(tester);
      expect(find.byKey(_toggle), findsNothing);
      expect(find.byKey(const Key('home-category-menu')), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });

  test('错误或缺项的公告不应破坏既有启动兼容策略', () async {
    final meta = _Meta();
    for (final notice in [
      {'title': '缺少正文'},
      {'title': false},
      _notice()..['endsAt'] = 'bad-time',
      _notice()..['content'] = [],
      5,
    ]) {
      meta.notice = notice;
      final contract = await meta.repository.fetch();
      expect(contract.markdownContractVersion, 5);
      expect(contract.android.recommendedBuild, 100);
    }
  });

  testWidgets('公告内容换行可读、同文案不重复，窄屏大字保留关闭热区', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 720);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final meta = _Meta(_notice(content: '第一行\n第二行\n维护预计在十点结束。'));
    await meta.open(tester);
    expect(
      tester.getSize(find.byKey(_dismiss)).shortestSide,
      greaterThanOrEqualTo(WenyouFoundationMobile.minimumTouchTarget),
    );
    await tester.tap(find.byKey(_toggle));
    await tester.pumpAndSettle();
    expect(find.textContaining('维护预计在十点结束。'), findsOneWidget);
    await tester.tap(find.byKey(_dismiss));
    await tester.pumpAndSettle();
    expect(find.byKey(_toggle), findsNothing);
    meta.notice = _notice(content: _noticeTitle);
    await _resume(tester);
    expect(find.text(_noticeTitle), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

Map<String, Object?> _notice({
  String title = _noticeTitle,
  String content = _noticeBody,
  DateTime? start,
  DateTime? end,
}) {
  final now = DateTime.now().toUtc();
  return {
    'title': title,
    'content': content,
    'startsAt': (start ?? now.subtract(const Duration(hours: 1)))
        .toIso8601String(),
    'endsAt': (end ?? now.add(const Duration(hours: 1))).toIso8601String(),
  };
}

class _Meta {
  _Meta([this.notice]) {
    final dio = Dio(BaseOptions(baseUrl: 'https://offline.invalid'));
    addTearDown(() => dio.close(force: true));
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          requests.add('${options.method} ${options.path}');
          if (offline) {
            handler.reject(
              DioException.connectionError(
                requestOptions: options,
                reason: 'offline',
              ),
            );
            return;
          }
          final response =
              jsonDecode(
                    File(
                      'test/features/app_shell/fixtures/meta_public_5_40.json',
                    ).readAsStringSync(),
                  )
                  as Map<String, Object?>;
          final data = response['data']! as Map<String, Object?>;
          if (notice != null) data['maintenanceNotice'] = notice;
          final delay = delayNext;
          delayNext = null;
          if (delay != null) await delay.future;
          handler.resolve(
            Response(requestOptions: options, statusCode: 200, data: response),
          );
        },
      ),
    );
    repository = ApiMetaRepository(WenyouApi(dio: dio, interceptors: const []));
  }
  late final ApiMetaRepository repository;
  Object? notice;
  Completer<void>? delayNext;
  final requests = <String>[];
  int get calls => requests.length;
  bool offline = false;

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          metaRepositoryProvider.overrideWithValue(repository),
          tokenStoreProvider.overrideWithValue(AppShellTestMemoryTokenStore()),
          homeRepositoryProvider.overrideWithValue(
            ThreadDetailPageTestFakeHomeRepository(),
          ),
        ],
        child: const WenyouApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('home-category-menu')), findsOneWidget);
    expect(requests, ['GET /api/v1/meta']);
  }
}

Future<void> _resume(WidgetTester tester) async {
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
  await tester.pump();
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  await tester.pumpAndSettle();
}
