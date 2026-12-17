// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'maintenance_notice_response_dto.dart';

// **************************************************************************
// BuiltValueGenerator
// **************************************************************************

class _$MaintenanceNoticeResponseDto extends MaintenanceNoticeResponseDto {
  @override
  final String title;
  @override
  final String content;
  @override
  final DateTime startsAt;
  @override
  final DateTime endsAt;

  factory _$MaintenanceNoticeResponseDto([
    void Function(MaintenanceNoticeResponseDtoBuilder)? updates,
  ]) => (MaintenanceNoticeResponseDtoBuilder()..update(updates))._build();

  _$MaintenanceNoticeResponseDto._({
    required this.title,
    required this.content,
    required this.startsAt,
    required this.endsAt,
  }) : super._();
  @override
  MaintenanceNoticeResponseDto rebuild(
    void Function(MaintenanceNoticeResponseDtoBuilder) updates,
  ) => (toBuilder()..update(updates)).build();

  @override
  MaintenanceNoticeResponseDtoBuilder toBuilder() =>
      MaintenanceNoticeResponseDtoBuilder()..replace(this);

  @override
  bool operator ==(Object other) {
    if (identical(other, this)) return true;
    return other is MaintenanceNoticeResponseDto &&
        title == other.title &&
        content == other.content &&
        startsAt == other.startsAt &&
        endsAt == other.endsAt;
  }

  @override
  int get hashCode {
    var _$hash = 0;
    _$hash = $jc(_$hash, title.hashCode);
    _$hash = $jc(_$hash, content.hashCode);
    _$hash = $jc(_$hash, startsAt.hashCode);
    _$hash = $jc(_$hash, endsAt.hashCode);
    _$hash = $jf(_$hash);
    return _$hash;
  }

  @override
  String toString() {
    return (newBuiltValueToStringHelper(r'MaintenanceNoticeResponseDto')
          ..add('title', title)
          ..add('content', content)
          ..add('startsAt', startsAt)
          ..add('endsAt', endsAt))
        .toString();
  }
}

class MaintenanceNoticeResponseDtoBuilder
    implements
        Builder<
          MaintenanceNoticeResponseDto,
          MaintenanceNoticeResponseDtoBuilder
        > {
  _$MaintenanceNoticeResponseDto? _$v;

  String? _title;
  String? get title => _$this._title;
  set title(String? title) => _$this._title = title;

  String? _content;
  String? get content => _$this._content;
  set content(String? content) => _$this._content = content;

  DateTime? _startsAt;
  DateTime? get startsAt => _$this._startsAt;
  set startsAt(DateTime? startsAt) => _$this._startsAt = startsAt;

  DateTime? _endsAt;
  DateTime? get endsAt => _$this._endsAt;
  set endsAt(DateTime? endsAt) => _$this._endsAt = endsAt;

  MaintenanceNoticeResponseDtoBuilder() {
    MaintenanceNoticeResponseDto._defaults(this);
  }

  MaintenanceNoticeResponseDtoBuilder get _$this {
    final $v = _$v;
    if ($v != null) {
      _title = $v.title;
      _content = $v.content;
      _startsAt = $v.startsAt;
      _endsAt = $v.endsAt;
      _$v = null;
    }
    return this;
  }

  @override
  void replace(MaintenanceNoticeResponseDto other) {
    _$v = other as _$MaintenanceNoticeResponseDto;
  }

  @override
  void update(void Function(MaintenanceNoticeResponseDtoBuilder)? updates) {
    if (updates != null) updates(this);
  }

  @override
  MaintenanceNoticeResponseDto build() => _build();

  _$MaintenanceNoticeResponseDto _build() {
    final _$result =
        _$v ??
        _$MaintenanceNoticeResponseDto._(
          title: BuiltValueNullFieldError.checkNotNull(
            title,
            r'MaintenanceNoticeResponseDto',
            'title',
          ),
          content: BuiltValueNullFieldError.checkNotNull(
            content,
            r'MaintenanceNoticeResponseDto',
            'content',
          ),
          startsAt: BuiltValueNullFieldError.checkNotNull(
            startsAt,
            r'MaintenanceNoticeResponseDto',
            'startsAt',
          ),
          endsAt: BuiltValueNullFieldError.checkNotNull(
            endsAt,
            r'MaintenanceNoticeResponseDto',
            'endsAt',
          ),
        );
    replace(_$result);
    return _$result;
  }
}

// ignore_for_file: deprecated_member_use_from_same_package,type=lint
