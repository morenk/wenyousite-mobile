class NotificationFilter {
  const NotificationFilter({
    required this.id,
    required this.eventTypes,
    this.unreadOnly = false,
  });

  static const all = NotificationFilter(id: 'all', eventTypes: []);

  final String id;
  final List<String> eventTypes;
  final bool unreadOnly;

  NotificationFilter withUnreadOnly(bool value) =>
      NotificationFilter(id: id, eventTypes: eventTypes, unreadOnly: value);

  String? get wireValue => eventTypes.isEmpty ? null : eventTypes.join(',');

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is NotificationFilter &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          unreadOnly == other.unreadOnly;

  @override
  int get hashCode => Object.hash(id, unreadOnly);
}
