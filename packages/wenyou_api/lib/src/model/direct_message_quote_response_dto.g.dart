// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'direct_message_quote_response_dto.dart';

// **************************************************************************
// BuiltValueGenerator
// **************************************************************************

class _$DirectMessageQuoteResponseDto extends DirectMessageQuoteResponseDto {
  @override
  final String id;
  @override
  final String senderId;
  @override
  final String? contentPreview;
  @override
  final bool isRecalled;

  factory _$DirectMessageQuoteResponseDto([
    void Function(DirectMessageQuoteResponseDtoBuilder)? updates,
  ]) => (DirectMessageQuoteResponseDtoBuilder()..update(updates))._build();

  _$DirectMessageQuoteResponseDto._({
    required this.id,
    required this.senderId,
    this.contentPreview,
    required this.isRecalled,
  }) : super._();
  @override
  DirectMessageQuoteResponseDto rebuild(
    void Function(DirectMessageQuoteResponseDtoBuilder) updates,
  ) => (toBuilder()..update(updates)).build();

  @override
  DirectMessageQuoteResponseDtoBuilder toBuilder() =>
      DirectMessageQuoteResponseDtoBuilder()..replace(this);

  @override
  bool operator ==(Object other) {
    if (identical(other, this)) return true;
    return other is DirectMessageQuoteResponseDto &&
        id == other.id &&
        senderId == other.senderId &&
        contentPreview == other.contentPreview &&
        isRecalled == other.isRecalled;
  }

  @override
  int get hashCode {
    var _$hash = 0;
    _$hash = $jc(_$hash, id.hashCode);
    _$hash = $jc(_$hash, senderId.hashCode);
    _$hash = $jc(_$hash, contentPreview.hashCode);
    _$hash = $jc(_$hash, isRecalled.hashCode);
    _$hash = $jf(_$hash);
    return _$hash;
  }

  @override
  String toString() {
    return (newBuiltValueToStringHelper(r'DirectMessageQuoteResponseDto')
          ..add('id', id)
          ..add('senderId', senderId)
          ..add('contentPreview', contentPreview)
          ..add('isRecalled', isRecalled))
        .toString();
  }
}

class DirectMessageQuoteResponseDtoBuilder
    implements
        Builder<
          DirectMessageQuoteResponseDto,
          DirectMessageQuoteResponseDtoBuilder
        > {
  _$DirectMessageQuoteResponseDto? _$v;

  String? _id;
  String? get id => _$this._id;
  set id(String? id) => _$this._id = id;

  String? _senderId;
  String? get senderId => _$this._senderId;
  set senderId(String? senderId) => _$this._senderId = senderId;

  String? _contentPreview;
  String? get contentPreview => _$this._contentPreview;
  set contentPreview(String? contentPreview) =>
      _$this._contentPreview = contentPreview;

  bool? _isRecalled;
  bool? get isRecalled => _$this._isRecalled;
  set isRecalled(bool? isRecalled) => _$this._isRecalled = isRecalled;

  DirectMessageQuoteResponseDtoBuilder() {
    DirectMessageQuoteResponseDto._defaults(this);
  }

  DirectMessageQuoteResponseDtoBuilder get _$this {
    final $v = _$v;
    if ($v != null) {
      _id = $v.id;
      _senderId = $v.senderId;
      _contentPreview = $v.contentPreview;
      _isRecalled = $v.isRecalled;
      _$v = null;
    }
    return this;
  }

  @override
  void replace(DirectMessageQuoteResponseDto other) {
    _$v = other as _$DirectMessageQuoteResponseDto;
  }

  @override
  void update(void Function(DirectMessageQuoteResponseDtoBuilder)? updates) {
    if (updates != null) updates(this);
  }

  @override
  DirectMessageQuoteResponseDto build() => _build();

  _$DirectMessageQuoteResponseDto _build() {
    final _$result =
        _$v ??
        _$DirectMessageQuoteResponseDto._(
          id: BuiltValueNullFieldError.checkNotNull(
            id,
            r'DirectMessageQuoteResponseDto',
            'id',
          ),
          senderId: BuiltValueNullFieldError.checkNotNull(
            senderId,
            r'DirectMessageQuoteResponseDto',
            'senderId',
          ),
          contentPreview: contentPreview,
          isRecalled: BuiltValueNullFieldError.checkNotNull(
            isRecalled,
            r'DirectMessageQuoteResponseDto',
            'isRecalled',
          ),
        );
    replace(_$result);
    return _$result;
  }
}

// ignore_for_file: deprecated_member_use_from_same_package,type=lint
