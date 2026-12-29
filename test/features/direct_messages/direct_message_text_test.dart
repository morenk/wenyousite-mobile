import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wenyousite_mobile/app/app_theme.dart';
import 'package:wenyousite_mobile/core/application/visibility_cache_invalidation.dart';
import 'package:wenyousite_mobile/features/direct_messages/application/direct_message_controllers.dart';
import 'package:wenyousite_mobile/features/direct_messages/application/direct_message_repository_ports.dart';
import 'package:wenyousite_mobile/features/direct_messages/domain/direct_message_models.dart';

import '../../support/deterministic_test_fonts.dart';
import 'direct_conversation_page_test_support.dart';

const _raw =
    '港口见  别迟到\n\n[旅团入口](/join/AbCdEfGh_123-XYZ)\n'
    '一、带上地图\n二、检查时间\n三、找到入口\n四、等钟声响起\n五、向北出发\n**一路顺风**。';
const _visible =
    '港口见  别迟到\n\n旅团入口\n'
    '一、带上地图\n二、检查时间\n三、找到入口\n四、等钟声响起\n五、向北出发\n**一路顺风**。';
const _surface = Key('direct-reading-surface');

void main() {
  setUpAll(loadDeterministicTestFonts);
  testWidgets('未读位置对齐首条，仅已展示消息前进已读，可选择或取消引用', (tester) async {
    final repository = DirectConversationPageTestFakeRepository(
      conversation: directConversationPageTestAcceptedConversation(
        anchor: 'row-3',
      ),
      messages: [
        for (var i = 0; i < 34; i++)
          directConversationPageTestTextMessage(
            id: 'row-$i',
            senderId: 'user-2',
            content: '一起去港口 · $i',
            createdAt: DateTime(2024, 1, 1, 9, i),
          ),
      ],
    );
    final router = directConversationPageTestRouter();
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: directConversationPageTestOverrides(
          repository,
          readingAndMessages: true,
        ),
        child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('以下为未读消息').hitTestable(), findsOneWidget);
    expect(repository.readThrough, isNotEmpty);
    expect(repository.readThrough, isNot(contains('row-33')));
    await tester.longPress(
      find.byKey(const ValueKey('direct-message-actions-row-3')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('direct-message-reply-row-3')));
    await tester.pumpAndSettle();
    expect(find.byTooltip('取消引用'), findsOneWidget);
    await tester.tap(find.byTooltip('取消引用'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('取消引用'), findsNothing);
    await tester.drag(
      find.byType(CustomScrollView).first,
      const Offset(0, -480),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('direct-conversation-back-unread')));
    await tester.pumpAndSettle();
    expect(find.text('以下为未读消息').hitTestable(), findsOneWidget);
  });

  for (final dark in [false, true]) {
    final suffix = dark ? 'dark_320_2x' : 'light_360';
    testWidgets('消息候选画面 长私聊从开头展开、保留换行和可见名称，支持选字与复制 $suffix', (tester) async {
      final container = await _open(tester, dark: dark);
      String? copied;
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map<Object?, Object?>)['text'] as String?;
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      await tester.tap(find.text('展开阅读'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<SelectableText>(find.byType(SelectableText)).data,
        _visible,
      );
      expect(tester.takeException(), isNull);
      await expectLater(
        find.byKey(_surface),
        matchesGoldenFile('goldens/direct_reading_$suffix.png'),
      );
      await tester.tap(find.byTooltip('复制全文'));
      await tester.pumpAndSettle();
      expect(copied, _visible);
      expect(find.byTooltip('已复制全文'), findsOneWidget);
      final editable = tester.state<EditableTextState>(
        find.descendant(
          of: find.byType(SelectableText),
          matching: find.byType(EditableText),
        ),
      );
      editable.userUpdateTextEditingValue(
        editable.textEditingValue.copyWith(
          selection: const TextSelection(baseOffset: 0, extentOffset: 3),
        ),
        SelectionChangedCause.longPress,
      );
      editable.copySelection(SelectionChangedCause.toolbar);
      await tester.pumpAndSettle();
      expect(copied, '港口见');
      container.read(contentVisibilityRevisionProvider.notifier).advance();
      await tester.pumpAndSettle();
      expect(find.byType(SelectableText), findsNothing);
      expect(find.byTooltip('复制全文'), findsNothing);
      expect(find.byTooltip('已复制全文'), findsNothing);
      expect(find.text('消息已不可用'), findsOneWidget);
    });
  }

  testWidgets('长按短消息可选字，撤回后全文和复制入口一并失效', (tester) async {
    final container = await _open(tester, text: '周末见');
    expect(find.text('展开阅读'), findsNothing);
    await tester.longPress(
      find.byKey(const ValueKey('direct-message-actions-text')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('direct-message-select-text')));
    await tester.pumpAndSettle();
    expect(find.byType(SelectableText), findsOneWidget);
    final provider = directConversationControllerProvider('conversation-1');
    final repository =
        container.read(directMessageRepositoryProvider)
            as DirectConversationPageTestFakeRepository;
    final message = repository.messages.single;
    repository.messages[0] = DirectMessage(
      id: message.id,
      conversationId: message.conversationId,
      senderId: message.senderId,
      recipientId: message.recipientId,
      createdAt: message.createdAt,
      recalledAt: DateTime(2024, 1, 1, 9, 2),
    );
    await container.read(provider.notifier).refresh();
    await tester.pumpAndSettle();
    expect(find.text('周末见'), findsNothing);
    expect(find.byTooltip('复制全文'), findsNothing);
    expect(find.text('消息已不可用'), findsOneWidget);

    // 旧的最近窗口、增量结果都可能晚于撤回抵达。不能把旧内容带回面板。
    repository.messages[0] = message;
    await container.read(provider.notifier).refresh();
    repository.pendingAfterMessages.add(message);
    await container.read(provider.notifier).pollLatest();
    await tester.pumpAndSettle();
    final cached = container.read(provider).messages.single;
    expect(cached.isRecalled, isTrue);
    expect(cached.content, isNull);
    expect(cached.media, isNull);
    expect(find.byType(SelectableText), findsNothing);
    expect(find.byTooltip('复制全文'), findsNothing);
    expect(find.text('消息已不可用'), findsOneWidget);
  });
}

Future<ProviderContainer> _open(
  WidgetTester tester, {
  bool dark = false,
  String text = _raw,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(dark ? 320 : 360, 800);
  addTearDown(tester.view.reset);
  final repository = DirectConversationPageTestFakeRepository(
    messages: [
      directConversationPageTestTextMessage(
        id: 'text',
        senderId: 'user-2',
        content: text,
        createdAt: DateTime(2024, 1, 1, 9),
      ),
    ],
  );
  final container = ProviderContainer(
    overrides: directConversationPageTestOverrides(repository),
  );
  addTearDown(container.dispose);
  final router = directConversationPageTestRouter();
  addTearDown(router.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: RepaintBoundary(
        key: _surface,
        child: MaterialApp.router(
          debugShowCheckedModeBanner: false,
          theme: dark ? AppTheme.dark : AppTheme.light,
          routerConfig: router,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(dark ? 2 : 1),
              disableAnimations: dark,
            ),
            child: child!,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return container;
}
