import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wenyousite_mobile/app/app_theme.dart';
import 'package:wenyousite_mobile/core/application/document_saver.dart';
import 'package:wenyousite_mobile/core/network/api_failure.dart';
import 'package:wenyousite_mobile/features/threads/application/thread_management_repository_ports.dart';
import 'package:wenyousite_mobile/features/threads/domain/thread_management_models.dart';
import 'package:wenyousite_mobile/features/threads/presentation/thread_export_sheet.dart';

import '../../support/deterministic_test_fonts.dart';

void main() {
  setUpAll(loadDeterministicTestFonts);
  final contract =
      jsonDecode(
            File('contracts/thread-export-v1-fixtures.json').readAsStringSync(),
          )
          as Map<String, Object?>;

  testWidgets('旧契约不显示 HTML，默认仍导出两种正文且只请求一次', (tester) async {
    final repository = _ExportRepository()..supportsHtmlExport = false;
    final saver = _DocumentSaver();
    await _pumpSheet(tester, repository, saver);
    await tester.tap(find.text('导出'));
    await tester.pumpAndSettle();
    expect(find.text('HTML'), findsNothing);
    expect(find.text('TXT'), findsOneWidget);
    expect(find.text('Markdown'), findsOneWidget);
    expect(
      tester
          .widget<ChoiceChip>(
            find.byKey(const ValueKey('thread-export-format-both')),
          )
          .selected,
      isTrue,
    );
    await tester.tap(find.byKey(const Key('thread-export-submit')));
    await tester.pumpAndSettle();
    expect(repository.requests, 1);
    expect(repository.options?.format, ThreadArchiveFormat.both);
    expect(saver.fileName, '星海.zip');
  });

  testWidgets('选择 TXT 并以默认包含内容保存 ZIP', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final repository = _ExportRepository();
    final saver = _DocumentSaver();
    await _pumpSheet(tester, repository, saver);

    await tester.tap(find.text('导出'));
    await tester.pumpAndSettle();
    expect(find.byType(FilterChip), findsNothing);
    expect(find.text('两种都要'), findsNothing);
    expect(find.byType(ChoiceChip), findsNWidgets(3));
    final selected = tester.widget<ChoiceChip>(
      find.byKey(const ValueKey('thread-export-format-html')),
    );
    expect(selected.selected, isTrue);
    expect((selected.label as Text).data, contract['clientDefault']);
    expect(find.text('TXT'), findsOneWidget);
    expect(find.text('Markdown'), findsOneWidget);
    await expectLater(
      find.byType(BottomSheet),
      matchesGoldenFile('goldens/thread_export_sheet_360.png'),
    );
    await tester.tap(find.byKey(const ValueKey('thread-export-format-text')));
    await tester.tap(find.byKey(const Key('thread-export-submit')));
    await tester.pumpAndSettle();

    expect(repository.options?.format, ThreadArchiveFormat.text);
    expect(repository.options?.includeAuthors, isTrue);
    expect(repository.options?.includeTimestamps, isTrue);
    expect(repository.options?.includeFloorNumbers, isTrue);
    expect(repository.options?.includeReplyTargets, isTrue);
    expect(repository.options?.includeSourceLinks, isFalse);
    expect(repository.options?.includeMedia, isTrue);
    expect(saver.fileName, '星海.zip');
    expect(saver.mimeType, 'application/zip');
    expect(find.text('导出帖子'), findsNothing);
  });

  testWidgets('深色窄屏两倍字号下可选格式并保存', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await _pumpSheet(
      tester,
      _ExportRepository(),
      _DocumentSaver(),
      dark: true,
      textScaler: const TextScaler.linear(2),
    );

    await tester.tap(find.text('导出'));
    await tester.pumpAndSettle();
    final submit = find.byKey(const Key('thread-export-submit'));
    await tester.ensureVisible(submit);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(submit, findsOneWidget);
    await expectLater(
      find.byType(BottomSheet),
      matchesGoldenFile('goldens/thread_export_sheet_320_dark_2x.png'),
    );
    await tester.tap(
      find.byKey(const ValueKey('thread-export-format-markdown')),
    );
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
  });

  testWidgets('导出请求失败后保留格式，只在手动重试时打开保存器', (tester) async {
    final repository = _ExportRepository()..failure = StateError('offline');
    final saver = _DocumentSaver();
    await _pumpSheet(tester, repository, saver);
    await tester.tap(find.text('导出'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('thread-export-format-markdown')),
    );
    final submit = find.byKey(const Key('thread-export-submit'));
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(repository.requests, 1);
    expect(saver.fileName, isNull);
    expect(find.byKey(const Key('thread-export-failure')), findsOneWidget);

    repository.failure = null;
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(repository.requests, 2);
    expect(repository.options?.format, ThreadArchiveFormat.markdown);
    expect(saver.fileName, '星海.zip');
    expect(find.byType(BottomSheet), findsNothing);
  });

  testWidgets('格式不再支持时提示切换格式，用户可主动改选 TXT 保存', (tester) async {
    final repository = _ExportRepository()
      ..failure = const ApiFailure(
        source: FailureSource.expected,
        reason: FailureReason.validation,
        recoveryAction: FailureRecoveryAction.none,
        diagnosticCode: unsupportedThreadArchiveFormatCode,
      );
    final saver = _DocumentSaver();
    await _pumpSheet(tester, repository, saver);
    await tester.tap(find.text('导出'));
    await tester.pumpAndSettle();
    final submit = find.byKey(const Key('thread-export-submit'));
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.text('暂不支持 HTML，请选择其他格式。'), findsOneWidget);
    expect(saver.fileName, isNull);
    repository.failure = null;
    await tester.tap(find.text('TXT'));
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(repository.options?.format, ThreadArchiveFormat.text);
    expect(saver.fileName, '星海.zip');
  });

  testWidgets('图片超限后切换格式立即提交，仍按新格式附带图片', (tester) async {
    final repository = _ExportRepository()
      ..failure = const ApiFailure(httpStatus: 413, businessCode: 41301);
    final saver = _DocumentSaver();
    await _pumpSheet(tester, repository, saver);
    await tester.tap(find.text('导出'));
    await tester.pumpAndSettle();
    final submit = find.byKey(const Key('thread-export-submit'));
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.text('不含图片重试'), findsOneWidget);
    repository.failure = null;
    await tester.tap(find.text('TXT'));
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(repository.requests, 2);
    expect(repository.options?.format, ThreadArchiveFormat.text);
    expect(repository.options?.includeMedia, isTrue);
    expect(saver.fileName, '星海.zip');
  });

  for (final item in (contract['retryCases'] as List).cast<Map>()) {
    final status = item['status'] as int;
    final code = item['code'] as int;
    final retryWithoutMedia = item['retryWithoutMedia'] as bool;
    testWidgets('默认 HTML 导出的恢复操作匹配 HTTP $status 与业务码 $code', (tester) async {
      final repository = _ExportRepository()
        ..failure = ApiFailure(httpStatus: status, businessCode: code);
      final saver = _DocumentSaver();
      await _pumpSheet(tester, repository, saver);
      await tester.tap(find.text('导出'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('thread-export-submit')));
      await tester.pumpAndSettle();
      expect(repository.requests, 1);
      expect(repository.options?.format, ThreadArchiveFormat.html);
      expect(repository.options?.includeMedia, isTrue);
      expect(saver.fileName, isNull);
      expect(
        find.text('不含图片重试'),
        retryWithoutMedia ? findsOneWidget : findsNothing,
      );
      repository.failure = null;
      await tester.tap(find.byKey(const Key('thread-export-submit')));
      await tester.pumpAndSettle();
      expect(repository.requests, 2);
      expect(repository.options?.includeMedia, !retryWithoutMedia);
      expect(repository.options?.format, ThreadArchiveFormat.html);
      expect(saver.fileName, '星海.zip');
    });
  }

  testWidgets('导出期间离开面板后，迟到的 ZIP 不打开文件保存器', (tester) async {
    final repository = _ExportRepository()..pending = Completer<void>();
    final saver = _DocumentSaver();
    await _pumpSheet(tester, repository, saver);
    await tester.tap(find.text('导出'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('thread-export-submit')));
    await tester.pump();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    repository.pending!.complete();
    await tester.pumpAndSettle();
    expect(repository.requests, 1);
    expect(find.byType(BottomSheet), findsNothing);
    expect(saver.fileName, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('取消保存及保存失败均保留所选格式，手动重试成功后关闭', (tester) async {
    final repository = _ExportRepository();
    final saver = _DocumentSaver()..saved = false;
    await _pumpSheet(tester, repository, saver);
    await tester.tap(find.text('导出'));
    await tester.pumpAndSettle();
    final format = find.byKey(const ValueKey('thread-export-format-markdown'));
    final submit = find.byKey(const Key('thread-export-submit'));
    await tester.tap(format);
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.byKey(const Key('thread-export-failure')), findsNothing);
    expect(tester.widget<ChoiceChip>(format).selected, isTrue);

    saver.failure = const DocumentSaveException('文件保存失败，请重试。');
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.text('文件保存失败，请重试。'), findsOneWidget);
    expect(tester.widget<ChoiceChip>(format).selected, isTrue);

    saver
      ..failure = null
      ..saved = true;
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(repository.options?.format, ThreadArchiveFormat.markdown);
    expect(find.byType(BottomSheet), findsNothing);
  });
}

Future<void> _pumpSheet(
  WidgetTester tester,
  ThreadManagementRepository repository,
  DocumentSaver saver, {
  bool dark = false,
  TextScaler textScaler = TextScaler.noScaling,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        threadManagementRepositoryProvider.overrideWithValue(repository),
        documentSaverProvider.overrideWithValue(saver),
      ],
      child: MaterialApp(
        theme: dark ? AppTheme.dark : AppTheme.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: textScaler),
          child: child!,
        ),
        home: Scaffold(
          body: Builder(
            builder: (context) => FilledButton(
              onPressed: () =>
                  showThreadExportSheet(context: context, threadId: 'thread-1'),
              child: const Text('导出'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

class _ExportRepository implements ThreadManagementRepository {
  @override
  bool supportsHtmlExport = true;

  ThreadArchiveOptions? options;
  int requests = 0;
  Object? failure;
  Completer<void>? pending;

  @override
  Future<ThreadArchive> exportArchive(
    String threadId,
    ThreadArchiveOptions options,
  ) async {
    this.options = options;
    requests++;
    if (failure case final error?) throw error;
    await pending?.future;
    return (
      bytes: Uint8List.fromList([0x50, 0x4b, 0x03, 0x04, 1]),
      fileName: '星海.zip',
    );
  }

  @override
  Future<ThreadManagementBootstrap> load(String threadId) =>
      throw UnsupportedError('unused');

  @override
  Future<void> remove(String threadId) => throw UnsupportedError('unused');

  @override
  Future<ThreadManagementSnapshot> update({
    required ThreadManagementSnapshot current,
    required ThreadManagementDraft draft,
  }) => throw UnsupportedError('unused');
}

class _DocumentSaver implements DocumentSaver {
  bool saved = true;
  DocumentSaveException? failure;
  String? fileName;
  String? mimeType;

  @override
  bool get isSupported => true;

  @override
  Future<bool> save({
    required Uint8List bytes,
    required String fileName,
    required String mimeType,
  }) async {
    this.fileName = fileName;
    this.mimeType = mimeType;
    if (failure case final error?) throw error;
    return saved;
  }
}
