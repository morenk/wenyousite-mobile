import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:wenyousite_mobile/core/network/api_failure.dart';
import 'package:wenyousite_mobile/features/drafts/application/content_drafts_controller.dart';
import 'package:wenyousite_mobile/features/drafts/data/content_draft_repository.dart';
import 'package:wenyousite_mobile/features/drafts/domain/content_draft_models.dart';

void main() {
  for (final occupied in [false, true]) {
    final label = occupied ? '已有旧稿' : '空位';
    for (final operation in ['取消选图', '添加后移除', '键入后撤销', '确实修改']) {
      test('$label · $operation后按开启时的本机正文判断是否自动保存', () async {
        final repository = _FakeRepository(
          drafts: [if (occupied) _draft(slot: 1)],
        );
        final controller = await _autoSaveController(repository);
        const original = '本地原文';
        expect(controller.enableAutoSave(original), isTrue);

        if (operation == '键入后撤销') {
          controller.updateAutoSaveContent('改了一行');
          controller.updateAutoSaveContent(original);
        } else {
          controller.pauseForLocalAttachments(true);
          if (operation == '添加后移除') {
            controller.updateAutoSaveContent(
              '本地原文![图片](https://local.invalid/wenyou-pending/id)',
            );
            controller.updateAutoSaveContent(original);
          } else if (operation == '确实修改') {
            controller.updateAutoSaveContent('最终稿');
          }
          controller.pauseForLocalAttachments(false);
        }
        await _settleAutoSave();
        final changed = operation == '确实修改';
        expect(repository.createdContents, [if (changed && !occupied) '最终稿']);
        expect(repository.updatedContents, [if (changed && occupied) '最终稿']);
        expect(controller.state.autoSaveEnabled, isTrue);
        expect(
          controller.state.autoSaveStatus,
          changed
              ? ContentDraftAutoSaveStatus.saved
              : ContentDraftAutoSaveStatus.waiting,
        );
        expect(
          controller.draftAt(1)?.content,
          changed
              ? '最终稿'
              : occupied
              ? '旧正文'
              : null,
        );
      });
    }

    for (final undo in [false, true]) {
      test(
        '$label · 自动保存在途，${undo ? '撤销到开启时正文后串行补写' : '改回已发正文不重复保存'}',
        () async {
          final gate = Completer<void>();
          final repository = _FakeRepository(
            drafts: [if (occupied) _draft(slot: 1)],
            firstWrite: gate,
          );
          final controller = await _autoSaveController(repository);
          controller.enableAutoSave('本地原文');
          controller.updateAutoSaveContent('已发正文');
          await _settleAutoSave();
          expect(
            controller.state.autoSaveStatus,
            ContentDraftAutoSaveStatus.saving,
          );

          controller.updateAutoSaveContent('短暂修改');
          controller.updateAutoSaveContent(undo ? '本地原文' : '已发正文');
          await _settleAutoSave();
          expect(
            [...repository.createdContents, ...repository.updatedContents],
            ['已发正文'],
          );
          gate.complete();
          await _settleAutoSave();

          expect(repository.createSlots, [if (!occupied) 1]);
          expect(repository.updateVersions, [
            if (occupied) 3,
            if (undo) occupied ? 4 : 1,
          ]);
          expect(
            [...repository.createdContents, ...repository.updatedContents],
            ['已发正文', if (undo) '本地原文'],
          );
          expect(controller.draftAt(1)?.content, undo ? '本地原文' : '已发正文');
          expect(
            controller.state.autoSaveStatus,
            ContentDraftAutoSaveStatus.saved,
          );
        },
      );
    }
  }

  test('手动覆盖草稿 1 的确认结果成为新基线，撤销原文仍按新版本补写', () async {
    final repository = _FakeRepository(drafts: [_draft(slot: 1)]);
    final controller = await _autoSaveController(repository);
    controller.enableAutoSave('本地原文');
    controller.updateAutoSaveContent('手动保存');
    expect(await controller.overwrite(controller.draftAt(1)!, '手动保存'), isTrue);
    controller.pauseForLocalAttachments(true);
    controller.pauseForLocalAttachments(false);
    await _settleAutoSave();
    expect(repository.updateVersions, [3]);
    controller.updateAutoSaveContent('本地原文');
    await _settleAutoSave();
    expect(repository.updateVersions, [3, 4]);
    expect(repository.updatedContents, ['手动保存', '本地原文']);
  });

  test('手动保存至首个空位时接管槽位 1，不重复自动保存', () async {
    final repository = _FakeRepository(drafts: []);
    final controller = await _autoSaveController(repository);
    controller.enableAutoSave('本地原文');
    controller.updateAutoSaveContent('手动保存');
    expect(await controller.saveToNextSlot('手动保存'), isTrue);
    await _settleAutoSave();
    expect(repository.createdContents, ['手动保存']);
    expect(repository.updatedContents, isEmpty);
    expect(controller.state.autoSaveStatus, ContentDraftAutoSaveStatus.saved);
  });

  test('草稿 1 手动覆盖在途时有新修改，图片处理结束后按新版本保存', () async {
    final gate = Completer<void>();
    final repository = _FakeRepository(
      drafts: [_draft(slot: 1)],
      firstWrite: gate,
    );
    final controller = await _autoSaveController(repository);
    controller.enableAutoSave('本地原文');
    final save = controller.overwrite(controller.draftAt(1)!, '手动保存');
    controller.pauseForLocalAttachments(true);
    controller.updateAutoSaveContent('稍后修改');
    gate.complete();
    expect(await save, isTrue);
    await _settleAutoSave();
    expect(repository.updatedContents, ['手动保存']);
    controller.pauseForLocalAttachments(false);
    await _settleAutoSave();
    expect(repository.updateVersions, [3, 4]);
    expect(repository.updatedContents, ['手动保存', '稍后修改']);
  });

  test('写入失败后的旧刷新迟到，不覆盖已重试成功的草稿 1', () async {
    final refresh = Completer<void>();
    final repository = _FakeRepository(
      drafts: [],
      createFailureOnce: true,
      afterFailure: refresh,
    );
    final controller = await _autoSaveController(repository);
    controller.enableAutoSave('本地原文');
    controller.updateAutoSaveContent('重试正文');
    await _settleAutoSave();
    expect(controller.state.autoSaveStatus, ContentDraftAutoSaveStatus.error);

    expect(await controller.refreshForAutoSave(), isTrue);
    expect(controller.enableAutoSave('重试正文'), isTrue);
    await _settleAutoSave();
    expect(repository.createRequestIds, [_requestId, _requestId]);
    refresh.complete();
    await _settleAutoSave();
    expect(controller.draftAt(1)?.content, '重试正文');
    expect(controller.state.autoSaveStatus, ContentDraftAutoSaveStatus.saved);
  });

  test('主动关闭后重开仍从当前内容建立基线', () async {
    final repository = _FakeRepository(drafts: [_draft(slot: 1)]);
    final controller = await _autoSaveController(repository);
    controller.enableAutoSave('本地原文');
    controller.updateAutoSaveContent('未发正文');
    controller.disableAutoSave();
    controller.enableAutoSave('未发正文');
    controller.updateAutoSaveContent('短暂修改');
    controller.updateAutoSaveContent('未发正文');
    await _settleAutoSave();
    expect(repository.updatedContents, isEmpty);
    expect(controller.draftAt(1)?.content, '旧正文');
  });

  test('本机占位即使直接传入云草稿控制器也不得发送', () async {
    final repository = _FakeRepository(drafts: []);
    final controller = ContentDraftsController(repository, autoStart: false);
    addTearDown(controller.dispose);
    await controller.load();
    expect(
      await controller.createAtSlot(
        '![图片](https://local.invalid/wenyou-pending/local-id)',
        1,
      ),
      isFalse,
    );
    expect(repository.createdContents, isEmpty);
  });

  test('本机附件暂停取消排队云保存，就绪后仅同步最终正文', () async {
    final repository = _FakeRepository(drafts: []);
    final controller = ContentDraftsController(
      repository,
      autoStart: false,
      autoSaveDebounce: Duration.zero,
      requestIdFactory: () => _requestId,
    );
    addTearDown(controller.dispose);
    await controller.load();
    controller.enableAutoSave('原正文');
    controller.updateAutoSaveContent('选图前正文');
    controller.pauseForLocalAttachments(true);
    await _settleAutoSave();
    expect(repository.createdContents, isEmpty);
    controller.updateAutoSaveContent(
      '最终正文 ![图片](https://cdn.example.com/ready.png)',
    );
    await _settleAutoSave();
    expect(repository.createdContents, isEmpty);
    controller.pauseForLocalAttachments(false);
    await _settleAutoSave();
    expect(repository.createdContents, [
      '最终正文 ![图片](https://cdn.example.com/ready.png)',
    ]);
  });

  test('加载、指定空槽创建和版本更新同步本地槽位状态', () async {
    final repository = _FakeRepository(drafts: [_draft(slot: 1)]);
    final controller = ContentDraftsController(repository, autoStart: false);
    addTearDown(controller.dispose);

    await controller.load();
    expect(controller.state.usage.usedSlots, 1);

    expect(await controller.createAtSlot('第二条正文', 2), isTrue);
    expect(repository.createSlots, [2]);
    expect(controller.state.draftAt(2)?.content, '第二条正文');

    final first = controller.state.draftAt(1)!;
    expect(await controller.overwrite(first, '覆盖正文'), isTrue);
    expect(repository.updateVersions, [first.version]);
    expect(controller.state.draftAt(1)?.content, '覆盖正文');
    expect(controller.state.draftAt(1)?.version, first.version + 1);
  });

  test('开启只建立基线，正文变化后防抖创建槽位 1 并继续自动更新', () async {
    final repository = _FakeRepository(drafts: []);
    final controller = ContentDraftsController(
      repository,
      autoStart: false,
      autoSaveDebounce: Duration.zero,
      requestIdFactory: () => _requestId,
    );
    addTearDown(controller.dispose);
    await controller.load();

    expect(controller.enableAutoSave('  自动正文  '), isTrue);
    await _settleAutoSave();

    expect(repository.createSlots, isEmpty);
    expect(controller.state.autoSaveEnabled, isTrue);
    expect(controller.state.autoSaveStatus, ContentDraftAutoSaveStatus.waiting);

    controller.updateAutoSaveContent('  自动正文  ');
    await _settleAutoSave();
    expect(repository.createSlots, isEmpty);

    controller.updateAutoSaveContent('  自动正文第一版  ');
    await _settleAutoSave();

    expect(repository.createSlots, [1]);
    expect(repository.createRequestIds, [_requestId]);
    expect(repository.createdContents, ['  自动正文第一版  ']);
    expect(controller.state.autoSaveEnabled, isTrue);
    expect(controller.state.autoSaveStatus, ContentDraftAutoSaveStatus.saved);

    controller.updateAutoSaveContent('  自动正文第二版  ');
    await _settleAutoSave();

    expect(repository.updateVersions, [1]);
    expect(repository.updatedContents, ['  自动正文第二版  ']);
    expect(controller.state.draftAt(1)?.version, 2);
  });

  test('自动保存冲突后关闭开关并保留可见错误', () async {
    final repository = _FakeRepository(
      drafts: [_draft(slot: 1)],
      conflictOnce: true,
    );
    final controller = ContentDraftsController(
      repository,
      autoStart: false,
      autoSaveDebounce: Duration.zero,
    );
    addTearDown(controller.dispose);
    await controller.load();

    expect(controller.enableAutoSave('旧正文'), isTrue);
    controller.updateAutoSaveContent('本机新正文');
    await _settleAutoSave();

    expect(controller.state.autoSaveEnabled, isFalse);
    expect(controller.state.autoSaveStatus, ContentDraftAutoSaveStatus.error);
    expect(controller.state.autoSaveFailure?.userMessage, contains('其他位置'));
    expect(controller.state.draftAt(1)?.content, '旧正文');
  });

  test('重新加载发现槽位 1 已在其他位置更新时停止自动保存', () async {
    final repository = _FakeRepository(drafts: [_draft(slot: 1)]);
    final controller = ContentDraftsController(
      repository,
      autoStart: false,
      autoSaveDebounce: Duration.zero,
    );
    addTearDown(controller.dispose);
    await controller.load();

    expect(controller.enableAutoSave('旧正文'), isTrue);
    await _settleAutoSave();
    repository.replaceExternally(_draft(slot: 1, version: 4));

    await controller.load();

    expect(controller.state.autoSaveEnabled, isFalse);
    expect(controller.state.autoSaveStatus, ContentDraftAutoSaveStatus.error);
    expect(controller.state.autoSaveFailure?.userMessage, contains('其他位置'));
    expect(controller.state.draftAt(1)?.version, 4);
  });

  test('自动创建结果不明后对同一正文重试复用原请求 ID', () async {
    final repository = _FakeRepository(drafts: [], createFailureOnce: true);
    var requestIdCalls = 0;
    final controller = ContentDraftsController(
      repository,
      autoStart: false,
      autoSaveDebounce: Duration.zero,
      requestIdFactory: () =>
          requestIdCalls++ == 0 ? _requestId : _secondRequestId,
    );
    addTearDown(controller.dispose);
    await controller.load();

    expect(controller.enableAutoSave(''), isTrue);
    controller.updateAutoSaveContent('待确认正文');
    await _settleAutoSave();
    expect(controller.state.autoSaveEnabled, isFalse);

    expect(controller.enableAutoSave('待确认正文'), isTrue);
    await _settleAutoSave();

    expect(repository.createRequestIds, [_requestId, _requestId]);
    expect(requestIdCalls, 1);
    expect(controller.state.draftAt(1)?.content, '待确认正文');
    expect(controller.state.autoSaveStatus, ContentDraftAutoSaveStatus.saved);
  });

  test('手动创建结果不明后对同一操作重试复用原请求 ID', () async {
    final repository = _FakeRepository(drafts: [], createFailureOnce: true);
    var requestIdCalls = 0;
    final controller = ContentDraftsController(
      repository,
      autoStart: false,
      requestIdFactory: () =>
          requestIdCalls++ == 0 ? _requestId : _secondRequestId,
    );
    addTearDown(controller.dispose);
    await controller.load();

    expect(await controller.createAtSlot('手动正文', 2), isFalse);
    expect(await controller.createAtSlot('手动正文', 2), isTrue);

    expect(repository.createRequestIds, [_requestId, _requestId]);
    expect(requestIdCalls, 1);
    expect(controller.state.draftAt(2)?.content, '手动正文');
  });

  test('五槽已满时阻止自动保存且不发送创建请求', () async {
    final repository = _FakeRepository(
      drafts: [for (var slot = 1; slot <= 5; slot++) _draft(slot: slot)],
    );
    final controller = ContentDraftsController(repository, autoStart: false);
    addTearDown(controller.dispose);
    await controller.load();

    expect(await controller.saveToNextSlot('不会发送'), isFalse);
    expect(repository.createSlots, isEmpty);
    expect(controller.state.actionFailure?.userMessage, contains('五个草稿位'));
  });

  test('正文草稿的新建路径覆盖 0、20、21 个骰子边界', () async {
    final repository = _FakeRepository(drafts: []);
    final controller = ContentDraftsController(repository, autoStart: false);
    addTearDown(controller.dispose);
    await controller.load();

    expect(await controller.saveToNextSlot(''), isFalse);
    expect(controller.state.actionFailure?.userMessage, '当前正文为空，先写一点内容再保存。');
    expect(repository.createSlots, isEmpty);

    expect(await controller.saveToNextSlot(_diceMarkdown(20)), isTrue);
    expect(repository.createdContents.single, _diceMarkdown(20));

    expect(await controller.saveToNextSlot(_diceMarkdown(21)), isFalse);
    expect(
      controller.state.actionFailure?.userMessage,
      '当前正文最多可插入 20 个骰子，请删除一个后再保存。',
    );
    expect(repository.createSlots, hasLength(1));
  });

  test('草稿覆盖路径允许纯骰子和 20 个边界，第 21 个不请求仓储', () async {
    final repository = _FakeRepository(drafts: [_draft(slot: 1)]);
    final controller = ContentDraftsController(repository, autoStart: false);
    addTearDown(controller.dispose);
    await controller.load();

    var current = controller.state.draftAt(1)!;
    expect(await controller.overwrite(current, _diceMarkdown(1)), isTrue);
    expect(repository.updatedContents.single, _diceMarkdown(1));

    current = controller.state.draftAt(1)!;
    expect(await controller.overwrite(current, _diceMarkdown(20)), isTrue);
    expect(repository.updatedContents.last, _diceMarkdown(20));

    current = controller.state.draftAt(1)!;
    expect(await controller.overwrite(current, _diceMarkdown(21)), isFalse);
    expect(
      controller.state.actionFailure?.userMessage,
      '当前正文最多可插入 20 个骰子，请删除一个后再保存。',
    );
    expect(repository.updateVersions, hasLength(2));
  });

  test('两份独立草稿可各自保存 20 个骰子，不跨槽位聚合', () async {
    final repository = _FakeRepository(drafts: []);
    final controller = ContentDraftsController(repository, autoStart: false);
    addTearDown(controller.dispose);
    await controller.load();

    expect(
      await controller.createAtSlot(_diceMarkdown(20, namespace: 0), 1),
      isTrue,
    );
    expect(
      await controller.createAtSlot(_diceMarkdown(20, namespace: 1), 2),
      isTrue,
    );
    expect(repository.createSlots, [1, 2]);
    expect(repository.createdContents, hasLength(2));
  });

  test('代码、行内代码、转义和非法协议中的伪骰子不占用草稿上限', () async {
    final repository = _FakeRepository(drafts: []);
    final controller = ContentDraftsController(repository, autoStart: false);
    addTearDown(controller.dispose);
    await controller.load();
    final content =
        '${_ignoredDiceMarkdown()}\n${_diceMarkdown(20, namespace: 5)}';

    expect(await controller.saveToNextSlot(content), isTrue);
    expect(repository.createdContents.single, content);
  });

  test('版本冲突读取最新版并保留待覆盖正文，用户确认后才重试', () async {
    final repository = _FakeRepository(
      drafts: [_draft(slot: 1)],
      conflictOnce: true,
    );
    final controller = ContentDraftsController(repository, autoStart: false);
    addTearDown(controller.dispose);
    await controller.load();

    expect(
      await controller.overwrite(controller.state.drafts.single, '本机待保存正文'),
      isFalse,
    );
    expect(controller.state.conflict?.pendingContent, '本机待保存正文');
    expect(controller.state.conflict?.latest.version, 9);
    expect(repository.updateVersions, [3]);

    expect(await controller.retryConflict(), isTrue);
    expect(repository.updateVersions, [3, 9]);
    expect(controller.state.drafts.single.content, '本机待保存正文');
  });

  test('恢复前读取单条最新版，删除后仅移除目标槽位', () async {
    final repository = _FakeRepository(
      drafts: [_draft(slot: 1), _draft(slot: 3)],
    );
    final controller = ContentDraftsController(repository, autoStart: false);
    addTearDown(controller.dispose);
    await controller.load();

    final fresh = await controller.fetchFreshForRestore('draft-1');
    expect(fresh?.content, '云端最新版');

    expect(await controller.remove(controller.state.draftAt(3)!), isTrue);
    expect(repository.removedIds, ['draft-3']);
    expect(repository.removeVersions, [3]);
    expect(controller.state.drafts.map((draft) => draft.slot), [1]);
  });
}

Future<ContentDraftsController> _autoSaveController(
  _FakeRepository repository,
) async {
  final controller = ContentDraftsController(
    repository,
    autoStart: false,
    autoSaveDebounce: Duration.zero,
    requestIdFactory: () => _requestId,
  );
  addTearDown(controller.dispose);
  await controller.load();
  return controller;
}

Future<void> _settleAutoSave() async {
  await Future<void>.delayed(Duration.zero);
  await Future<void>.delayed(Duration.zero);
  await Future<void>.delayed(Duration.zero);
}

const _requestId = '11111111-1111-4111-8111-111111111111';
const _secondRequestId = '22222222-2222-4222-8222-222222222222';

String _diceMarkdown(int count, {int namespace = 0}) =>
    List.generate(count, (index) {
      final suffix = (namespace * 100 + index).toString().padLeft(12, '0');
      return '[[dice:v1:00000000-0000-4000-8000-$suffix:1d6]]';
    }).join(' ');

String _ignoredDiceMarkdown() {
  return [
    '草稿文字',
    '~~~text',
    _diceMarkdown(21),
    '~~~',
    '`${_diceMarkdown(1)}`',
    r'\[[dice:v1:00000000-0000-4000-8000-000000000099:1d6]]',
    '[[dice:v1:not-a-uuid:1d6]]',
    '[[dice:v1:00000000-0000-4000-8000-000000000098:101d6]]',
  ].join('\n');
}

class _FakeRepository implements ContentDraftRepository {
  _FakeRepository({
    required List<ContentDraft> drafts,
    this.conflictOnce = false,
    this.createFailureOnce = false,
    this.firstWrite,
    this.afterFailure,
  }) : _drafts = [...drafts];

  final List<ContentDraft> _drafts;
  final bool conflictOnce;
  final bool createFailureOnce;
  final Completer<void>? firstWrite;
  final Completer<void>? afterFailure;
  bool _didDelayRefresh = false;
  final List<int?> createSlots = [];
  final List<String> createdContents = [];
  final List<String> createRequestIds = [];
  final List<int> updateVersions = [];
  final List<String> updatedContents = [];
  final List<String> removedIds = [];
  final List<int> removeVersions = [];
  var _didConflict = false;
  var _didFailCreate = false;

  @override
  Future<ContentDraft> create(
    String content, {
    int? slot,
    required String clientRequestId,
  }) async {
    createSlots.add(slot);
    createdContents.add(content);
    createRequestIds.add(clientRequestId);
    if (createdContents.length == 1 && firstWrite != null) {
      await firstWrite!.future;
    }
    if (createFailureOnce && !_didFailCreate) {
      _didFailCreate = true;
      throw const ApiFailure(userMessage: '保存结果暂时无法确认');
    }
    final selected =
        slot ??
        [1, 2, 3, 4, 5].firstWhere(
          (candidate) => !_drafts.any((draft) => draft.slot == candidate),
        );
    final draft = _draft(slot: selected, content: content, version: 1);
    _drafts.add(draft);
    return draft;
  }

  @override
  Future<ContentDraftCollection> fetchCollection() async {
    final snapshot = ContentDraftCollection(
      drafts: [..._drafts],
      usage: ContentDraftSlotUsage(
        usedSlots: _drafts.length,
        maxSlots: 5,
        occupiedSlots: _drafts.map((draft) => draft.slot).toSet(),
      ),
    );
    if (_didFailCreate && !_didDelayRefresh && afterFailure != null) {
      _didDelayRefresh = true;
      await afterFailure!.future;
    }
    return snapshot;
  }

  @override
  Future<ContentDraft> fetchById(String id) async {
    final current = _drafts.singleWhere((draft) => draft.id == id);
    final fresh = ContentDraft(
      id: current.id,
      userId: current.userId,
      slot: current.slot,
      content: '云端最新版',
      version: conflictOnce ? 9 : current.version,
      createdAt: current.createdAt,
      updatedAt: current.updatedAt.add(const Duration(minutes: 1)),
    );
    _replace(fresh);
    return fresh;
  }

  @override
  Future<void> remove(String id, {required int version}) async {
    removedIds.add(id);
    removeVersions.add(version);
    _drafts.removeWhere((draft) => draft.id == id);
  }

  @override
  Future<ContentDraft> update({
    required String id,
    required String content,
    required int version,
  }) async {
    updateVersions.add(version);
    updatedContents.add(content);
    if (updatedContents.length == 1 && firstWrite != null) {
      await firstWrite!.future;
    }
    if (conflictOnce && !_didConflict) {
      _didConflict = true;
      throw const ApiFailure(
        userMessage: '草稿已在其他位置修改，请刷新后重试',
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
    _replace(saved);
    return saved;
  }

  void _replace(ContentDraft draft) {
    _drafts
      ..removeWhere((item) => item.id == draft.id)
      ..add(draft);
  }

  void replaceExternally(ContentDraft draft) => _replace(draft);
}

ContentDraft _draft({
  required int slot,
  String content = '旧正文',
  int version = 3,
}) {
  return ContentDraft(
    id: 'draft-$slot',
    userId: 'user-one',
    slot: slot,
    content: content,
    version: version,
    createdAt: DateTime.utc(2026, 8, 9),
    updatedAt: DateTime.utc(2026, 8, 10),
  );
}
