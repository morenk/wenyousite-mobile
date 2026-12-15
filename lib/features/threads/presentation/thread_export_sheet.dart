import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/wenyou_text_styles.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';
import 'package:wenyousite_mobile/core/application/document_saver.dart';
import 'package:wenyousite_mobile/core/application/failure_mapping.dart';
import 'package:wenyousite_mobile/core/application/user_facing_failure.dart';
import 'package:wenyousite_mobile/core/network/api_failure.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_sheet.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_ui.dart';
import 'package:wenyousite_mobile/features/threads/application/thread_management_repository_ports.dart';

Future<bool> showThreadExportSheet({
  required BuildContext context,
  required String threadId,
}) async {
  return await showWenyouSheet<bool>(
        context: context,
        builder: (context) => ThreadExportSheet(threadId: threadId),
      ) ??
      false;
}

class ThreadExportSheet extends ConsumerStatefulWidget {
  const ThreadExportSheet({required this.threadId, super.key});

  final String threadId;

  @override
  ConsumerState<ThreadExportSheet> createState() => _ThreadExportSheetState();
}

class _ThreadExportSheetState extends ConsumerState<ThreadExportSheet> {
  late final bool _supportsHtml;
  late ThreadArchiveFormat _format;
  bool _includeMedia = true;
  bool _isExporting = false;
  ApiFailure? _failure;

  @override
  void initState() {
    super.initState();
    _supportsHtml = ref
        .read(threadManagementRepositoryProvider)
        .supportsHtmlExport;
    _format = _supportsHtml
        ? ThreadArchiveFormat.html
        : ThreadArchiveFormat.both;
  }

  bool get _imageLimit =>
      _failure?.httpStatus == 413 && _failure?.businessCode == 41301;

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    final supported = ref.watch(documentSaverProvider).isSupported;
    final offerWithoutMedia = _imageLimit && _includeMedia;
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          tokens.space16,
          0,
          tokens.space16,
          tokens.space16,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '导出帖子',
                    style: Theme.of(context).textTheme.wenyouOverlayTitle,
                  ),
                ),
                IconButton(
                  key: const Key('thread-export-close'),
                  tooltip: '关闭导出设置',
                  onPressed: _isExporting ? null : () => Navigator.pop(context),
                  icon: const WenyouIcon(WenyouIconIds.actionClose),
                ),
              ],
            ),
            SizedBox(height: tokens.space8),
            Text('正文格式', style: Theme.of(context).textTheme.wenyouCompactTitle),
            SizedBox(height: tokens.space8),
            Wrap(
              spacing: tokens.space8,
              runSpacing: tokens.space8,
              children: [
                if (_supportsHtml)
                  _formatChoice(ThreadArchiveFormat.html, 'HTML'),
                _formatChoice(ThreadArchiveFormat.text, 'TXT'),
                _formatChoice(ThreadArchiveFormat.markdown, 'Markdown'),
                if (!_supportsHtml)
                  _formatChoice(ThreadArchiveFormat.both, '两种都要'),
              ],
            ),
            if (!supported) ...[
              SizedBox(height: tokens.space12),
              const WenyouStatusBanner(
                tone: WenyouStatusTone.error,
                message: '当前设备暂不支持保存档案。',
              ),
            ],
            if (_failure case final failure?) ...[
              SizedBox(height: tokens.space12),
              WenyouStatusBanner(
                key: const Key('thread-export-failure'),
                tone: WenyouStatusTone.error,
                message: switch (failure.httpStatus) {
                  413 when _imageLimit => '帖子图片超过导出上限。',
                  413 => '帖子内容超过导出上限。',
                  429 => '导出请求过于频繁，请稍后重试。',
                  _
                      when failure.diagnosticCode ==
                          unsupportedThreadArchiveFormatCode =>
                    '暂不支持 HTML，请选择其他格式。',
                  _ => UserFacingFailure.fromApi(failure).message,
                },
                detail: wenyouFailureDetail(failure),
              ),
            ],
            SizedBox(height: tokens.space16),
            WenyouAsyncButton(
              key: const Key('thread-export-submit'),
              label: offerWithoutMedia
                  ? '不含图片重试'
                  : _failure == null
                  ? '导出并保存'
                  : '重试',
              loadingLabel: '正在导出',
              icon: WenyouIconIds.actionDownload,
              isLoading: _isExporting,
              onPressed: supported ? _export : null,
              expand: true,
            ),
          ],
        ),
      ),
    );
  }

  Widget _formatChoice(ThreadArchiveFormat value, String label) {
    return ChoiceChip(
      key: ValueKey('thread-export-format-${value.name}'),
      label: Text(label),
      selected: _format == value,
      onSelected: _isExporting
          ? null
          : (selected) {
              if (!selected || value == _format) return;
              setState(() {
                _format = value;
                _includeMedia = true;
                _failure = null;
              });
            },
    );
  }

  Future<void> _export() async {
    if (_isExporting) return;
    final includeMedia = _includeMedia && !_imageLimit;
    setState(() {
      _isExporting = true;
      _includeMedia = includeMedia;
      _failure = null;
    });
    try {
      final archive = await ref
          .read(threadManagementRepositoryProvider)
          .exportArchive(
            widget.threadId,
            ThreadArchiveOptions(format: _format, includeMedia: includeMedia),
          );
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      final saved = await ref
          .read(documentSaverProvider)
          .save(
            bytes: archive.bytes,
            fileName: archive.fileName,
            mimeType: 'application/zip',
          );
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      if (saved) {
        Navigator.pop(context, true);
      } else {
        _includeMedia = true;
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _failure = error is DocumentSaveException
            ? ApiFailure(userMessage: error.userMessage, cause: error)
            : mapApplicationFailure(error, '主题档案导出失败，请稍后重试。');
      });
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }
}
