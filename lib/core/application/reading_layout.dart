import 'package:flutter_riverpod/flutter_riverpod.dart';

enum ReadingSpacing { compact, normal, relaxed }

enum ReadingIndicator { hidden, number, progress }

/// 只记录当前设备的排版选择，不含帖子、阅读位置、账号或临时沉浸状态。
class ReadingLayout {
  const ReadingLayout({
    this.lines = ReadingSpacing.normal,
    this.paragraphs = ReadingSpacing.compact,
    this.margin = ReadingSpacing.normal,
    this.indicator = ReadingIndicator.hidden,
  });

  final ReadingSpacing lines;
  final ReadingSpacing paragraphs;
  final ReadingSpacing margin;
  final ReadingIndicator indicator;

  ReadingLayout copyWith({
    ReadingSpacing? lines,
    ReadingSpacing? paragraphs,
    ReadingSpacing? margin,
    ReadingIndicator? indicator,
  }) => ReadingLayout(
    lines: lines ?? this.lines,
    paragraphs: paragraphs ?? this.paragraphs,
    margin: margin ?? this.margin,
    indicator: indicator ?? this.indicator,
  );
}

abstract interface class ReadingLayoutStore {
  Future<ReadingLayout> read();
  Future<void> write(ReadingLayout layout);
}

typedef ReadingLayoutState = ({ReadingLayout layout, bool loadingFailed});

Future<ReadingLayoutState> loadReadingLayout(ReadingLayoutStore store) async {
  try {
    return (layout: await store.read(), loadingFailed: false);
  } on Object {
    return (layout: const ReadingLayout(), loadingFailed: true);
  }
}

final readingLayoutStoreProvider = Provider<ReadingLayoutStore?>((ref) => null);
final initialReadingLayoutProvider = Provider<ReadingLayoutState>(
  (ref) => (layout: const ReadingLayout(), loadingFailed: false),
);

final readingLayoutProvider =
    NotifierProvider<ReadingLayoutController, ReadingLayoutState>(
      ReadingLayoutController.new,
    );

class ReadingLayoutController extends Notifier<ReadingLayoutState> {
  @override
  ReadingLayoutState build() {
    ref.onDispose(() => _disposed = true);
    return ref.read(initialReadingLayoutProvider);
  }

  bool _disposed = false;
  bool _busy = false;
  Future<bool> save(ReadingLayout layout) async {
    if (_busy) return false;
    _busy = true;
    try {
      await ref.read(readingLayoutStoreProvider)?.write(layout);
      if (!_disposed) state = (layout: layout, loadingFailed: false);
      return true;
    } on Object {
      return false;
    } finally {
      _busy = false;
    }
  }
}
