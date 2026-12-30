import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wenyousite_mobile/app/app_theme.dart';
import 'package:wenyousite_mobile/core/models/cursor_page.dart';
import 'package:wenyousite_mobile/core/network/api_failure.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_time_text.dart';
import 'package:wenyousite_mobile/features/direct_messages/application/direct_message_controllers.dart';
import 'package:wenyousite_mobile/features/direct_messages/domain/direct_message_models.dart';

import '../../support/deterministic_test_fonts.dart';
import 'direct_conversation_page_test_support.dart';

const _surface = Key('direct-quote-surface');
const _link = Key('direct-message-quote-reply');
final _source = directConversationPageTestTextMessage(
  id: 'source',
  senderId: 'user-2',
  content: '港口见，别迟到',
  createdAt: DateTime(2024, 1, 1, 23, 59),
);
final _reply =
    directConversationPageTestTextMessage(
      id: 'reply',
      senderId: 'user-1',
      content: '好，我会带上地图。',
      createdAt: DateTime(2024, 1, 2, 0, 1),
    ).copyWith(
      replyTo: const DirectMessageQuote(
        id: 'source',
        senderId: 'user-2',
        contentPreview: '港口见，别迟到',
      ),
    );

void main() {
  setUpAll(loadDeterministicTestFonts);
  for (final dark in [false, true]) {
    testWidgets('私聊引用可点，复核原消息后短暂高亮，跨午夜分组 dark=$dark', (tester) async {
      final repository = DirectConversationPageTestFakeRepository(
        messages: [_source, _reply],
      );
      await _open(tester, repository, dark: dark);
      expect(find.bySemanticsLabel('查看原消息，港口见，别迟到'), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is WenyouTimeText && widget.semanticsPrefix == '消息时间：',
        ),
        findsNWidgets(2),
      );
      await tester.tap(find.byKey(_link));
      await tester.pumpAndSettle();
      final tone = dark ? 'dark_2x' : 'light';
      expect(_highlighted(tester), isTrue);
      await expectLater(
        find.byKey(_surface),
        matchesGoldenFile('goldens/direct_quote_320_$tone.png'),
      );
      await tester.pump(const Duration(seconds: 2));
      expect(_highlighted(tester), isFalse);
    });
  }

  testWidgets('离屏原消息直接定位并能回到最新，跳过的私聊不触发已读', (tester) async {
    final repository = DirectConversationPageTestFakeRepository(
      messages: [
        _source,
        for (var i = 0; i < 50; i++)
          directConversationPageTestTextMessage(
            id: 'row-$i',
            senderId: 'user-2',
            content: '集合地点 $i',
            createdAt: DateTime(2024, 1, 2, 0, 0, i),
          ),
        _reply,
      ],
    );
    await _open(tester, repository);
    expect(find.byKey(const Key('direct-message-source')), findsNothing);
    repository.readThrough.clear();
    await tester.tap(find.byKey(_link));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('direct-message-surface-source')).hitTestable(),
      findsOneWidget,
    );
    expect(_highlighted(tester), isTrue);
    expect(repository.readThrough, isNot(contains('row-30')));
    await tester.tap(find.text('回到最新'));
    await tester.pumpAndSettle();
    expect(find.byKey(_link).hitTestable(), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('复核时原消息已被撤回，引用和正文同步失效', (tester) async {
    final repository = DirectConversationPageTestFakeRepository(
      messages: [_source, _reply],
    );
    await _open(tester, repository);
    repository.messages[0] = _source.asRecalled(DateTime(2024, 1, 2, 0, 2));
    await tester.tap(find.byKey(_link));
    await tester.pumpAndSettle();
    expect(find.text('原消息已撤回'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('查看原消息')), findsNothing);
    expect(find.textContaining('港口见，别迟到', findRichText: true), findsNothing);
    expect(_highlighted(tester), isFalse);
  });

  test('未读锚点前方多页重叠时，引用单次最多发起三次历史读取且可接续', () async {
    final repository = _PagedRepository(overlap: true);
    final controller = DirectConversationController(
      'conversation-1',
      repository,
      readingAndMessages: true,
      autoStart: false,
      pollInterval: Duration.zero,
    );
    addTearDown(controller.dispose);
    await controller.loadInitial();
    expect(
      await controller.locateQuote('reply', 'source'),
      DirectQuoteLocation.earlier,
    );
    expect(repository.calls, [null, '0', '1', '2']);
    expect(controller.state.messages.single.id, 'reply');
    expect(
      await controller.locateQuote('reply', 'source'),
      DirectQuoteLocation.found,
    );
    expect(controller.state.unreadAnchor, 'reply');
  });

  test('较早的引用沿连续游标补页，不拼接断档，命中后复核，撤权后清空', () async {
    final repository = _PagedRepository();
    final controller = DirectConversationController(
      'conversation-1',
      repository,
      readingAndMessages: true,
      autoStart: false,
      pollInterval: Duration.zero,
    );
    addTearDown(controller.dispose);
    await controller.loadInitial();
    expect(
      await controller.locateQuote('reply', 'foreign'),
      DirectQuoteLocation.inaccessible,
    );
    expect(repository.calls, [null]);
    expect(
      await controller.locateQuote('reply', 'source'),
      DirectQuoteLocation.earlier,
    );
    expect(repository.calls, [null, '0', '1', '2']);
    expect(
      await controller.locateQuote('reply', 'source'),
      DirectQuoteLocation.found,
    );
    expect(repository.calls, [null, '0', '1', '2', '3', 'source']);
    repository.revoked = true;
    expect(
      await controller.locateQuote('reply', 'source'),
      DirectQuoteLocation.inaccessible,
    );
    expect(controller.state.phase, DirectConversationPhase.failed);
    expect(controller.state.messages, isEmpty);
  });
}

bool _highlighted(WidgetTester tester) {
  final box = tester.widget<DecoratedBox>(
    find.byKey(const Key('direct-message-surface-source')),
  );
  return (box.decoration as BoxDecoration).boxShadow != null;
}

Future<void> _open(
  WidgetTester tester,
  DirectConversationPageTestFakeRepository repository, {
  bool dark = false,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(320, 800);
  addTearDown(tester.view.reset);
  final router = directConversationPageTestRouter();
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: directConversationPageTestOverrides(
        repository,
        readingAndMessages: true,
      ),
      child: RepaintBoundary(
        key: _surface,
        child: MaterialApp.router(
          debugShowCheckedModeBanner: false,
          theme: dark ? AppTheme.dark : AppTheme.light,
          routerConfig: router,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(dark ? 2 : 1)),
            child: child!,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

class _PagedRepository extends DirectConversationPageTestFakeRepository {
  _PagedRepository({this.overlap = false})
    : super(
        conversation: directConversationPageTestAcceptedConversation(
          anchor: overlap ? 'reply' : null,
        ),
      );
  final bool overlap;
  final calls = <String?>[];
  bool revoked = false;

  @override
  Future<CursorPage<DirectMessage>> fetchMessages({
    required String conversationId,
    String? cursor,
    String? after,
    String? fromMessageId,
    int limit = 30,
  }) async {
    calls.add(cursor ?? fromMessageId);
    if (revoked) {
      throw const ApiFailure(
        httpStatus: 403,
        reason: FailureReason.permissionDenied,
      );
    }
    if (fromMessageId != null || cursor == '3') {
      return CursorPage(items: [_source], hasMore: false);
    }
    if (cursor == null) {
      return CursorPage(items: [_reply], hasMore: true, cursor: '0');
    }
    final page = int.parse(cursor);
    return CursorPage(
      items: [
        directConversationPageTestTextMessage(
          id: 'p$cursor',
          senderId: 'user-2',
          content: '码头',
          createdAt: DateTime(2024, 1, 2, 0, overlap ? 2 : 0, 30 - page),
        ),
      ],
      hasMore: true,
      cursor: '${page + 1}',
    );
  }
}
