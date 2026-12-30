typedef SearchHistoryEntry = ({String? threadId, String query});

abstract interface class SearchHistoryStore {
  static const capacity = 32;
  static const perScope = 8;
  static const maxCodeUnits = 400;

  Future<List<SearchHistoryEntry>> read(String account);
  Future<void> write(String account, List<SearchHistoryEntry> entries);
}
