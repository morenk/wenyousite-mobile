// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'admin_notification_thread_response_dto.dart';

// **************************************************************************
// BuiltValueGenerator
// **************************************************************************

class _$AdminNotificationThreadResponseDto
    extends AdminNotificationThreadResponseDto {
  @override
  final String id;
  @override
  final String? title;

  factory _$AdminNotificationThreadResponseDto([
    void Function(AdminNotificationThreadResponseDtoBuilder)? updates,
  ]) => (AdminNotificationThreadResponseDtoBuilder()..update(updates))._build();

  _$AdminNotificationThreadResponseDto._({required this.id, this.title})
    : super._();
  @override
  AdminNotificationThreadResponseDto rebuild(
    void Function(AdminNotificationThreadResponseDtoBuilder) updates,
  ) => (toBuilder()..update(updates)).build();

  @override
  AdminNotificationThreadResponseDtoBuilder toBuilder() =>
      AdminNotificationThreadResponseDtoBuilder()..replace(this);

  @override
  bool operator ==(Object other) {
    if (identical(other, this)) return true;
    return other is AdminNotificationThreadResponseDto &&
        id == other.id &&
        title == other.title;
  }

  @override
  int get hashCode {
    var _$hash = 0;
    _$hash = $jc(_$hash, id.hashCode);
    _$hash = $jc(_$hash, title.hashCode);
    _$hash = $jf(_$hash);
    return _$hash;
  }

  @override
  String toString() {
    return (newBuiltValueToStringHelper(r'AdminNotificationThreadResponseDto')
          ..add('id', id)
          ..add('title', title))
        .toString();
  }
}

class AdminNotificationThreadResponseDtoBuilder
    implements
        Builder<
          AdminNotificationThreadResponseDto,
          AdminNotificationThreadResponseDtoBuilder
        > {
  _$AdminNotificationThreadResponseDto? _$v;

  String? _id;
  String? get id => _$this._id;
  set id(String? id) => _$this._id = id;

  String? _title;
  String? get title => _$this._title;
  set title(String? title) => _$this._title = title;

  AdminNotificationThreadResponseDtoBuilder() {
    AdminNotificationThreadResponseDto._defaults(this);
  }

  AdminNotificationThreadResponseDtoBuilder get _$this {
    final $v = _$v;
    if ($v != null) {
      _id = $v.id;
      _title = $v.title;
      _$v = null;
    }
    return this;
  }

  @override
  void replace(AdminNotificationThreadResponseDto other) {
    _$v = other as _$AdminNotificationThreadResponseDto;
  }

  @override
  void update(
    void Function(AdminNotificationThreadResponseDtoBuilder)? updates,
  ) {
    if (updates != null) updates(this);
  }

  @override
  AdminNotificationThreadResponseDto build() => _build();

  _$AdminNotificationThreadResponseDto _build() {
    final _$result =
        _$v ??
        _$AdminNotificationThreadResponseDto._(
          id: BuiltValueNullFieldError.checkNotNull(
            id,
            r'AdminNotificationThreadResponseDto',
            'id',
          ),
          title: title,
        );
    replace(_$result);
    return _$result;
  }
}

// ignore_for_file: deprecated_member_use_from_same_package,type=lint
