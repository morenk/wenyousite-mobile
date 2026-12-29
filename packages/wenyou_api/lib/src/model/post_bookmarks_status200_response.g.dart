// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'post_bookmarks_status200_response.dart';

// **************************************************************************
// BuiltValueGenerator
// **************************************************************************

const PostBookmarksStatus200ResponseCodeEnum
_$postBookmarksStatus200ResponseCodeEnum_number0 =
    const PostBookmarksStatus200ResponseCodeEnum._('number0');
const PostBookmarksStatus200ResponseCodeEnum
_$postBookmarksStatus200ResponseCodeEnum_unknownDefaultOpenApi =
    const PostBookmarksStatus200ResponseCodeEnum._('unknownDefaultOpenApi');

PostBookmarksStatus200ResponseCodeEnum
_$postBookmarksStatus200ResponseCodeEnumValueOf(String name) {
  switch (name) {
    case 'number0':
      return _$postBookmarksStatus200ResponseCodeEnum_number0;
    case 'unknownDefaultOpenApi':
      return _$postBookmarksStatus200ResponseCodeEnum_unknownDefaultOpenApi;
    default:
      return _$postBookmarksStatus200ResponseCodeEnum_unknownDefaultOpenApi;
  }
}

final BuiltSet<PostBookmarksStatus200ResponseCodeEnum>
_$postBookmarksStatus200ResponseCodeEnumValues =
    BuiltSet<PostBookmarksStatus200ResponseCodeEnum>(
      const <PostBookmarksStatus200ResponseCodeEnum>[
        _$postBookmarksStatus200ResponseCodeEnum_number0,
        _$postBookmarksStatus200ResponseCodeEnum_unknownDefaultOpenApi,
      ],
    );

Serializer<PostBookmarksStatus200ResponseCodeEnum>
_$postBookmarksStatus200ResponseCodeEnumSerializer =
    _$PostBookmarksStatus200ResponseCodeEnumSerializer();

class _$PostBookmarksStatus200ResponseCodeEnumSerializer
    implements PrimitiveSerializer<PostBookmarksStatus200ResponseCodeEnum> {
  static const Map<String, Object> _toWire = const <String, Object>{
    'number0': 0,
    'unknownDefaultOpenApi': 11184809,
  };
  static const Map<Object, String> _fromWire = const <Object, String>{
    0: 'number0',
    11184809: 'unknownDefaultOpenApi',
  };

  @override
  final Iterable<Type> types = const <Type>[
    PostBookmarksStatus200ResponseCodeEnum,
  ];
  @override
  final String wireName = 'PostBookmarksStatus200ResponseCodeEnum';

  @override
  Object serialize(
    Serializers serializers,
    PostBookmarksStatus200ResponseCodeEnum object, {
    FullType specifiedType = FullType.unspecified,
  }) => _toWire[object.name] ?? object.name;

  @override
  PostBookmarksStatus200ResponseCodeEnum deserialize(
    Serializers serializers,
    Object serialized, {
    FullType specifiedType = FullType.unspecified,
  }) => PostBookmarksStatus200ResponseCodeEnum.valueOf(
    _fromWire[serialized] ?? (serialized is String ? serialized : ''),
  );
}

class _$PostBookmarksStatus200Response extends PostBookmarksStatus200Response {
  @override
  final PostBookmarkStateResponseDto data;
  @override
  final ApiSuccessEnvelopeCodeEnum code;
  @override
  final String message;

  factory _$PostBookmarksStatus200Response([
    void Function(PostBookmarksStatus200ResponseBuilder)? updates,
  ]) => (PostBookmarksStatus200ResponseBuilder()..update(updates))._build();

  _$PostBookmarksStatus200Response._({
    required this.data,
    required this.code,
    required this.message,
  }) : super._();
  @override
  PostBookmarksStatus200Response rebuild(
    void Function(PostBookmarksStatus200ResponseBuilder) updates,
  ) => (toBuilder()..update(updates)).build();

  @override
  PostBookmarksStatus200ResponseBuilder toBuilder() =>
      PostBookmarksStatus200ResponseBuilder()..replace(this);

  @override
  bool operator ==(Object other) {
    if (identical(other, this)) return true;
    return other is PostBookmarksStatus200Response &&
        data == other.data &&
        code == other.code &&
        message == other.message;
  }

  @override
  int get hashCode {
    var _$hash = 0;
    _$hash = $jc(_$hash, data.hashCode);
    _$hash = $jc(_$hash, code.hashCode);
    _$hash = $jc(_$hash, message.hashCode);
    _$hash = $jf(_$hash);
    return _$hash;
  }

  @override
  String toString() {
    return (newBuiltValueToStringHelper(r'PostBookmarksStatus200Response')
          ..add('data', data)
          ..add('code', code)
          ..add('message', message))
        .toString();
  }
}

class PostBookmarksStatus200ResponseBuilder
    implements
        Builder<
          PostBookmarksStatus200Response,
          PostBookmarksStatus200ResponseBuilder
        >,
        ApiSuccessEnvelopeBuilder {
  _$PostBookmarksStatus200Response? _$v;

  PostBookmarkStateResponseDtoBuilder? _data;
  PostBookmarkStateResponseDtoBuilder get data =>
      _$this._data ??= PostBookmarkStateResponseDtoBuilder();
  set data(covariant PostBookmarkStateResponseDtoBuilder? data) =>
      _$this._data = data;

  ApiSuccessEnvelopeCodeEnum? _code;
  ApiSuccessEnvelopeCodeEnum? get code => _$this._code;
  set code(covariant ApiSuccessEnvelopeCodeEnum? code) => _$this._code = code;

  String? _message;
  String? get message => _$this._message;
  set message(covariant String? message) => _$this._message = message;

  PostBookmarksStatus200ResponseBuilder() {
    PostBookmarksStatus200Response._defaults(this);
  }

  PostBookmarksStatus200ResponseBuilder get _$this {
    final $v = _$v;
    if ($v != null) {
      _data = $v.data.toBuilder();
      _code = $v.code;
      _message = $v.message;
      _$v = null;
    }
    return this;
  }

  @override
  void replace(covariant PostBookmarksStatus200Response other) {
    _$v = other as _$PostBookmarksStatus200Response;
  }

  @override
  void update(void Function(PostBookmarksStatus200ResponseBuilder)? updates) {
    if (updates != null) updates(this);
  }

  @override
  PostBookmarksStatus200Response build() => _build();

  _$PostBookmarksStatus200Response _build() {
    _$PostBookmarksStatus200Response _$result;
    try {
      _$result =
          _$v ??
          _$PostBookmarksStatus200Response._(
            data: data.build(),
            code: BuiltValueNullFieldError.checkNotNull(
              code,
              r'PostBookmarksStatus200Response',
              'code',
            ),
            message: BuiltValueNullFieldError.checkNotNull(
              message,
              r'PostBookmarksStatus200Response',
              'message',
            ),
          );
    } catch (_) {
      late String _$failedField;
      try {
        _$failedField = 'data';
        data.build();
      } catch (e) {
        throw BuiltValueNestedFieldError(
          r'PostBookmarksStatus200Response',
          _$failedField,
          e.toString(),
        );
      }
      rethrow;
    }
    replace(_$result);
    return _$result;
  }
}

// ignore_for_file: deprecated_member_use_from_same_package,type=lint
