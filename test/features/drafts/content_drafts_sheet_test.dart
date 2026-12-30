import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wenyousite_mobile/app/app_theme.dart';
import 'package:wenyousite_mobile/core/media/media_display.dart';
import 'package:wenyousite_mobile/core/network/api_failure.dart';
import 'package:wenyousite_mobile/features/drafts/application/content_drafts_controller.dart';
import 'package:wenyousite_mobile/features/drafts/data/content_draft_repository.dart';
import 'package:wenyousite_mobile/features/drafts/domain/content_draft_models.dart';
import 'package:wenyousite_mobile/features/drafts/presentation/content_drafts_sheet.dart';

import '../../support/deterministic_test_fonts.dart';

void main() {
  setUpAll(loadDeterministicTestFonts);

  testWidgets('正文草稿元信息按码点统计并排除代码里的图片字面量', (tester) async {
    const source =
        '夏夜😀\n\n![月亮](https://cdn.example.com/moon.png)\n\n`![代码](https://cdn.example.com/a.png)`';
    final controller = await _readyController([
      _draft(slot: 1, content: source),
    ]);
    await _pumpSheet(tester, controller, currentContent: '当前正文');
    expect(find.text('84 字 · 1 张图片'), findsOneWidget);
  });

  for (final dark in [false, true]) {
    final mode = dark ? 'dark' : 'light';
    testWidgets('正文草稿元信息重复图片与更新时间 320 $mode', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 640);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      const source =
          '白夜的故事\n\n![图片](https://cdn.example.com/moon.png)\n\n![图片](https://cdn.example.com/moon.png)';
      final controller = await _readyController([
        _draft(slot: 1, content: source, updatedAt: DateTime(2025, 8, 10)),
      ]);
      await _pumpSheet(tester, controller, currentContent: '当前正文', dark: dark);
      expect(find.text('${source.runes.length} 字 · 2 张图片'), findsOneWidget);
      expect(find.text('2025-08-10'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('更新于')), findsOneWidget);
      expect(tester.takeException(), isNull);
      await expectLater(
        find.byType(ContentDraftsSheet),
        matchesGoldenFile('goldens/writing_drafts_320_$mode.png'),
      );
    });
  }

  testWidgets('正文草稿列表复用颜色摘要并保留代码字面', (tester) async {
    const source =
        '<span data-wenyou-color-v1="#D14343">**中文😀** `a < b`</span>';
    final controller = await _readyController([
      _draft(slot: 1, content: source),
    ]);
    await _pumpSheet(tester, controller, currentContent: '当前正文');
    expect(find.text('中文😀 a < b'), findsOneWidget);
    expect(find.textContaining('data-wenyou-color-v1'), findsNothing);
    expect(controller.state.drafts.single.content, source);
    expect(tester.takeException(), isNull);
  });

  testWidgets('颜色云草稿拒绝保存时保留当前正文并显示颜色提示', (tester) async {
    const source = '<span data-wenyou-color-v1="#123456">有色正文</span>';
    final repository = _FakeRepository(
      [],
      createFailure: const ApiFailure.textColorUnavailable(),
    );
    final controller = ContentDraftsController(repository, autoStart: false);
    await controller.load();
    await _pumpSheet(tester, controller, currentContent: source);
    await tester.tap(find.byKey(const Key('content-drafts-quick-save')));
    await tester.pumpAndSettle();
    expect(find.text('暂时无法保存文字颜色，草稿已保留。'), findsOneWidget);
    expect(controller.state.actionFailure?.businessCode, 40016);
    expect(controller.state.usage.usedSlots, 0);
    expect(
      tester
          .widget<ContentDraftsSheet>(find.byType(ContentDraftsSheet))
          .currentContent,
      source,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('320dp 两倍字号快捷保存完整容纳文案', (tester) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = await _readyController([]);
    await _pumpSheet(tester, controller, currentContent: '当前正文', textScale: 2);
    final label = find.text('保存到空闲位');
    final element = tester.element(label);
    final text = tester.widget<Text>(label);
    final painter = TextPainter(
      text: TextSpan(
        text: text.data,
        style: DefaultTextStyle.of(element).style.merge(text.style),
      ),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(element),
    )..layout(maxWidth: tester.getSize(label).width);
    expect(tester.getSize(label).height, greaterThanOrEqualTo(painter.height));
    painter.dispose();
    expect(tester.takeException(), isNull);
  });

  testWidgets('320dp 两倍字号仍可区分恢复、覆盖和空位保存，按钮保留触控面积', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = await _readyController([
      _draft(slot: 1, content: '窗前的小竹篮里，放着一张折好的地图。'),
    ]);
    await _pumpSheet(tester, controller, currentContent: '待保存正文', textScale: 2);

    for (final key in [
      'content-draft-restore-1',
      'content-draft-overwrite-1',
    ]) {
      final action = find.byKey(Key(key));
      expect(action.hitTestable(), findsOneWidget);
      expect(tester.getSize(action).shortestSide, greaterThanOrEqualTo(48));
    }
    expect(find.bySemanticsLabel('恢复草稿位 1'), findsOneWidget);
    expect(find.bySemanticsLabel('覆盖草稿位 1'), findsOneWidget);
    expect(find.bySemanticsLabel('删除草稿位 1'), findsOneWidget);
    final delete = find.byKey(const Key('content-draft-delete-1'));
    expect(tester.takeException(), isNull);
    expect(delete.hitTestable(), findsOneWidget);
    expect(tester.getSize(delete).shortestSide, greaterThanOrEqualTo(48));
    await tester.tap(delete);
    await tester.pumpAndSettle();
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(controller.state.draftAt(1), isNotNull);

    final save = find.byKey(const Key('content-draft-save-2'));
    await tester.ensureVisible(save);
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('保存当前正文到草稿位 2'), findsOneWidget);
    expect(tester.getSize(save).shortestSide, greaterThanOrEqualTo(48));
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(controller.state.draftAt(2)?.content, '待保存正文');
    expect(tester.takeException(), isNull);
  });

  testWidgets('云草稿恢复先传授权展示映射，正文仍保留原 URL', (tester) async {
    const source = 'https://cdn.example/original.gif';
    const display = MediaDisplay(
      url: 'https://cdn.example/full.webp',
      width: 320,
      height: 180,
      bytes: 180,
      animated: true,
      frameCount: 2,
      durationMs: 360,
      loopCount: 2,
    );
    final repository = _FakeRepository(
      [_draft(slot: 1)],
      freshContent: '![图片]($source)',
      freshDisplays: {source: display},
    );
    final controller = ContentDraftsController(repository, autoStart: false);
    await controller.load();
    final events = <Object>[];
    await _pumpSheet(
      tester,
      controller,
      currentContent: '',
      onRestoreDisplays: (values) => events.add(values[source]!.url),
      onRestore: events.add,
    );
    await tester.tap(find.byKey(const Key('content-draft-restore-1')));
    await tester.pumpAndSettle();
    expect(events, [display.url, '![图片]($source)']);
  });

  testWidgets('360dp 窄屏完整展示用量和五个草稿位且无横向溢出', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = await _readyController([
      _draft(slot: 1),
      _draft(slot: 3),
    ]);

    await _pumpSheet(tester, controller, currentContent: '当前正文');

    expect(find.text('2/5'), findsOneWidget);
    expect(find.byKey(const Key('content-draft-slot-1')), findsOneWidget);
    expect(find.byKey(const Key('content-draft-slot-2')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'^草稿位 1(?:\n|$)')), findsOneWidget);
    await expectLater(
      find.byKey(const Key('content-drafts-auto-save')),
      matchesGoldenFile('goldens/content_drafts_auto_save_off_360.png'),
    );
    await tester.ensureVisible(find.byKey(const Key('content-draft-slot-5')));
    expect(find.byKey(const Key('content-draft-slot-5')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('保存到空槽并在面板内立即显示服务端结果', (tester) async {
    final repository = _FakeRepository([_draft(slot: 1)]);
    final controller = ContentDraftsController(repository, autoStart: false);
    await controller.load();
    await _pumpSheet(tester, controller, currentContent: '当前编辑器正文');
    final save = find.byKey(const Key('content-draft-save-2'));
    await tester.ensureVisible(save);

    await tester.tap(save);
    await tester.pumpAndSettle();

    expect(repository.createdSlots, [2]);
    expect(controller.state.draftAt(2)?.content, '当前编辑器正文');
    expect(find.text('正文已保存到草稿位 2。'), findsOneWidget);
    expect(find.byKey(const Key('content-drafts-success')), findsNothing);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text('正文已保存到草稿位 2。'), findsNothing);
    await _pumpSheet(tester, controller, currentContent: '当前编辑器正文');
    await tester.pumpAndSettle();
    expect(find.text('正文已保存到草稿位 2。'), findsNothing);
    expect(repository.createdSlots, [2]);
  });

  testWidgets('草稿位 1 已有内容时确认后开启并显示自动保存状态', (tester) async {
    final repository = _FakeRepository([_draft(slot: 1)]);
    final controller = ContentDraftsController(
      repository,
      autoStart: false,
      autoSaveDebounce: Duration.zero,
      requestIdFactory: () => _requestId,
    );
    await controller.load();
    await _pumpSheet(tester, controller, currentContent: '自动保存正文');

    expect(
      tester
          .widget<Switch>(
            find.byKey(const Key('content-drafts-auto-save-switch')),
          )
          .value,
      isFalse,
    );
    expect(
      tester
          .widget<Switch>(
            find.byKey(const Key('content-drafts-auto-save-switch')),
          )
          .onChanged,
      isNotNull,
    );

    await tester.tap(find.byKey(const Key('content-drafts-auto-save-switch')));
    await tester.pumpAndSettle();
    expect(find.text('开启自动保存？'), findsOneWidget);
    expect(find.text('修改正文时将自动覆盖草稿 1。'), findsOneWidget);
    await tester.tap(find.text('开启'));
    await tester.pumpAndSettle();

    expect(repository.updateVersions, isEmpty);
    expect(controller.state.autoSaveEnabled, isTrue);
    expect(
      tester
          .widget<Switch>(
            find.byKey(const Key('content-drafts-auto-save-switch')),
          )
          .value,
      isTrue,
    );
    expect(find.text('等待保存修改'), findsOneWidget);
  });

  for (final content in [
    '新的本地正文',
    '云端旧正文',
    '   ',
    '![图](https://local.invalid/wenyou-pending/id)',
  ]) {
    testWidgets('失败后重新开启按正文是否会覆盖草稿 1 提示，取消不写 <$content>', (tester) async {
      final repository = _FakeRepository([_draft(slot: 1)], conflictOnce: true);
      final controller = ContentDraftsController(
        repository,
        autoStart: false,
        autoSaveDebounce: Duration.zero,
      );
      await controller.load();
      controller.enableAutoSave('本机正文');
      controller.updateAutoSaveContent('发生冲突的修改');
      await tester.pump(const Duration(milliseconds: 5));
      expect(controller.state.autoSaveStatus, ContentDraftAutoSaveStatus.error);
      expect(repository.updateVersions, [3]);

      await _pumpSheet(tester, controller, currentContent: content);
      final toggle = find.byKey(const Key('content-drafts-auto-save-switch'));
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      final willSave = content == '新的本地正文';
      expect(
        find.text(willSave ? '将用当前正文覆盖草稿 1。' : '修改正文时将自动覆盖草稿 1。'),
        findsOneWidget,
      );
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
      expect(repository.updateVersions, [3]);
      expect(controller.state.autoSaveEnabled, isFalse);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      await tester.tap(find.text('开启'));
      await tester.pumpAndSettle();
      expect(controller.state.autoSaveEnabled, isTrue);
      expect(repository.updateVersions, [3, if (willSave) 3]);
      expect(controller.draftAt(1)?.content, willSave ? content : '云端旧正文');
    });
  }

  for (final slot in [1, 2]) {
    testWidgets('确认恢复草稿 $slot 后按实际位置更新自动保存基线', (tester) async {
      final repo = _FakeRepository([_draft(slot: 1), _draft(slot: 2)]);
      final controller = ContentDraftsController(
        repo,
        autoStart: false,
        autoSaveDebounce: Duration.zero,
      );
      await controller.load();
      controller.enableAutoSave('本地原文');
      await _pumpSheet(
        tester,
        controller,
        currentContent: '本地原文',
        onRestore: controller.updateAutoSaveContent,
      );
      // 编辑器在面板关闭后仍然监听本次编辑会话。
      final subscription =
          ProviderScope.containerOf(
            tester.element(find.byType(ContentDraftsSheet)),
            listen: false,
          ).listen(
            contentDraftsControllerProvider(_testDraftSessionKey),
            (_, _) {},
          );
      addTearDown(subscription.close);
      final restore = find.byKey(Key('content-draft-restore-$slot'));
      await tester.ensureVisible(restore);
      await tester.tap(restore);
      await tester.pumpAndSettle();
      await tester.tap(find.text('覆盖并恢复'));
      await tester.pumpAndSettle();
      expect(repo.updateVersions, [if (slot == 2) 3]);
      expect(controller.draftAt(1)?.content, '云端最新版');
      controller.updateAutoSaveContent('本地原文');
      await tester.pump(const Duration(milliseconds: 5));
      expect(repo.updateVersions, [if (slot == 2) 3, 4]);
      expect(controller.draftAt(1)?.content, '本地原文');
    });
  }

  testWidgets('恢复最新版前明确确认，且回调只返回正文', (tester) async {
    final controller = await _readyController([_draft(slot: 1)]);
    String? restored;
    await _pumpSheet(
      tester,
      controller,
      currentContent: '本机未完成正文',
      onRestore: (content) => restored = content,
    );
    final restore = find.byKey(const Key('content-draft-restore-1'));
    await tester.ensureVisible(restore);

    await tester.tap(restore);
    await tester.pumpAndSettle();

    expect(find.text('恢复草稿 1？'), findsOneWidget);
    expect(restored, isNull);
    await tester.tap(find.text('覆盖并恢复'));
    await tester.pumpAndSettle();

    expect(restored, '云端最新版');
  });

  testWidgets('删除需要确认且不会修改当前编辑器正文', (tester) async {
    final repository = _FakeRepository([_draft(slot: 1)]);
    final controller = ContentDraftsController(repository, autoStart: false);
    await controller.load();
    var restored = false;
    await _pumpSheet(
      tester,
      controller,
      currentContent: '本机正文',
      onRestore: (_) => restored = true,
    );
    final delete = find.byKey(const Key('content-draft-delete-1'));
    await tester.ensureVisible(delete);
    await tester.tap(delete);
    await tester.pumpAndSettle();
    expect(find.text('删除草稿 1？'), findsOneWidget);
    expect(find.text('删除后无法恢复。当前正文不变。'), findsOneWidget);
    expect(repository.removedIds, isEmpty);
    await tester.tap(find.text('删除'));
    await tester.pumpAndSettle();

    expect(repository.removedIds, ['draft-1']);
    expect(controller.state.drafts, isEmpty);
    expect(restored, isFalse);
    expect(find.byKey(const Key('content-drafts-success')), findsNothing);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text('草稿位 1 的正文已删除。'), findsNothing);
  });

  testWidgets('点击删除只打开确认，取消保留自动保存，在途禁止重复删除其他草稿', (tester) async {
    final deletion = Completer<void>();
    final repository = _FakeRepository([
      _draft(slot: 1),
      _draft(slot: 2),
    ], deletion: deletion);
    final controller = ContentDraftsController(repository, autoStart: false);
    await controller.load();
    controller.enableAutoSave('当前正文');
    await _pumpSheet(tester, controller, currentContent: '当前正文');
    final first = find.byKey(const Key('content-draft-delete-1'));
    final second = find.byKey(const Key('content-draft-delete-2'));

    await tester.tap(first);
    await tester.pumpAndSettle();
    expect(find.textContaining('并将关闭自动保存'), findsOneWidget);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(controller.state.autoSaveEnabled, isTrue);
    expect(controller.state.usage.usedSlots, 2);
    expect(repository.removedIds, isEmpty);

    await tester.tap(first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('删除'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    final otherDelete = find.descendant(
      of: second,
      matching: find.byType(IconButton),
    );
    expect(tester.widget<IconButton>(otherDelete).onPressed, isNull);
    expect(repository.removedIds, ['draft-1']);
    expect(repository.removeVersions, [3]);
    deletion.complete();
    await tester.pumpAndSettle();
    expect(controller.state.autoSaveEnabled, isFalse);
    expect(controller.state.draftAt(1), isNull);
    expect(controller.state.draftAt(2), isNotNull);
    expect(controller.state.usage.usedSlots, 1);
  });

  testWidgets('满额时仍可覆盖，自动保存与手动覆盖的同一次冲突只提示一次', (tester) async {
    final repository = _FakeRepository([
      for (var slot = 1; slot <= 5; slot++) _draft(slot: slot),
    ], conflictOnce: true);
    final controller = ContentDraftsController(repository, autoStart: false);
    await controller.load();
    controller.enableAutoSave('本机待保存正文');
    await _pumpSheet(tester, controller, currentContent: '本机待保存正文');
    expect(find.text('草稿位已满'), findsOneWidget);
    final quickSave = find.byKey(const Key('content-drafts-quick-save'));
    expect(
      tester
          .widget<OutlinedButton>(
            find.descendant(
              of: quickSave,
              matching: find.byType(OutlinedButton),
            ),
          )
          .onPressed,
      isNull,
    );

    await tester.tap(find.byKey(const Key('content-draft-overwrite-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('确认覆盖'));
    await tester.pumpAndSettle();
    expect(controller.state.autoSaveEnabled, isFalse);
    expect(find.text('内容已在其他位置修改'), findsOneWidget);
    expect(
      find.byKey(const Key('content-drafts-retry-conflict')),
      findsOneWidget,
    );
    expect(controller.state.conflict?.pendingContent, '本机待保存正文');
  });

  testWidgets('版本冲突保留当前正文并要求基于最新版二次确认', (tester) async {
    final repository = _FakeRepository([_draft(slot: 1)], conflictOnce: true);
    final controller = ContentDraftsController(repository, autoStart: false);
    await controller.load();
    await _pumpSheet(tester, controller, currentContent: '本机待保存正文');
    final overwrite = find.byKey(const Key('content-draft-overwrite-1'));
    await tester.ensureVisible(overwrite);

    await tester.tap(overwrite);
    await tester.pumpAndSettle();
    await tester.tap(find.text('确认覆盖'));
    await tester.pumpAndSettle();

    expect(repository.updateVersions, [3]);
    expect(
      find.byKey(const Key('content-drafts-retry-conflict')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('content-drafts-retry-conflict')));
    await tester.pumpAndSettle();
    expect(find.text('覆盖草稿位 1 的最新版？'), findsOneWidget);
    expect(controller.state.conflict?.pendingContent, '本机待保存正文');

    await tester.tap(find.text('仍然覆盖'));
    await tester.pumpAndSettle();
    expect(repository.updateVersions, [3, 4]);
    expect(controller.state.draftAt(1)?.content, '本机待保存正文');
  });
}

Future<ContentDraftsController> _readyController(
  List<ContentDraft> drafts,
) async {
  final controller = ContentDraftsController(
    _FakeRepository(drafts),
    autoStart: false,
  );
  await controller.load();
  return controller;
}

Future<void> _pumpSheet(
  WidgetTester tester,
  ContentDraftsController controller, {
  required String currentContent,
  ValueChanged<String>? onRestore,
  ValueChanged<Map<String, MediaDisplay>>? onRestoreDisplays,
  double textScale = 1,
  bool dark = false,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        contentDraftsControllerProvider.overrideWith(
          (ref, sessionKey) => controller,
        ),
      ],
      child: MaterialApp(
        theme: dark ? AppTheme.dark : AppTheme.light,
        debugShowCheckedModeBanner: false,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: Scaffold(
          body: ContentDraftsSheet(
            draftSessionKey: _testDraftSessionKey,
            currentContent: currentContent,
            onRestore: onRestore ?? (_) {},
            onRestoreDisplays: onRestoreDisplays,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

class _FakeRepository implements ContentDraftRepository {
  _FakeRepository(
    List<ContentDraft> drafts, {
    this.conflictOnce = false,
    this.freshContent = '云端最新版',
    this.freshDisplays = const {},
    this.createFailure,
    this.deletion,
  }) : _drafts = [...drafts];

  final List<ContentDraft> _drafts;
  final bool conflictOnce;
  final String freshContent;
  final Map<String, MediaDisplay> freshDisplays;
  final ApiFailure? createFailure;
  final Completer<void>? deletion;
  final List<int?> createdSlots = [];
  final List<String> removedIds = [];
  final List<int> removeVersions = [];
  final List<int> updateVersions = [];
  var _didConflict = false;

  @override
  Future<ContentDraft> create(
    String content, {
    int? slot,
    required String clientRequestId,
  }) async {
    createdSlots.add(slot);
    if (createFailure case final failure?) throw failure;
    final selected = slot ?? 2;
    final saved = _draft(slot: selected, content: content, version: 1);
    _drafts.add(saved);
    return saved;
  }

  @override
  Future<ContentDraftCollection> fetchCollection() async {
    return ContentDraftCollection(
      drafts: [..._drafts],
      usage: ContentDraftSlotUsage(
        usedSlots: _drafts.length,
        maxSlots: 5,
        occupiedSlots: _drafts.map((draft) => draft.slot).toSet(),
      ),
    );
  }

  @override
  Future<ContentDraft> fetchById(String id) async {
    final current = _drafts.singleWhere((draft) => draft.id == id);
    final fresh = ContentDraft(
      id: current.id,
      userId: current.userId,
      slot: current.slot,
      content: freshContent,
      mediaDisplays: freshDisplays,
      version: current.version + 1,
      createdAt: current.createdAt,
      updatedAt: current.updatedAt.add(const Duration(minutes: 1)),
    );
    _drafts
      ..removeWhere((draft) => draft.id == id)
      ..add(fresh);
    return fresh;
  }

  @override
  Future<void> remove(String id, {required int version}) async {
    removedIds.add(id);
    removeVersions.add(version);
    await deletion?.future;
    _drafts.removeWhere((draft) => draft.id == id);
  }

  @override
  Future<ContentDraft> update({
    required String id,
    required String content,
    required int version,
  }) async {
    updateVersions.add(version);
    if (conflictOnce && !_didConflict) {
      _didConflict = true;
      throw const ApiFailure(
        userMessage: '内容已在其他位置修改',
        httpStatus: 409,
        businessCode: 40002,
      );
    }
    final current = _drafts.singleWhere((draft) => draft.id == id);
    final saved = ContentDraft(
      id: current.id,
      userId: current.userId,
      slot: current.slot,
      content: content,
      version: version + 1,
      createdAt: current.createdAt,
      updatedAt: current.updatedAt.add(const Duration(minutes: 1)),
    );
    _drafts
      ..removeWhere((draft) => draft.id == id)
      ..add(saved);
    return saved;
  }
}

final Object _testDraftSessionKey = Object();
const _requestId = '11111111-1111-4111-8111-111111111111';

ContentDraft _draft({
  required int slot,
  String content = '云端旧正文',
  int version = 3,
  DateTime? updatedAt,
}) {
  return ContentDraft(
    id: 'draft-$slot',
    userId: 'user-one',
    slot: slot,
    content: content,
    version: version,
    createdAt: DateTime.utc(2026, 8, 9),
    updatedAt: updatedAt ?? DateTime.utc(2026, 8, 10),
  );
}
