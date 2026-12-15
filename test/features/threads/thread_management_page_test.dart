import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wenyousite_mobile/core/network/api_failure.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_settings_body.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_ui.dart';
import 'package:wenyousite_mobile/features/threads/domain/thread_management_models.dart';

import '../../support/deterministic_test_fonts.dart';
import 'thread_management_posting_policy_cases.dart';
import 'thread_management_test_support.dart';

void main() {
  setUpAll(loadDeterministicTestFonts);
  registerThreadManagementPostingPolicyCases();

  testWidgets('管理者可通过读屏名称导出帖子打开同名面板', (tester) async {
    await pumpThreadManagementTestPage(
      tester,
      ThreadManagementTestRepository(initial: threadManagementTestBootstrap()),
    );
    final entry = find.byKey(const Key('thread-management-export'));
    await tester.ensureVisible(entry);
    await tester.pumpAndSettle();
    expect(tester.getSemantics(entry).label, '导出帖子');
    await tester.tap(entry);
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(BottomSheet),
        matching: find.text('导出帖子'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('主题管理页通过统一页签进入子贴管理', (tester) async {
    await pumpThreadManagementTestPage(
      tester,
      ThreadManagementTestRepository(initial: threadManagementTestBootstrap()),
      subthreadRepository: ThreadManagementTestSubthreadRepository(),
    );
    expect(find.byType(WenyouSettingsTypography), findsOneWidget);
    final create = find.byKey(const Key('subthread-management-create'));
    expect(create, findsNothing);

    await tester.tap(
      find.byKey(
        const ValueKey(
          'thread-management-tab-ThreadManagementSection.subthreads',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('子贴管理'), findsOneWidget);
    expect(
      find.ancestor(of: create, matching: find.byType(AppBar)),
      findsOneWidget,
    );
    expect(create.hitTestable(), findsOneWidget);
  });

  testWidgets('主题标签完成编辑后关闭面板并更新表单', (tester) async {
    await pumpThreadManagementTestPage(
      tester,
      ThreadManagementTestRepository(
        initial: threadManagementTestBootstrap(tagNames: const ['原标签']),
      ),
    );

    final entry = find.byKey(const Key('thread-management-edit-tags'));
    await tester.ensureVisible(entry);
    await tester.tap(entry);
    await tester.pumpAndSettle();

    expect(find.text('编辑主题标签'), findsOneWidget);
    expect(
      find.byKey(const Key('thread-management-tag-input')),
      findsOneWidget,
    );

    await tester.enterText(
      find.byKey(const Key('thread-management-tag-input')),
      '新标签',
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    final originalChip = find.widgetWithText(InputChip, '#原标签');
    tester.widget<InputChip>(originalChip).onDeleted!();
    await tester.pump();
    await tester.tap(find.byKey(const Key('thread-management-tag-done')));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('编辑主题标签'), findsNothing);
    expect(find.text('主题标签'), findsOneWidget);
    expect(find.text('1/5'), findsNothing);
    expect(find.text('#新标签'), findsOneWidget);
    expect(find.text('#原标签'), findsNothing);
  });

  testWidgets('主题标签取消编辑后关闭面板并保留原表单', (tester) async {
    await pumpThreadManagementTestPage(
      tester,
      ThreadManagementTestRepository(
        initial: threadManagementTestBootstrap(tagNames: const ['原标签']),
      ),
    );

    final entry = find.byKey(const Key('thread-management-edit-tags'));
    await tester.ensureVisible(entry);
    await tester.tap(entry);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('thread-management-tag-input')),
      '暂存标签',
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    final originalChip = find.widgetWithText(InputChip, '#原标签');
    tester.widget<InputChip>(originalChip).onDeleted!();
    await tester.pump();
    await tester.tap(find.byKey(const Key('thread-management-tag-cancel')));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('编辑主题标签'), findsNothing);
    expect(find.text('主题标签'), findsOneWidget);
    expect(find.text('1/5'), findsNothing);
    expect(find.text('#原标签'), findsOneWidget);
    expect(find.text('#暂存标签'), findsNothing);
  });

  testWidgets('整页加载失败显示问题编号并可原地重试', (tester) async {
    final repository = ThreadManagementTestRepository(
      initial: threadManagementTestBootstrap(),
      loadFailure: const ApiFailure(
        userMessage: '主题管理信息暂时不可用',
        requestId: 'thread-management-load-request-id',
      ),
      failLoadOnce: true,
    );
    await pumpThreadManagementTestPage(tester, repository);

    expect(find.text('主题管理信息加载失败'), findsOneWidget);
    expect(
      find.textContaining('问题编号：thread-management-load-request-id'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('thread-management-save')), findsNothing);

    await tester.tap(find.byKey(const Key('thread-management-load-retry')));
    await tester.pumpAndSettle();

    expect(repository.loadCalls, 2);
    expect(find.byKey(const Key('thread-management-title')), findsOneWidget);
    expect(
      find.byKey(const Key('thread-management-autosave-status')),
      findsOneWidget,
    );
  });

  testWidgets('无管理权限时不渲染保存、邀请或删除入口', (tester) async {
    final repository = ThreadManagementTestRepository(
      initial: threadManagementTestBootstrap(canManage: false),
    );
    await pumpThreadManagementTestPage(tester, repository);

    expect(find.text('当前账号没有管理这个主题的权限。'), findsOneWidget);
    expect(find.byKey(const Key('thread-management-save')), findsNothing);
    expect(find.byKey(const Key('thread-management-title')), findsNothing);
    expect(find.byKey(const Key('thread-invite-link-copy')), findsNothing);
    expect(find.byKey(const Key('thread-management-delete')), findsNothing);
    expect(repository.lastDraft, isNull);
    expect(repository.removeCalls, 0);
  });

  testWidgets('楼主修改标题后自动保存且不显示重复标题或保存按钮', (tester) async {
    final repository = ThreadManagementTestRepository(
      initial: threadManagementTestBootstrap(),
    );
    await pumpThreadManagementTestPage(tester, repository);

    expect(find.text('主题设置'), findsOneWidget);
    expect(find.textContaining('会在一次保存中同时更新'), findsNothing);
    expect(find.byKey(const Key('thread-management-export')), findsOneWidget);
    expect(find.byKey(const Key('thread-management-delete')), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('thread-management-title')),
      '新的主题标题',
    );
    expect(
      tester
          .widget<TextFormField>(
            find.byKey(const Key('thread-management-title')),
          )
          .controller!
          .text,
      '新的主题标题',
    );
    expect(find.byKey(const Key('thread-management-save')), findsNothing);
    await tester.pump();
    expect(find.text('待保存'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1200));
    await tester.pump();

    expect(repository.lastDraft?.title, '新的主题标题');
    expect(find.text('已保存'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1500));
    expect(find.text('已保存'), findsNothing);
    expect(find.byKey(const Key('thread-management-title')), findsOneWidget);
  });

  testWidgets('发布设置通过列表面板选择并在变更后立即自动保存', (tester) async {
    final repository = ThreadManagementTestRepository(
      initial: threadManagementTestBootstrap(),
    );
    await pumpThreadManagementTestPage(tester, repository);

    final status = find.byKey(const Key('thread-management-status'));
    await tester.ensureVisible(status);
    await tester.tap(status);
    await tester.pumpAndSettle();
    expect(find.text('选择招募状态'), findsOneWidget);
    expect(find.textContaining('不会限制发言'), findsNothing);

    final closed = find.byKey(
      const ValueKey('thread-management-status-choice-closed'),
    );
    await tester.tap(closed);
    await tester.pumpAndSettle();

    expect(repository.lastDraft?.status, ThreadManagementStatus.closed);
    expect(find.text('已停招'), findsOneWidget);

    final visibility = find.byKey(const Key('thread-management-visibility'));
    await tester.ensureVisible(visibility);
    await tester.tap(visibility);
    await tester.pumpAndSettle();
    expect(find.text('选择可见范围'), findsOneWidget);
    expect(find.text('私密'), findsOneWidget);
    expect(find.text('所有人都可以查看主题'), findsNothing);
    expect(find.text('只有主题成员可以查看'), findsNothing);
    final private = find.byKey(
      const ValueKey('thread-management-visibility-choice-private'),
    );
    await tester.tap(private);
    await tester.pumpAndSettle();

    expect(
      repository.lastDraft?.visibility,
      ThreadManagementVisibility.private,
    );
    expect(find.text('私密'), findsOneWidget);
    expect(find.text('只有主题成员可以查看'), findsNothing);
  });

  testWidgets('主题分区使用整行入口和列表面板且不重复显示说明', (tester) async {
    final repository = ThreadManagementTestRepository(
      initial: threadManagementTestBootstrap(),
    );
    await pumpThreadManagementTestPage(tester, repository);

    final category = find.byKey(const Key('thread-management-category'));
    expect(category, findsOneWidget);
    expect(find.text('角色扮演'), findsOneWidget);
    expect(find.byType(ChoiceChip), findsNothing);
    expect(find.byType(InputChip), findsNothing);
    expect(find.text('添加后更容易被搜索到。'), findsNothing);

    await tester.ensureVisible(category);
    await tester.tap(category);
    await tester.pumpAndSettle();
    expect(find.text('选择主题分区'), findsOneWidget);
    expect(find.text('适合角色扮演主题'), findsNothing);
    expect(find.text('适合综合讨论主题'), findsNothing);
    final board = find.byKey(
      const Key('thread-management-category-option-BOARD'),
    );
    expect(board, findsOneWidget);
    await tester.tap(board);
    await tester.pumpAndSettle();

    expect(repository.lastDraft?.categorySlug, 'BOARD');
    expect(find.text('综合讨论'), findsOneWidget);
  });

  testWidgets('主题设置移除冗余内容并统一使用正文字体', (tester) async {
    await pumpThreadManagementTestPage(
      tester,
      ThreadManagementTestRepository(initial: threadManagementTestBootstrap()),
    );

    final titleField = tester.widget<TextField>(
      find.descendant(
        of: find.byKey(const Key('thread-management-title')),
        matching: find.byType(TextField),
      ),
    );
    expect(find.text('主题标题'), findsNothing);
    expect(titleField.decoration?.border, isA<OutlineInputBorder>());
    expect(titleField.decoration?.filled, isTrue);
    final rowTitle = DefaultTextStyle.of(
      tester.element(find.text('所在分区')),
    ).style;
    final currentValue = tester.widget<Text>(find.text('角色扮演'));
    final pageTitle = DefaultTextStyle.of(
      tester.element(find.text('管理主题')),
    ).style;

    expect(find.text('主题信息'), findsNothing);
    expect(find.text('发布与访问'), findsNothing);
    expect(find.text('主题操作'), findsNothing);
    expect(find.text('3/100'), findsNothing);
    expect(find.text('所有人都可以查看主题'), findsNothing);
    expect(find.text('永久删除主题及全部内容，无法恢复。'), findsNothing);
    expect(find.text('导出帖子'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('thread-management-settings-content')),
        matching: find.byType(Divider),
      ),
      findsWidgets,
    );
    final platformFamily = ThemeData.light().textTheme.bodyLarge!.fontFamily;
    expect(find.byType(WenyouSettingsGroup), findsNWidgets(4));
    expect(pageTitle.fontFamily, platformFamily);
    expect(titleField.style?.fontFamily, platformFamily);
    expect(titleField.style?.fontSize, 16);
    expect(rowTitle.fontFamily, platformFamily);
    expect(rowTitle.fontSize, 16);
    expect(currentValue.style?.fontFamily, platformFamily);
    expect(currentValue.style?.fontSize, 14);

    for (final key in [
      'thread-management-category',
      'thread-management-edit-tags',
      'thread-management-status',
      'thread-management-visibility',
      'thread-management-export',
      'thread-management-delete',
    ]) {
      expect(tester.getSize(find.byKey(Key(key))).height, 56);
    }

    await tester.tap(find.byKey(const Key('thread-management-status')));
    await tester.pumpAndSettle();
    final sheetTitle = tester.widget<Text>(find.text('选择招募状态'));
    expect(sheetTitle.style?.fontFamily, platformFamily);
  });

  testWidgets('停用分区不能选，重复选择当前分区不保存', (tester) async {
    final initial = threadManagementTestBootstrap();
    final repository = ThreadManagementTestRepository(
      initial: ThreadManagementBootstrap(
        thread: initial.thread,
        categories: [
          ...initial.categories,
          const ThreadManagementCategory(
            slug: 'OLD',
            name: '旧分区',
            sortOrder: 3,
            isSelectable: false,
          ),
        ],
      ),
    );
    await pumpThreadManagementTestPage(tester, repository);
    await tester.tap(find.byKey(const Key('thread-management-category')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('旧分区（已停用）'));
    await tester.pumpAndSettle();
    expect(find.text('选择主题分区'), findsOneWidget);
    expect(repository.updateCalls, 0);
    await tester.tap(
      find.byKey(const ValueKey('thread-management-category-option-RPG')),
    );
    await tester.pumpAndSettle();
    expect(find.text('选择主题分区'), findsNothing);
    expect(repository.updateCalls, 0);
  });

  testWidgets('关闭单选面板不会修改或保存设置', (tester) async {
    final repository = ThreadManagementTestRepository(
      initial: threadManagementTestBootstrap(),
    );
    await pumpThreadManagementTestPage(tester, repository);

    final status = find.byKey(const Key('thread-management-status'));
    await tester.ensureVisible(status);
    await tester.tap(status);
    await tester.pumpAndSettle();
    expect(find.text('选择招募状态'), findsOneWidget);

    await tester.tapAt(const Offset(8, 120));
    await tester.pumpAndSettle();

    expect(find.text('选择招募状态'), findsNothing);
    expect(repository.lastDraft, isNull);
    expect(find.text('招募中'), findsOneWidget);
  });

  testWidgets('管理页移除正文编辑且键盘收起后可滚动到邀请和删除', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 800);
    tester.view.viewInsets = FakeViewPadding.zero;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetViewInsets);
    final repository = ThreadManagementTestRepository(
      initial: threadManagementTestBootstrap(
        visibility: ThreadManagementVisibility.private,
      ),
    );
    await pumpThreadManagementTestPage(
      tester,
      repository,
      invitationRepository: ThreadManagementTestInvitationRepository(),
    );

    expect(find.text('主正文'), findsNothing);
    expect(
      find.byKey(const Key('thread-management-body-editor')),
      findsNothing,
    );

    final title = find.byKey(const Key('thread-management-title'));
    await tester.tap(title);
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pump();
    await tester.enterText(title, '更新后的标题');
    tester.view.viewInsets = FakeViewPadding.zero;
    tester.testTextInput.hide();
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();

    final invitation = find.byKey(const Key('thread-invite-link-copy'));
    await tester.ensureVisible(invitation);
    await tester.pumpAndSettle();
    expect(invitation, findsOneWidget);

    final delete = find.byKey(const Key('thread-management-delete'));
    await tester.ensureVisible(delete);
    await tester.pumpAndSettle();
    expect(delete, findsOneWidget);
    expect(repository.lastDraft?.title, '更新后的标题');
  });

  testWidgets('主题保存失败保留当前表单并恢复重试入口', (tester) async {
    final repository = ThreadManagementTestRepository(
      initial: threadManagementTestBootstrap(),
      updateFailure: const ApiFailure(
        userMessage: '主题保存失败',
        requestId: 'thread-management-save-request-id',
      ),
    );
    await pumpThreadManagementTestPage(tester, repository);
    await tester.enterText(
      find.byKey(const Key('thread-management-title')),
      '待重试的主题标题',
    );

    await tester.pump(const Duration(milliseconds: 1200));
    await tester.pumpAndSettle();

    expect(repository.lastDraft?.title, '待重试的主题标题');
    expect(
      tester
          .widget<TextFormField>(
            find.byKey(const Key('thread-management-title')),
          )
          .controller!
          .text,
      '待重试的主题标题',
    );
    final failure = find.byKey(const Key('thread-management-failure'));
    await tester.ensureVisible(failure);
    expect(
      find.textContaining('问题编号：thread-management-save-request-id'),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('thread-management-autosave-retry')),
      findsOneWidget,
    );
    expect(find.text('未保存'), findsOneWidget);
  });

  testWidgets('协作者可编辑常规信息但不能修改可见性或删除主题', (tester) async {
    final repository = ThreadManagementTestRepository(
      initial: threadManagementTestBootstrap(isOwner: false),
    );
    await pumpThreadManagementTestPage(tester, repository);

    final visibility = find.byKey(const Key('thread-management-visibility'));
    final visibilityTile = find.descendant(
      of: visibility,
      matching: find.byType(ListTile),
    );
    expect(tester.widget<ListTile>(visibilityTile).onTap, isNull);
    await tester.tap(visibility);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('thread-management-visibility-choice-private')),
      findsNothing,
    );
    expect(find.text('公开 · 仅楼主可改'), findsOneWidget);
    expect(find.text('仅楼主可修改可见范围。'), findsNothing);
    expect(find.byKey(const Key('thread-management-delete')), findsNothing);

    await tester.enterText(
      find.byKey(const Key('thread-management-title')),
      '协作者修改的标题',
    );
    await tester.pump(const Duration(milliseconds: 1200));
    await tester.pumpAndSettle();

    expect(repository.lastDraft?.title, '协作者修改的标题');
    expect(repository.lastDraft?.visibility, ThreadManagementVisibility.public);
  });

  testWidgets('只有已发布私密主题楼主直接复制邀请且不打开抽屉', (tester) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (_) async => null);
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );
    await pumpThreadManagementTestPage(
      tester,
      ThreadManagementTestRepository(
        initial: threadManagementTestBootstrap(
          visibility: ThreadManagementVisibility.private,
        ),
      ),
      invitationRepository: ThreadManagementTestInvitationRepository(),
    );
    final entry = find.byKey(const Key('thread-invite-link-copy'));
    expect(entry, findsOneWidget);
    expect(find.text('生成或复制邀请链接'), findsNothing);
    expect(find.byKey(const Key('thread-invite-link-copy')), findsOneWidget);

    await tester.ensureVisible(entry);
    await tester.tap(entry);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('thread-invite-link-copy')), findsOneWidget);
    expect(find.text('私密邀请'), findsNothing);
    expect(find.text('重置邀请链接'), findsNothing);
  });

  testWidgets('楼主删除经过二次确认后返回首页', (tester) async {
    final repository = ThreadManagementTestRepository(
      initial: threadManagementTestBootstrap(),
    );
    await pumpThreadManagementTestPage(tester, repository);

    await tester.ensureVisible(
      find.byKey(const Key('thread-management-delete')),
    );
    await tester.tap(find.byKey(const Key('thread-management-delete')));
    await tester.pumpAndSettle();
    expect(find.text('确认删除这个主题？'), findsOneWidget);
    expect(find.text('主题、子贴和全部内容会永久删除，且无法恢复。'), findsOneWidget);
    await tester.tap(find.byKey(const Key('thread-management-delete-confirm')));
    await tester.pumpAndSettle();

    expect(repository.removeCalls, 1);
    expect(find.text('首页占位'), findsOneWidget);
  });

  testWidgets('主题删除失败留在管理页并恢复原设置', (tester) async {
    final repository = ThreadManagementTestRepository(
      initial: threadManagementTestBootstrap(),
      removeFailure: const ApiFailure(
        userMessage: '主题删除失败',
        requestId: 'thread-management-delete-request-id',
      ),
    );
    await pumpThreadManagementTestPage(tester, repository);

    await tester.ensureVisible(
      find.byKey(const Key('thread-management-delete')),
    );
    await tester.tap(find.byKey(const Key('thread-management-delete')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('thread-management-delete-confirm')));
    await tester.pumpAndSettle();

    expect(repository.removeCalls, 1);
    expect(find.byKey(const Key('thread-management-title')), findsOneWidget);
    expect(find.text('原主题'), findsOneWidget);
    expect(
      find.textContaining('问题编号：thread-management-delete-request-id'),
      findsOneWidget,
    );
    expect(
      tester
          .widget<ListTile>(
            find.descendant(
              of: find.byKey(const Key('thread-management-delete')),
              matching: find.byType(ListTile),
            ),
          )
          .onTap,
      isNotNull,
    );
  });

  testWidgets('版本冲突保留表单并允许采用云端最新版', (tester) async {
    final repository = ThreadManagementTestRepository(
      initial: threadManagementTestBootstrap(version: 2),
      latest: threadManagementTestBootstrap(version: 3, title: '云端最新版标题'),
      conflictOnce: true,
    );
    await pumpThreadManagementTestPage(tester, repository);
    await tester.enterText(
      find.byKey(const Key('thread-management-title')),
      '本机待保存标题',
    );
    await tester.pump(const Duration(milliseconds: 1200));
    await tester.pumpAndSettle();

    expect(
      tester
          .widget<TextFormField>(
            find.byKey(const Key('thread-management-title')),
          )
          .controller!
          .text,
      '本机待保存标题',
    );
    final resolve = find.byKey(const Key('thread-management-resolve-conflict'));
    await tester.ensureVisible(resolve);
    await tester.tap(resolve);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('thread-management-use-latest')));
    await tester.pumpAndSettle();

    expect(
      tester
          .widget<TextFormField>(
            find.byKey(const Key('thread-management-title')),
          )
          .controller!
          .text,
      '云端最新版标题',
    );
    expect(
      find.byKey(const Key('thread-management-resolve-conflict')),
      findsNothing,
    );
  });

  testWidgets('自动保存失败时返回需要明确确认放弃', (tester) async {
    await pumpThreadManagementTestPage(
      tester,
      ThreadManagementTestRepository(
        initial: threadManagementTestBootstrap(),
        updateFailure: const ApiFailure(userMessage: '主题保存失败'),
      ),
    );
    await tester.enterText(
      find.byKey(const Key('thread-management-title')),
      '还没保存的标题',
    );

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('修改还没有保存'), findsOneWidget);
    await tester.tap(find.text('继续编辑'));
    await tester.pumpAndSettle();
    expect(find.text('还没保存的标题'), findsOneWidget);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const Key('thread-management-discard-confirm')),
    );
    await tester.pumpAndSettle();
    expect(find.text('主题详情占位'), findsOneWidget);
  });

  for (final width in [360.0, 400.0, 600.0]) {
    testWidgets('$width dp 主题管理页无布局溢出', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 860);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      await pumpThreadManagementTestPage(
        tester,
        ThreadManagementTestRepository(
          initial: threadManagementTestBootstrap(),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.text('主题设置'), findsOneWidget);
      expect(
        find.byKey(const Key('thread-management-autosave-status')),
        findsOneWidget,
      );
    });
  }

  testWidgets('360dp 放大字体时设置行无布局溢出', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 900);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await pumpThreadManagementTestPage(
      tester,
      ThreadManagementTestRepository(initial: threadManagementTestBootstrap()),
    );

    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('thread-management-status')), findsOneWidget);
    expect(find.byKey(const Key('thread-management-export')), findsOneWidget);
  });

  testWidgets('360dp 主题设置自动保存视觉基线', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await pumpThreadManagementTestPage(
      tester,
      ThreadManagementTestRepository(initial: threadManagementTestBootstrap()),
    );

    await expectLater(
      find.byType(Scaffold).last,
      matchesGoldenFile('goldens/thread_management_settings_360.png'),
    );
  });
}
