import 'package:flutter_quill/quill_delta.dart';
import 'package:uuid/uuid.dart';
import 'package:wenyousite_mobile/core/markdown/markdown_audio_embed.dart';
import 'package:wenyousite_mobile/core/markdown/markdown_clipboard_text.dart';
import 'package:wenyousite_mobile/core/markdown/markdown_delta_codec.dart';
import 'package:wenyousite_mobile/core/markdown/markdown_dice_contract.dart';
import 'package:wenyousite_mobile/core/markdown/markdown_link_identity.dart';

enum WenyouEditorClipboardOperation { copy, cut }

class WenyouEditorClipboardResolution {
  const WenyouEditorClipboardResolution._({
    this.delta,
    this.usePlainText = false,
  });

  const WenyouEditorClipboardResolution.noMatch() : this._();

  const WenyouEditorClipboardResolution.plainText()
    : this._(usePlainText: true);

  const WenyouEditorClipboardResolution.structured(Delta delta)
    : this._(delta: delta);

  final Delta? delta;
  final bool usePlainText;
}

class WenyouEditorClipboardStore {
  WenyouEditorClipboardStore({
    DateTime Function()? now,
    String Function()? createDiceId,
    this.maximumAge = const Duration(minutes: 10),
  }) : _now = now ?? DateTime.now,
       _createDiceId = createDiceId ?? (() => const Uuid().v4());

  final DateTime Function() _now;
  final String Function() _createDiceId;
  final Duration maximumAge;
  _EditorClipboardPayload? _payload;

  static String visibleText(
    Delta delta, {
    Map<String, String> mentionLabels = const {},
  }) => MarkdownClipboardText.projectDelta(delta, mentionLabels: mentionLabels);

  void clear() => _payload = null;

  String capture({
    required Delta delta,
    required String plainTextFallback,
    required WenyouEditorClipboardOperation operation,
    String? marker,
    Object? scope,
  }) {
    final cloned = Delta.fromJson(MarkdownAudioEmbed.expand(delta).toJson());
    final fallback = plainTextFallback
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n');
    _payload = _EditorClipboardPayload(
      delta: cloned,
      fallback: fallback,
      operation: operation,
      capturedAt: _now(),
      marker: marker,
      scope: scope,
    );
    return fallback;
  }

  WenyouEditorClipboardResolution resolve(
    String clipboardText, {
    String? marker,
    Object? scope,
  }) {
    final payload = _payload;
    if (payload == null) {
      return const WenyouEditorClipboardResolution.noMatch();
    }
    if (clipboardText != payload.fallback ||
        marker != payload.marker ||
        scope != payload.scope) {
      _payload = null;
      return const WenyouEditorClipboardResolution.noMatch();
    }
    if (_now().difference(payload.capturedAt) > maximumAge) {
      _payload = null;
      return const WenyouEditorClipboardResolution.plainText();
    }

    final transformed = payload.operation == WenyouEditorClipboardOperation.copy
        ? _copyWithNewIdentities(payload.delta)
        : Delta.fromJson(payload.delta.toJson());
    try {
      MarkdownDeltaCodec.encode(transformed, imageAlignment: true);
    } on Object {
      _payload = null;
      return const WenyouEditorClipboardResolution.plainText();
    }
    if (payload.operation == WenyouEditorClipboardOperation.cut) {
      _payload = payload.asCopy(capturedAt: _now());
    }
    return WenyouEditorClipboardResolution.structured(transformed);
  }

  Delta _copyWithNewIdentities(Delta source) {
    // 每次复制都是新的链接，同一链接里不同样式的文字共享同一边界。
    final links = <Object, Object>{};
    final json = source
        .toJson()
        .map((operation) {
          final copy = Map<String, dynamic>.from(operation);
          final insert = copy['insert'];
          if (copy['attributes'] case final Map<String, dynamic> attrs) {
            final id = attrs[markdownLinkIdentityKey];
            if (id is Object && attrs['link'] is String) {
              copy['attributes'] = {
                ...attrs,
                markdownLinkIdentityKey: links.putIfAbsent(
                  id,
                  () => copyMarkdownLinkIdentity(id),
                ),
              };
            }
          }
          if (insert is! Map) return copy;
          final insertMap = Map<String, dynamic>.from(insert);
          final rawPayload = insertMap[MarkdownDiceContract.embedType];
          if (rawPayload is! Map) return copy;
          final dicePayload = Map<String, dynamic>.from(rawPayload);
          dicePayload['nodeId'] = _createDiceId();
          insertMap[MarkdownDiceContract.embedType] = dicePayload;
          copy['insert'] = insertMap;
          return copy;
        })
        .toList(growable: false);
    return Delta.fromJson(json);
  }
}

final wenyouEditorClipboardStore = WenyouEditorClipboardStore();

class _EditorClipboardPayload {
  const _EditorClipboardPayload({
    required this.delta,
    required this.fallback,
    required this.operation,
    required this.capturedAt,
    required this.marker,
    required this.scope,
  });

  final Delta delta;
  final String fallback;
  final WenyouEditorClipboardOperation operation;
  final DateTime capturedAt;
  final String? marker;
  final Object? scope;

  _EditorClipboardPayload asCopy({required DateTime capturedAt}) =>
      _EditorClipboardPayload(
        delta: delta,
        fallback: fallback,
        operation: WenyouEditorClipboardOperation.copy,
        capturedAt: capturedAt,
        marker: marker,
        scope: scope,
      );
}
