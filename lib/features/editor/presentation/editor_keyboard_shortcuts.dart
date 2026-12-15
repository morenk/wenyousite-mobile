import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:wenyousite_mobile/core/application/editor_toolbar_layout.dart';

/// 仅包含可由正文工具栏执行的快捷键，不走 Quill 自带格式命令。
class EditorToolbarShortcut extends Intent {
  const EditorToolbarShortcut._(this.tool, [this.headingLevel]);

  final EditorTool tool;
  final int? headingLevel;

  static final bindings = Map<ShortcutActivator, Intent>.unmodifiable({
    for (final (key, alt, command) in const [
      (
        LogicalKeyboardKey.keyB,
        false,
        EditorToolbarShortcut._(EditorTool.bold),
      ),
      (
        LogicalKeyboardKey.keyI,
        false,
        EditorToolbarShortcut._(EditorTool.italic),
      ),
      (
        LogicalKeyboardKey.keyE,
        false,
        EditorToolbarShortcut._(EditorTool.inlineCode),
      ),
      (
        LogicalKeyboardKey.keyK,
        false,
        EditorToolbarShortcut._(EditorTool.link),
      ),
      (
        LogicalKeyboardKey.keyX,
        true,
        EditorToolbarShortcut._(EditorTool.strike),
      ),
      (
        LogicalKeyboardKey.digit2,
        true,
        EditorToolbarShortcut._(EditorTool.heading, 2),
      ),
      (
        LogicalKeyboardKey.digit3,
        true,
        EditorToolbarShortcut._(EditorTool.heading, 3),
      ),
    ]) ...{
      _AltGrActivator(key): const DoNothingAndStopPropagationIntent(),
      for (final meta in [false, true])
        SingleActivator(key, control: !meta, meta: meta, alt: alt): command,
    },
  });
}

class _AltGrActivator extends SingleActivator {
  const _AltGrActivator(super.trigger);

  // AltGr 有时报告为 Ctrl + 右 Alt。先交给系统输入法，避免触发格式或剪切。
  @override
  bool accepts(KeyEvent event, HardwareKeyboard state) =>
      event.logicalKey == trigger &&
      (state.logicalKeysPressed.contains(LogicalKeyboardKey.altGraph) ||
          (state.isControlPressed &&
              state.logicalKeysPressed.contains(LogicalKeyboardKey.altRight)));
}
