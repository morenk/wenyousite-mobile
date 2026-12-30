// ignore_for_file: experimental_member_use
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_quill/quill_delta.dart';
import 'package:uuid/uuid.dart';
import 'package:wenyousite_mobile/core/diagnostics/failure_diagnostics.dart';
import 'package:wenyousite_mobile/core/editor/quill_document_range.dart';
import 'package:wenyousite_mobile/core/markdown/local_audio_marker.dart';
import 'package:wenyousite_mobile/core/markdown/local_image_marker.dart';
import 'package:wenyousite_mobile/core/markdown/markdown_audio_embed.dart';
import 'package:wenyousite_mobile/core/markdown/markdown_delta_codec.dart';
import 'package:wenyousite_mobile/core/markdown/markdown_delta_line_metadata.dart';
import 'package:wenyousite_mobile/core/markdown/markdown_editing_compatibility.dart';
import 'package:wenyousite_mobile/core/markdown/markdown_submission_guard.dart';
import 'package:wenyousite_mobile/core/media/media_audio.dart';
import 'package:wenyousite_mobile/core/media/media_display.dart';
import 'package:wenyousite_mobile/features/editor/presentation/audio_projected_quill_controller.dart';
import 'package:wenyousite_mobile/features/editor/presentation/editor_clipboard.dart';
import 'package:wenyousite_mobile/features/editor/presentation/editor_clipboard_gateway.dart';
import 'package:wenyousite_mobile/features/editor/presentation/editor_clipboard_paste.dart';
import 'package:wenyousite_mobile/features/editor/presentation/editor_divider_structure.dart';
import 'package:wenyousite_mobile/features/editor/presentation/editor_document_alignment.dart';
import 'package:wenyousite_mobile/features/editor/presentation/editor_keyboard_shortcuts.dart';
import 'package:wenyousite_mobile/features/editor/presentation/editor_opening_diagnostics.dart';
import 'package:wenyousite_mobile/features/editor/presentation/editor_site_clipboard.dart';
import 'package:wenyousite_mobile/features/editor/presentation/literal_text_quill_controller.dart';
import 'package:wenyousite_mobile/features/editor/presentation/rich_editor_operation_failure.dart';

export 'package:wenyousite_mobile/features/editor/presentation/rich_editor_operation_failure.dart';

enum RichEditorSelectionPlacement { preserve, start, end }

/// Owns the ephemeral Quill side of a Markdown-backed editing session.
///
/// Delta remains an in-memory presentation detail. Business controllers only
/// receive Markdown after a short idle period or an explicit [flush].
class RichEditorSession extends ChangeNotifier {
  RichEditorSession({
    required String initialMarkdown,
    Map<String, MediaDisplay> initialMediaDisplays = const {},
    Map<String, MediaAudio> initialMediaAudios = const {},
    this.mentionLabels = const {},
    required this.onMarkdownChanged,
    this.onToolbarShortcut,
    this.codecDebounce = const Duration(milliseconds: 120),
    this.maximumSerializedLength = 10000,
    this.clipboardScope,
    this.preparePastedFonts,
    this.blockAlignment = true,
    this.imageAlignment = false,
    EditorClipboardGateway? clipboardGateway,
    Future<String?> Function()? readClipboardText,
    Future<void> Function(String text)? writeClipboardText,
    WenyouEditorClipboardStore? clipboardStore,
    WenyouSiteClipboardParser? siteClipboardParser,
    RichEditorSelectionPlacement initialSelection =
        RichEditorSelectionPlacement.start,
  }) : _clipboardGateway =
           clipboardGateway ??
           createEditorClipboardGateway(readClipboardText, writeClipboardText),
       _clipboardStore = clipboardStore ?? wenyouEditorClipboardStore {
    _mediaDisplays = Map.unmodifiable(initialMediaDisplays);
    _mediaAudios = Map.unmodifiable(initialMediaAudios);
    _siteClipboardParser =
        siteClipboardParser ??
        WenyouSiteClipboardParser(imageAlignment: imageAlignment);
    final decoded = MarkdownDeltaCodec.decode(
      initialMarkdown,
      imageAlignment: imageAlignment,
    );
    _issues = decoded.issues;
    _lastMarkdown = initialMarkdown;
    _serializedLength = initialMarkdown.runes.length;
    final document = Document.fromDelta(
      MarkdownAudioEmbed.project(decoded.delta, _mediaAudios),
    );
    controller = AudioProjectedQuillController(
      audios: () => _mediaAudios,
      readComposingRange: () =>
          focusNode.context
              ?.findAncestorStateOfType<QuillRawEditorState>()
              ?.composingRange
              .value ??
          TextRange.empty,
      document: document,
      selection: _selectionFor(document, initialSelection, null),
      config: QuillControllerConfig(
        clipboardConfig: QuillClipboardConfig(
          onClipboardPaste: _pasteClipboard,
        ),
      ),
    );
    _listenToDocument(document);
    _protectUnsupportedSource(initialMarkdown, decoded);
    focusNode.addListener(_onFocusChanged);
  }

  late Map<String, MediaDisplay> _mediaDisplays;
  Map<String, MediaDisplay> get mediaDisplays => _mediaDisplays;
  late Map<String, MediaAudio> _mediaAudios;
  Map<String, MediaAudio> get mediaAudios => _mediaAudios;

  void replaceMediaAudios(Map<String, MediaAudio> values) {
    _mediaAudios = Map.unmodifiable(values);
    controller.projectAudio();
    notifyListeners();
  }

  void replaceMediaDisplays(Map<String, MediaDisplay> values) {
    _mediaDisplays = Map.unmodifiable(values);
    notifyListeners();
  }

  final Duration codecDebounce;
  Map<String, String> mentionLabels;
  final int maximumSerializedLength;
  final Object? clipboardScope;
  final Future<Delta> Function(Delta)? preparePastedFonts;
  final bool blockAlignment;
  final bool imageAlignment;
  final ValueChanged<String> onMarkdownChanged;
  final ValueChanged<EditorToolbarShortcut>? onToolbarShortcut;
  final EditorClipboardGateway _clipboardGateway;
  final WenyouEditorClipboardStore _clipboardStore;
  late final WenyouSiteClipboardParser _siteClipboardParser;

  late final AudioProjectedQuillController controller;
  final FocusNode focusNode = FocusNode();
  final ScrollController scrollController = ScrollController();
  Timer? _codecTimer;
  StreamSubscription<DocChange>? _documentChanges;
  Future<bool>? _pasteInFlight;
  bool _applyingDocument = false;
  bool _disposed = false;
  bool _dirty = false;
  bool _externallyReadOnly = false;
  String? _protectedSourceSignature;
  final _openingDiagnostics = EditorOpeningDiagnostics();
  int _documentGeneration = 0;
  int _scheduledExternalRevision = -1;
  String _lastMarkdown = '';
  String get localMarkdown => _lastMarkdown;
  String? _codecFailure;
  String? diagnosticId;
  RichEditorOperationFailure? _operationFailure;
  int _serializedLength = 0;
  List<MarkdownCodecIssue> _issues = const [];

  String? get codecFailure => _codecFailure;
  RichEditorOperationFailure? get operationFailure => _operationFailure;
  List<MarkdownCodecIssue> get issues => _issues;
  bool get hasFocus => focusNode.hasFocus;
  bool get isDirty => _dirty;
  bool get isClipboardBusy => _pasteInFlight != null;
  int get serializedLength => _serializedLength;
  bool get isOverLimit => _serializedLength > maximumSerializedLength;
  int get characterCount => serializedLength;

  bool get isSourceProtected => _protectedSourceSignature != null;
  bool get canCloseProtectedSource =>
      isSourceProtected && _protectedSourceSignature == _documentSignature();

  set readOnly(bool value) {
    _externallyReadOnly = value;
    controller.readOnly = value || isSourceProtected;
  }

  void _protectUnsupportedSource(String source, MarkdownDeltaDocument decoded) {
    final compatibility = MarkdownEditingCompatibility.assess(
      source,
      blockAlignment: blockAlignment,
      imageAlignment: imageAlignment,
      decoded: decoded,
    );
    _protectedSourceSignature = compatibility.edit
        ? null
        : _documentSignature();
    _codecFailure = compatibility.edit ? null : '这段内容暂不支持编辑，原文已保留。';
    controller.readOnly = _externallyReadOnly || isSourceProtected;
    if (!compatibility.edit) {
      diagnosticId = _openingDiagnostics.capture(source, compatibility.reason);
    }
  }

  Map<ShortcutActivator, Intent> get clipboardShortcuts => {
    ...EditorToolbarShortcut.bindings,
    const SingleActivator(LogicalKeyboardKey.keyC, control: true):
        _EditorClipboardIntent(WenyouEditorClipboardAction.copy),
    const SingleActivator(LogicalKeyboardKey.keyC, meta: true):
        _EditorClipboardIntent(WenyouEditorClipboardAction.copy),
    const SingleActivator(LogicalKeyboardKey.keyX, control: true):
        _EditorClipboardIntent(WenyouEditorClipboardAction.cut),
    const SingleActivator(LogicalKeyboardKey.keyX, meta: true):
        _EditorClipboardIntent(WenyouEditorClipboardAction.cut),
    const SingleActivator(LogicalKeyboardKey.keyV, control: true):
        _EditorClipboardIntent(WenyouEditorClipboardAction.paste),
    const SingleActivator(LogicalKeyboardKey.keyV, meta: true):
        _EditorClipboardIntent(WenyouEditorClipboardAction.paste),
    ..._blockedFormattingShortcuts(control: true),
    ..._blockedFormattingShortcuts(meta: true),
  };

  static Map<ShortcutActivator, Intent> _blockedFormattingShortcuts({
    bool control = false,
    bool meta = false,
  }) {
    const blocked = DoNothingAndStopPropagationIntent();
    return {
      for (final key in const [
        LogicalKeyboardKey.keyU,
        LogicalKeyboardKey.keyG,
        LogicalKeyboardKey.keyM,
        LogicalKeyboardKey.backquote,
        LogicalKeyboardKey.digit0,
        LogicalKeyboardKey.digit1,
        LogicalKeyboardKey.digit2,
        LogicalKeyboardKey.digit3,
        LogicalKeyboardKey.digit4,
        LogicalKeyboardKey.digit5,
        LogicalKeyboardKey.digit6,
      ])
        SingleActivator(key, control: control, meta: meta): blocked,
      for (final key in const [
        LogicalKeyboardKey.keyB,
        LogicalKeyboardKey.keyC,
        LogicalKeyboardKey.keyL,
        LogicalKeyboardKey.keyM,
        LogicalKeyboardKey.keyO,
        LogicalKeyboardKey.keyS,
        LogicalKeyboardKey.tilde,
      ])
        SingleActivator(key, control: control, meta: meta, shift: true):
            blocked,
    };
  }

  Map<Type, Action<Intent>> get clipboardActions => {
    EditorToolbarShortcut: CallbackAction<EditorToolbarShortcut>(
      onInvoke: (intent) {
        // 即使未绑定工具栏，也不能回退到 Quill 的弹框和隐藏格式。
        final context = focusNode.context;
        if (onToolbarShortcut == null ||
            controller.readOnly ||
            !focusNode.hasPrimaryFocus ||
            context == null ||
            ModalRoute.isCurrentOf(context) != true) {
          return null;
        }
        final raw = context.findAncestorStateOfType<QuillRawEditorState>();
        if (raw != null && raw.composingRange.value.isCollapsed) {
          onToolbarShortcut!(intent);
        }
        return null;
      },
    ),
    _EditorClipboardIntent: CallbackAction<Intent>(
      onInvoke: (intent) {
        final clipboardIntent = intent as _EditorClipboardIntent;
        switch (clipboardIntent.action) {
          case WenyouEditorClipboardAction.copy:
            unawaited(copySelection());
          case WenyouEditorClipboardAction.cut:
            unawaited(copySelection(cut: true));
          case WenyouEditorClipboardAction.paste:
            unawaited(controller.clipboardPaste());
        }
        return null;
      },
    ),
  };

  Widget buildContextMenu(
    BuildContext context,
    QuillRawEditorState rawEditorState,
  ) {
    final items = rawEditorState.contextMenuButtonItems
        .map((item) {
          final type = item.type;
          if (type != ContextMenuButtonType.copy &&
              type != ContextMenuButtonType.cut) {
            return item;
          }
          return ContextMenuButtonItem(
            type: type,
            onPressed: () {
              unawaited(copySelection(cut: type == ContextMenuButtonType.cut));
              rawEditorState.hideToolbar();
            },
          );
        })
        .toList(growable: false);
    return AdaptiveTextSelectionToolbar.buttonItems(
      anchors: rawEditorState.contextMenuAnchors,
      buttonItems: items,
    );
  }

  Future<bool> copySelection({bool cut = false}) async {
    if ((cut && controller.readOnly) || controller.selection.isCollapsed) {
      return false;
    }
    final selection = controller.selection;
    final start = selection.start;
    final length = selection.end - start;
    final documentSignature = _documentSignature();
    final sourceDelta = controller.document.toDelta();
    final plainText = controller.document.toPlainText();
    final copiesCompleteBlocks =
        (start == 0 || plainText[start - 1] == '\n') &&
        selection.end < plainText.length &&
        plainText[selection.end] == '\n';
    final delta = withoutLocalClipboardImages(
      sourceDelta.slice(start, selection.end + (copiesCompleteBlocks ? 1 : 0)),
    );
    final marker = const Uuid().v4();
    final fallback = _clipboardStore.capture(
      delta: delta,
      plainTextFallback: WenyouEditorClipboardStore.visibleText(
        delta,
        mentionLabels: mentionLabels,
      ),
      operation: cut
          ? WenyouEditorClipboardOperation.cut
          : WenyouEditorClipboardOperation.copy,
      marker: marker,
      scope: clipboardScope,
    );
    try {
      await _clipboardGateway.write(text: fallback, marker: marker);
    } on Object {
      _clipboardStore.clear();
      _setOperationFailure(
        RichEditorOperationFailureKind.clipboardWrite,
        cut ? '剪切失败，请重试。' : '复制失败，请重试。',
      );
      return false;
    }
    if (cut) {
      if (_disposed ||
          controller.readOnly ||
          controller.selection != selection ||
          _documentSignature() != documentSignature) {
        _setOperationFailure(
          RichEditorOperationFailureKind.documentChanged,
          '正文已发生变化，请重新剪切。',
        );
        return false;
      }
      controller.runExplicitEdit(
        () => controller.replaceText(
          start,
          length,
          '',
          TextSelection.collapsed(offset: start),
        ),
      );
    }
    await flush();
    return true;
  }

  /// Applies an authoritative Markdown revision after the current build.
  void scheduleExternalMarkdown({
    required String markdown,
    required int revision,
    Map<String, MediaDisplay>? mediaDisplays,
    Map<String, MediaAudio>? mediaAudios,
    RichEditorSelectionPlacement selection =
        RichEditorSelectionPlacement.preserve,
  }) {
    if (revision == _scheduledExternalRevision) return;
    _scheduledExternalRevision = revision;
    final binding = WidgetsBinding.instance;
    binding.addPostFrameCallback((_) {
      if (_disposed || revision != _scheduledExternalRevision) return;
      applyExternalMarkdown(
        markdown,
        selection: selection,
        mediaDisplays: mediaDisplays,
        mediaAudios: mediaAudios,
      );
    });
    binding.ensureVisualUpdate();
  }

  void applyExternalMarkdown(
    String markdown, {
    Map<String, String>? mentionLabels,
    Map<String, MediaDisplay>? mediaDisplays,
    Map<String, MediaAudio>? mediaAudios,
    RichEditorSelectionPlacement selection =
        RichEditorSelectionPlacement.preserve,
  }) {
    _codecTimer?.cancel();
    if (mentionLabels != null) {
      this.mentionLabels = Map.unmodifiable(mentionLabels);
    }
    if (mediaDisplays != null) _mediaDisplays = Map.unmodifiable(mediaDisplays);
    if (mediaAudios != null) _mediaAudios = Map.unmodifiable(mediaAudios);
    _applyingDocument = true;
    _documentGeneration += 1;
    try {
      final decoded = MarkdownDeltaCodec.decode(
        markdown,
        imageAlignment: imageAlignment,
      );
      final previousSelection = controller.selection;
      final document = Document.fromDelta(
        MarkdownAudioEmbed.project(decoded.delta, _mediaAudios),
      );
      unawaited(_documentChanges?.cancel());
      controller.document = document;
      _listenToDocument(document);
      controller.updateSelection(
        _selectionFor(document, selection, previousSelection),
        ChangeSource.local,
      );
      _issues = decoded.issues;
      _codecFailure = null;
      diagnosticId = null;
      _operationFailure = null;
      _lastMarkdown = markdown;
      _serializedLength = markdown.runes.length;
      _dirty = false;
      _protectUnsupportedSource(markdown, decoded);
    } on Object catch (error) {
      _codecFailure = '恢复正文时发生错误：$error';
    } finally {
      _applyingDocument = false;
    }
    notifyListeners();
  }

  /// Encodes the current Delta immediately and publishes Markdown upstream.
  /// Returns false when the document contains a construct that cannot be
  /// represented safely by the Markdown v3 contract.
  Future<bool> flush() async {
    _codecTimer?.cancel();
    _codecTimer = null;
    await Future<void>.microtask(() {});
    final paste = _pasteInFlight;
    if (paste != null && !await paste) return false;
    return _flushCurrentDelta(reportFailure: true);
  }

  bool _flushCurrentDelta({bool reportFailure = false}) {
    _codecTimer?.cancel();
    _codecTimer = null;
    if (isSourceProtected) return false;
    try {
      final markdown = MarkdownDeltaCodec.encode(
        controller.document.toDelta(),
        imageAlignment: imageAlignment,
      );
      // 本机占位只在编辑会话和本机草稿中流转，永不通知业务发布控制器。
      final hasLocalImages =
          containsLocalImageMarker(markdown) ||
          containsLocalAudioMarker(markdown);
      if (!hasLocalImages) MarkdownSubmissionGuard.validate(markdown);
      _serializedLength = markdown.runes.length;
      if (_serializedLength > maximumSerializedLength) {
        _setOperationFailure(
          RichEditorOperationFailureKind.contentTooLong,
          '正文过长，请删减后再保存。',
        );
        return false;
      }
      _codecFailure = null;
      if (_operationFailure?.kind ==
          RichEditorOperationFailureKind.contentTooLong) {
        _operationFailure = null;
      }
      _dirty = false;
      if (markdown != _lastMarkdown) {
        _lastMarkdown = markdown;
        if (!hasLocalImages) onMarkdownChanged(markdown);
      }
      notifyListeners();
      return true;
    } on MarkdownCodecException catch (error, stack) {
      if (reportFailure || _codecFailure == null) {
        diagnosticId = FailureDiagnostics.instance.capture(
          error,
          stackTrace: stack,
          stage: DiagnosticStage.encode,
          operation:
              DiagnosticAttempt.current?.operation ??
              DiagnosticOperation.editorEncode,
        );
      }
      _codecFailure = error.message;
      notifyListeners();
      return false;
    }
  }

  /// Inserts a standalone thematic break as one document transaction.
  ///
  /// The surrounding Markdown block separators are added by the canonical
  /// writer during flush; the Quill embed itself never shares a text line.
  void insertHorizontalRule() {
    if (controller.readOnly) return;
    final selection = controller.selection;
    final documentEnd = controller.document.length - 1;
    final start = selection.start.clamp(0, documentEnd).toInt();
    final end = selection.end.clamp(start, documentEnd).toInt();
    final plainText = controller.document.toPlainText();
    final needsLeadingNewline = start > 0 && plainText[start - 1] != '\n';
    final needsTrailingNewline =
        end >= plainText.length || plainText[end] != '\n';
    final change = Delta()..retain(start);
    if (end > start) change.delete(end - start);
    if (needsLeadingNewline) change.insert('\n');
    change.insert({
      MarkdownDeltaCodec.horizontalRuleEmbed: const {'version': 1},
    });
    if (needsTrailingNewline) {
      change.insert('\n');
    } else {
      change.retain(1, const {
        'header': null,
        'list': null,
        'blockquote': null,
        'indent': null,
      });
    }

    final cursor =
        start +
        (needsLeadingNewline ? 1 : 0) +
        1 +
        (needsTrailingNewline || end < plainText.length - 1 ? 1 : 0);
    controller.runExplicitEdit(() {
      controller.compose(change, controller.selection, ChangeSource.local);
      controller.updateSelection(
        TextSelection.collapsed(offset: cursor),
        ChangeSource.local,
      );
    });
    focusNode.requestFocus();
    _flushCurrentDelta();
  }

  void insertBlockImage({
    required String url,
    MediaDisplay? display,
    String alt = '图片',
    String? title,
  }) {
    if (controller.readOnly) return;
    if (display != null) _mediaDisplays = {..._mediaDisplays, url: display};
    final embed = Embeddable(MarkdownDeltaCodec.imageEmbed, {
      'version': 1,
      'url': url,
      'alt': alt,
      'title': title,
    });
    controller.runEditCommand(() => _replaceSelectionWithBlockEmbed(embed));
    _flushCurrentDelta();
  }

  void insertSticker({
    required TextSelection selection,
    required String assetId,
    required String url,
    MediaDisplay? display,
    String alt = '表情',
  }) {
    if (controller.readOnly) return;
    if (display != null) _mediaDisplays = {..._mediaDisplays, url: display};
    _replaceSelectionWithInlineEmbed(
      Embeddable(MarkdownDeltaCodec.stickerEmbed, {
        'version': 1,
        'assetId': assetId,
        'url': url,
        'alt': alt,
      }),
      selection: selection,
    );
    focusNode.requestFocus();
    _flushCurrentDelta();
  }

  Future<bool> _pasteClipboard() {
    // `true` means the paste was handled. Quill must never fall back to its
    // HTML/Markdown path for this editor.
    if (controller.readOnly) return Future.value(true);
    if (_pasteInFlight != null) {
      _setOperationFailure(
        RichEditorOperationFailureKind.clipboardBusy,
        '正在粘贴，请稍候。',
      );
      return Future.value(true);
    }

    late final Future<bool> tracked;
    tracked = _performPasteSafely().whenComplete(() {
      if (identical(_pasteInFlight, tracked)) {
        _pasteInFlight = null;
        if (!_disposed) notifyListeners();
      }
    });
    _pasteInFlight = tracked;
    notifyListeners();
    // Quill interprets false as permission to execute its default rich paste.
    // The operation result remains available to flush(), but the platform
    // callback is always consumed, including empty or rejected clipboard data.
    return tracked.then((_) => true);
  }

  Future<bool> _performPasteSafely() async {
    try {
      return await _performPaste();
    } on Object {
      _setOperationFailure(
        RichEditorOperationFailureKind.pasteFailed,
        '粘贴失败，请重试。',
      );
      return false;
    }
  }

  Future<bool> _performPaste() async {
    final generation = _documentGeneration;
    final documentSignature = _documentSignature();
    final selection = controller.selection;
    final start = selection.start;
    final end = selection.end;
    final selectedText = readQuillDocumentRange(
      controller.document,
      start,
      end - start,
    );
    if (selectedText == null) {
      _setOperationFailure(
        RichEditorOperationFailureKind.documentChanged,
        '正文已发生变化，请重新粘贴。',
      );
      return false;
    }
    final plainText = controller.document.toPlainText();

    EditorClipboardSnapshot snapshot;
    try {
      snapshot = await _clipboardGateway.read();
    } on Object {
      _setOperationFailure(
        RichEditorOperationFailureKind.clipboardRead,
        '无法读取剪贴板，请重试。',
      );
      return false;
    }
    if (_disposed ||
        controller.readOnly ||
        controller.selection != selection ||
        _documentSignature() != documentSignature ||
        generation != _documentGeneration) {
      if (!_disposed && generation == _documentGeneration) {
        _setOperationFailure(
          RichEditorOperationFailureKind.documentChanged,
          '正文已发生变化，请重新粘贴。',
        );
      }
      return false;
    }

    final clipboardText = WenyouEditorClipboardPastePlanner.normalizeText(
      snapshot.text,
    );
    if (clipboardText != null &&
        clipboardText.runes.length > maximumSerializedLength) {
      _setOperationFailure(
        RichEditorOperationFailureKind.contentTooLong,
        '粘贴后正文过长，请删减后重试。',
      );
      return false;
    }

    final candidateBefore = controller.document.toDelta();
    final pastePlan = WenyouEditorClipboardPastePlanner.resolve(
      clipboardText: clipboardText,
      clipboardHtml: snapshot.html,
      marker: snapshot.marker,
      scope: clipboardScope,
      store: _clipboardStore,
      siteParser: _siteClipboardParser,
      preserveDynamicForValidation: preparePastedFonts != null,
      selectedText: selectedText,
      document: candidateBefore,
      documentPlainText: plainText,
      start: start,
      end: end,
    );
    if (pastePlan == null) {
      _setOperationFailure(
        RichEditorOperationFailureKind.clipboardEmpty,
        '剪贴板中没有可粘贴的文字。',
      );
      return false;
    }
    final checkedDelta = preparePastedFonts == null
        ? pastePlan.delta
        : await preparePastedFonts!(pastePlan.delta);
    if (_disposed ||
        controller.readOnly ||
        controller.selection != selection ||
        _documentSignature() != documentSignature ||
        generation != _documentGeneration) {
      return false;
    }
    final delta = pastePlan.isPlainText
        ? controller.stylePlainTextPaste(pastePlan.delta)
        : checkedDelta;
    final replacementEnd = pastePlan.replacementEnd;

    final candidate = Document.fromDelta(candidateBefore);
    candidate.replace(start, replacementEnd - start, Delta.from(delta));
    final candidateMetadataPatch =
        MarkdownDeltaLineMetadata.sourceSeparatorPatch(
          before: candidateBefore,
          after: candidate.toDelta(),
          index: start,
          replacedLength: replacementEnd - start,
          insertedLength: MarkdownDeltaLineMetadata.documentLength(delta),
          insertedDelta: delta,
        );
    if (candidateMetadataPatch.isNotEmpty) {
      candidate.compose(candidateMetadataPatch, ChangeSource.local);
    }
    final encoded = MarkdownDeltaCodec.encode(
      normalizeEditorDividerBlocks(candidate.toDelta()),
      imageAlignment: imageAlignment,
    );
    if (encoded.runes.length > maximumSerializedLength) {
      _setOperationFailure(
        RichEditorOperationFailureKind.contentTooLong,
        '粘贴后正文过长，请删减后重试。',
      );
      return false;
    }
    if (_disposed ||
        controller.readOnly ||
        controller.selection != selection ||
        _documentSignature() != documentSignature ||
        generation != _documentGeneration) {
      return false;
    }

    controller.runExplicitEdit(
      () => controller.replaceText(
        start,
        replacementEnd - start,
        delta,
        TextSelection.collapsed(
          offset: start + MarkdownDeltaLineMetadata.documentLength(delta),
        ),
      ),
    );
    _operationFailure = null;
    // Document changes are delivered by Quill's asynchronous stream. Drain
    // them so literal input formatting is composed before serialization and
    // so a stale debounce timer cannot fire after an immediate save.
    await Future<void>.microtask(() {});
    if (_disposed || generation != _documentGeneration) return false;
    _flushCurrentDelta();
    return true;
  }

  void _replaceSelectionWithBlockEmbed(Embeddable embed) {
    var offset = _deleteSelection();
    final plainText = controller.document.toPlainText();
    if (offset > 0 && plainText[offset - 1] != '\n') {
      controller.replaceText(
        offset,
        0,
        '\n',
        TextSelection.collapsed(offset: offset + 1),
      );
      offset += 1;
    }
    controller.replaceText(
      offset,
      0,
      embed,
      TextSelection.collapsed(offset: offset + 1),
    );
    controller.replaceText(
      offset + 1,
      0,
      '\n',
      TextSelection.collapsed(offset: offset + 2),
    );
  }

  void _replaceSelectionWithInlineEmbed(
    Embeddable embed, {
    required TextSelection selection,
  }) {
    final documentEnd = controller.document.length - 1;
    final start = selection.start.clamp(0, documentEnd).toInt();
    final end = selection.end.clamp(start, documentEnd).toInt();
    controller.runExplicitEdit(
      () => controller.replaceText(
        start,
        end - start,
        embed,
        TextSelection.collapsed(offset: start + 1),
      ),
    );
  }

  int _deleteSelection() {
    final selection = controller.selection;
    final documentEnd = controller.document.length - 1;
    final start = selection.start.clamp(0, documentEnd).toInt();
    final end = selection.end.clamp(start, documentEnd).toInt();
    if (end > start) {
      controller.replaceText(
        start,
        end - start,
        '',
        TextSelection.collapsed(offset: start),
      );
    }
    return start;
  }

  void _listenToDocument(Document document) {
    _documentChanges = document.changes.listen(_onDocumentChange);
  }

  String _documentSignature() =>
      jsonEncode(controller.document.toDelta().toJson());

  void _onDocumentChange(DocChange change) {
    if (_applyingDocument || _disposed) return;
    _applyingDocument = true;
    try {
      normalizeEditorDocumentAlignment(
        controller,
        imageAlignment: imageAlignment,
      );
    } finally {
      _applyingDocument = false;
    }
    _dirty = true;
    _operationFailure = null;
    try {
      final markdown = MarkdownDeltaCodec.encode(
        controller.document.toDelta(),
        imageAlignment: imageAlignment,
      );
      _serializedLength = markdown.runes.length;
      if (markdown == _lastMarkdown) {
        _dirty = false;
        _codecTimer?.cancel();
        _codecTimer = null;
        notifyListeners();
        return;
      }
    } on MarkdownCodecException {
      // The regular flush path below reports the actionable codec failure.
    }
    _codecTimer?.cancel();
    _codecTimer = Timer(codecDebounce, () => unawaited(flush()));
    notifyListeners();
  }

  void _setOperationFailure(
    RichEditorOperationFailureKind kind,
    String message,
  ) {
    _operationFailure = RichEditorOperationFailure(kind, message);
    if (!_disposed) notifyListeners();
  }

  void _onFocusChanged() => notifyListeners();

  static TextSelection _selectionFor(
    Document document,
    RichEditorSelectionPlacement placement,
    TextSelection? previous,
  ) {
    final end = document.length - 1;
    final offset = switch (placement) {
      RichEditorSelectionPlacement.start => 0,
      RichEditorSelectionPlacement.end => end,
      RichEditorSelectionPlacement.preserve =>
        (previous?.baseOffset ?? 0).clamp(0, end).toInt(),
    };
    return TextSelection.collapsed(offset: offset);
  }

  @override
  void dispose() {
    _disposed = true;
    _documentGeneration += 1;
    _codecTimer?.cancel();
    unawaited(_documentChanges?.cancel());
    controller.dispose();
    focusNode
      ..removeListener(_onFocusChanged)
      ..dispose();
    scrollController.dispose();
    super.dispose();
  }
}

class _EditorClipboardIntent extends Intent {
  const _EditorClipboardIntent(this.action);

  final WenyouEditorClipboardAction action;
}

enum WenyouEditorClipboardAction { copy, cut, paste }
