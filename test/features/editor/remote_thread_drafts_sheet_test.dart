import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wenyousite_mobile/app/app_theme.dart';
import 'package:wenyousite_mobile/features/thread_feed/thread_feed_catalog.dart';
import 'package:wenyousite_mobile/features/threads/application/remote_thread_drafts_controller.dart';
import 'package:wenyousite_mobile/features/threads/data/thread_compose_repository.dart';
import 'package:wenyousite_mobile/features/threads/domain/thread_compose_models.dart';
import 'package:wenyousite_mobile/features/threads/presentation/remote_thread_drafts_sheet.dart';

import '../../support/button_finder.dart';
import '../../support/fake_thread_category_catalog.dart';

void main() {
  testWidgets('实际云草稿抽屉关闭返回空值，不恢复或删除草稿', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 800);
    tester.view.viewInsets = const FakeViewPadding(bottom: 250);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final repository = _FakeRepository([_summary('draft-1', '待选草稿')]);
    final controller = RemoteThreadDraftsController(
      repository,
      autoStart: false,
    );
    await controller.load();
    final results = <ThreadRemoteDraftSummary?>[];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          remoteThreadDraftsControllerProvider.overrideWith(
            (ref) => controller,
          ),
          threadCategoryCatalogRepositoryProvider.overrideWithValue(
            FakeThreadCategoryCatalogRepository(),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  results.add(
                    await showRemoteThreadDraftsSheet(context: context),
                  );
                },
                child: const Text('打开草稿'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('打开草稿'));
    await tester.pumpAndSettle();
    expect(find.text('待选草稿'), findsOneWidget);
    await tester.tap(find.byTooltip('关闭云端主题草稿'));
    await tester.pumpAndSettle();
    expect(results, [null]);
    expect(repository.removedIds, isEmpty);
    expect(tester.takeException(), isNull);
  });
  testWidgets('360dp 草稿箱展示当前项并二次确认删除其他云端草稿', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repository = _FakeRepository([
      _summary('draft-current', '当前草稿'),
      _summary('draft-other', '其他设备草稿'),
    ]);
    final controller = RemoteThreadDraftsController(
      repository,
      autoStart: false,
    );
    await controller.load();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          remoteThreadDraftsControllerProvider.overrideWith(
            (ref) => controller,
          ),
          threadCategoryCatalogRepositoryProvider.overrideWithValue(
            FakeThreadCategoryCatalogRepository(),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(
            body: RemoteThreadDraftsSheet(currentDraftId: 'draft-current'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('当前草稿'), findsOneWidget);
    expect(find.textContaining('演绎'), findsNWidgets(2));
    expect(find.textContaining('DEDUCTION'), findsNothing);
    expect(find.text('正在编辑'), findsOneWidget);
    final current = find.byKey(const Key('remote-draft-open-draft-current'));
    expect(tester.getSize(current).height, greaterThanOrEqualTo(48));
    expect(
      tester.getCenter(find.textContaining('更新于').first).dy,
      closeTo(tester.getCenter(current).dy, 1),
    );
    expect(find.text('#跑团'), findsNWidgets(2));
    expect(
      tester
          .widget<IconButton>(
            findButtonControl(
              find.byKey(const Key('remote-draft-remove-draft-current')),
            ),
          )
          .onPressed,
      isNull,
    );

    final remove = find.byKey(const Key('remote-draft-remove-draft-other'));
    await tester.ensureVisible(remove);
    await tester.tap(remove);
    await tester.pumpAndSettle();
    expect(find.text('删除云端草稿？'), findsOneWidget);
    expect(find.text('“其他设备草稿”删除后无法恢复，其他设备也将无法继续编辑。'), findsOneWidget);

    await tester.tap(find.text('确认删除'));
    await tester.pumpAndSettle();

    expect(repository.removedIds, ['draft-other']);
    expect(find.text('其他设备草稿'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}

ThreadRemoteDraftSummary _summary(String id, String title) {
  return ThreadRemoteDraftSummary(
    id: id,
    title: title,
    categorySlug: 'DEDUCTION',
    visibility: ThreadComposeVisibility.private,
    tags: const ['跑团', '奇幻'],
    createdAt: DateTime.utc(2026, 8, 9),
    updatedAt: DateTime.utc(2026, 8, 10, 12, 30),
    subthreadCount: 1,
    postCount: 2,
  );
}

class _FakeRepository implements ThreadComposeRepository {
  _FakeRepository(this.drafts);

  final List<ThreadRemoteDraftSummary> drafts;
  final List<String> removedIds = [];

  @override
  Future<List<ThreadRemoteDraftSummary>> fetchDrafts() async => drafts;

  @override
  Future<void> removeDraft(String id) async => removedIds.add(id);

  @override
  Future<ThreadComposeBootstrap> fetchBootstrap() => throw UnimplementedError();

  @override
  Future<ThreadRemoteDraft> fetchDraft({
    required String id,
    required String ownerId,
  }) => throw UnimplementedError();

  @override
  Future<ThreadRemoteDraft> createDraft(ThreadCreatePayload payload) =>
      throw UnimplementedError();

  @override
  Future<ThreadRemoteDraft> saveAggregate({
    required ThreadRemoteDraft remoteDraft,
    required String title,
    required String? categorySlug,
    required ThreadComposeVisibility visibility,
    required List<String> tags,
    required String body,
    required bool publish,
  }) => throw UnimplementedError();
}
