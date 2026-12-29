// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'post_bookmarks_save200_response.dart';

// **************************************************************************
// BuiltValueGenerator
// **************************************************************************

const PostBookmarksSave200ResponseCodeEnum
_$postBookmarksSave200ResponseCodeEnum_number0 =
    const PostBookmarksSave200ResponseCodeEnum._('number0');
const PostBookmarksSave200ResponseCodeEnum
_$postBookmarksSave200ResponseCodeEnum_unknownDefaultOpenApi =
    const PostBookmarksSave200ResponseCodeEnum._('unknownDefaultOpenApi');

PostBookmarksSave200ResponseCodeEnum
_$postBookmarksSave200ResponseCodeEnumValueOf(String name) {
  switch (name) {
    case 'number0':
      return _$postBookmarksSave200ResponseCodeEnum_number0;
    case 'unknownDefaultOpenApi':
      return _$postBookmarksSave200ResponseCodeEnum_unknownDefaultOpenApi;
    default:
      return _$postBookmarksSave200ResponseCodeEnum_unknownDefaultOpenApi;
  }
}

final BuiltSet<PostBookmarksSave200ResponseCodeEnum>
_$postBookmarksSave200ResponseCodeEnumValues =
    BuiltSet<PostBookmarksSave200ResponseCodeEnum>(
      const <PostBookmarksSave200ResponseCodeEnum>[
        _$postBookmarksSave200ResponseCodeEnum_number0,
        _$postBookmarksSave200ResponseCodeEnum_unknownDefaultOpenApi,
      ],
    );

Serializer<PostBookmarksSave200ResponseCodeEnum>
_$postBookmarksSave200ResponseCodeEnumSerializer =
    _$PostBookmarksSave200ResponseCodeEnumSerializer();

class _$PostBookmarksSave200ResponseCodeEnumSerializer
    implements PrimitiveSerializer<PostBookmarksSave200ResponseCodeEnum> {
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
    PostBookmarksSave200ResponseCodeEnum,
  ];
  @override
  final String wireName = 'PostBookmarksSave200ResponseCodeEnum';

  @override
  Object serialize(
    Serializers serializers,
    PostBookmarksSave200ResponseCodeEnum object, {
    FullType specifiedType = FullType.unspecified,
  }) => _toWire[object.name] ?? object.name;

  @override
  PostBookmarksSave200ResponseCodeEnum deserialize(
    Serializers serializers,
    Object serialized, {
    FullType specifiedType = FullType.unspecified,
  }) => PostBookmarksSave200ResponseCodeEnum.valueOf(
    _fromWire[serialized] ?? (serialized is String ? serialized : ''),
  );
}

class _$PostBookmarksSave200Response extends PostBookmarksSave200Response {
  @override
  final PostBookmarkStateResponseDto data;
  @override
  final ApiSuccessEnvelopeCodeEnum code;
  @override
  final String message;

  factory _$PostBookmarksSave200Response([
    void Function(PostBookmarksSave200ResponseBuilder)? updates,
  ]) => (PostBookmarksSave200ResponseBuilder()..update(updates))._build();

  _$PostBookmarksSave200Response._({
    required this.data,
    required this.code,
    required this.message,
  }) : super._();
  @override
  PostBookmarksSave200Response rebuild(
    void Function(PostBookmarksSave200ResponseBuilder) updates,
  ) => (toBuilder()..update(updates)).build();

  @override
  PostBookmarksSave200ResponseBuilder toBuilder() =>
      PostBookmarksSave200ResponseBuilder()..replace(this);

  @override
  bool operator ==(Object other) {
    if (identical(other, this)) return true;
    return other is PostBookmarksSave200Response &&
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
    return (newBuiltValueToStringHelper(r'PostBookmarksSave200Response')
          ..add('data', data)
          ..add('code', code)
          ..add('message', message))
        .toString();
  }
}

class PostBookmarksSave200ResponseBuilder
    implements
        Builder<
          PostBookmarksSave200Response,
          PostBookmarksSave200ResponseBuilder
        >,
        ApiSuccessEnvelopeBuilder {
  _$PostBookmarksSave200Response? _$v;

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

  PostBookmarksSave200ResponseBuilder() {
    PostBookmarksSave200Response._defaults(this);
  }

  PostBookmarksSave200ResponseBuilder get _$this {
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
  void replace(covariant PostBookmarksSave200Response other) {
    _$v = other as _$PostBookmarksSave200Response;
  }

  @override
  void update(void Function(PostBookmarksSave200ResponseBuilder)? updates) {
    if (updates != null) updates(this);
  }

  @override
  PostBookmarksSave200Response build() => _build();

  _$PostBookmarksSave200Response _build() {
    _$PostBookmarksSave200Response _$result;
    try {
      _$result =
          _$v ??
          _$PostBookmarksSave200Response._(
            data: data.build(),
            code: BuiltValueNullFieldError.checkNotNull(
              code,
              r'PostBookmarksSave200Response',
              'code',
            ),
            message: BuiltValueNullFieldError.checkNotNull(
              message,
              r'PostBookmarksSave200Response',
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
          r'PostBookmarksSave200Response',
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
