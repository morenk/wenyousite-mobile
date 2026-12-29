// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'post_bookmarks_find_all200_response.dart';

// **************************************************************************
// BuiltValueGenerator
// **************************************************************************

const PostBookmarksFindAll200ResponseCodeEnum
_$postBookmarksFindAll200ResponseCodeEnum_number0 =
    const PostBookmarksFindAll200ResponseCodeEnum._('number0');
const PostBookmarksFindAll200ResponseCodeEnum
_$postBookmarksFindAll200ResponseCodeEnum_unknownDefaultOpenApi =
    const PostBookmarksFindAll200ResponseCodeEnum._('unknownDefaultOpenApi');

PostBookmarksFindAll200ResponseCodeEnum
_$postBookmarksFindAll200ResponseCodeEnumValueOf(String name) {
  switch (name) {
    case 'number0':
      return _$postBookmarksFindAll200ResponseCodeEnum_number0;
    case 'unknownDefaultOpenApi':
      return _$postBookmarksFindAll200ResponseCodeEnum_unknownDefaultOpenApi;
    default:
      return _$postBookmarksFindAll200ResponseCodeEnum_unknownDefaultOpenApi;
  }
}

final BuiltSet<PostBookmarksFindAll200ResponseCodeEnum>
_$postBookmarksFindAll200ResponseCodeEnumValues =
    BuiltSet<PostBookmarksFindAll200ResponseCodeEnum>(
      const <PostBookmarksFindAll200ResponseCodeEnum>[
        _$postBookmarksFindAll200ResponseCodeEnum_number0,
        _$postBookmarksFindAll200ResponseCodeEnum_unknownDefaultOpenApi,
      ],
    );

Serializer<PostBookmarksFindAll200ResponseCodeEnum>
_$postBookmarksFindAll200ResponseCodeEnumSerializer =
    _$PostBookmarksFindAll200ResponseCodeEnumSerializer();

class _$PostBookmarksFindAll200ResponseCodeEnumSerializer
    implements PrimitiveSerializer<PostBookmarksFindAll200ResponseCodeEnum> {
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
    PostBookmarksFindAll200ResponseCodeEnum,
  ];
  @override
  final String wireName = 'PostBookmarksFindAll200ResponseCodeEnum';

  @override
  Object serialize(
    Serializers serializers,
    PostBookmarksFindAll200ResponseCodeEnum object, {
    FullType specifiedType = FullType.unspecified,
  }) => _toWire[object.name] ?? object.name;

  @override
  PostBookmarksFindAll200ResponseCodeEnum deserialize(
    Serializers serializers,
    Object serialized, {
    FullType specifiedType = FullType.unspecified,
  }) => PostBookmarksFindAll200ResponseCodeEnum.valueOf(
    _fromWire[serialized] ?? (serialized is String ? serialized : ''),
  );
}

class _$PostBookmarksFindAll200Response
    extends PostBookmarksFindAll200Response {
  @override
  final BuiltList<PostBookmarkResponseDto> data;
  @override
  final ApiPaginationMeta meta;
  @override
  final ApiSuccessEnvelopeCodeEnum code;
  @override
  final String message;

  factory _$PostBookmarksFindAll200Response([
    void Function(PostBookmarksFindAll200ResponseBuilder)? updates,
  ]) => (PostBookmarksFindAll200ResponseBuilder()..update(updates))._build();

  _$PostBookmarksFindAll200Response._({
    required this.data,
    required this.meta,
    required this.code,
    required this.message,
  }) : super._();
  @override
  PostBookmarksFindAll200Response rebuild(
    void Function(PostBookmarksFindAll200ResponseBuilder) updates,
  ) => (toBuilder()..update(updates)).build();

  @override
  PostBookmarksFindAll200ResponseBuilder toBuilder() =>
      PostBookmarksFindAll200ResponseBuilder()..replace(this);

  @override
  bool operator ==(Object other) {
    if (identical(other, this)) return true;
    return other is PostBookmarksFindAll200Response &&
        data == other.data &&
        meta == other.meta &&
        code == other.code &&
        message == other.message;
  }

  @override
  int get hashCode {
    var _$hash = 0;
    _$hash = $jc(_$hash, data.hashCode);
    _$hash = $jc(_$hash, meta.hashCode);
    _$hash = $jc(_$hash, code.hashCode);
    _$hash = $jc(_$hash, message.hashCode);
    _$hash = $jf(_$hash);
    return _$hash;
  }

  @override
  String toString() {
    return (newBuiltValueToStringHelper(r'PostBookmarksFindAll200Response')
          ..add('data', data)
          ..add('meta', meta)
          ..add('code', code)
          ..add('message', message))
        .toString();
  }
}

class PostBookmarksFindAll200ResponseBuilder
    implements
        Builder<
          PostBookmarksFindAll200Response,
          PostBookmarksFindAll200ResponseBuilder
        >,
        ApiPaginatedSuccessEnvelopeBuilder {
  _$PostBookmarksFindAll200Response? _$v;

  ListBuilder<PostBookmarkResponseDto>? _data;
  ListBuilder<PostBookmarkResponseDto> get data =>
      _$this._data ??= ListBuilder<PostBookmarkResponseDto>();
  set data(covariant ListBuilder<PostBookmarkResponseDto>? data) =>
      _$this._data = data;

  ApiPaginationMetaBuilder? _meta;
  ApiPaginationMetaBuilder get meta =>
      _$this._meta ??= ApiPaginationMetaBuilder();
  set meta(covariant ApiPaginationMetaBuilder? meta) => _$this._meta = meta;

  ApiSuccessEnvelopeCodeEnum? _code;
  ApiSuccessEnvelopeCodeEnum? get code => _$this._code;
  set code(covariant ApiSuccessEnvelopeCodeEnum? code) => _$this._code = code;

  String? _message;
  String? get message => _$this._message;
  set message(covariant String? message) => _$this._message = message;

  PostBookmarksFindAll200ResponseBuilder() {
    PostBookmarksFindAll200Response._defaults(this);
  }

  PostBookmarksFindAll200ResponseBuilder get _$this {
    final $v = _$v;
    if ($v != null) {
      _data = $v.data.toBuilder();
      _meta = $v.meta.toBuilder();
      _code = $v.code;
      _message = $v.message;
      _$v = null;
    }
    return this;
  }

  @override
  void replace(covariant PostBookmarksFindAll200Response other) {
    _$v = other as _$PostBookmarksFindAll200Response;
  }

  @override
  void update(void Function(PostBookmarksFindAll200ResponseBuilder)? updates) {
    if (updates != null) updates(this);
  }

  @override
  PostBookmarksFindAll200Response build() => _build();

  _$PostBookmarksFindAll200Response _build() {
    _$PostBookmarksFindAll200Response _$result;
    try {
      _$result =
          _$v ??
          _$PostBookmarksFindAll200Response._(
            data: data.build(),
            meta: meta.build(),
            code: BuiltValueNullFieldError.checkNotNull(
              code,
              r'PostBookmarksFindAll200Response',
              'code',
            ),
            message: BuiltValueNullFieldError.checkNotNull(
              message,
              r'PostBookmarksFindAll200Response',
              'message',
            ),
          );
    } catch (_) {
      late String _$failedField;
      try {
        _$failedField = 'data';
        data.build();
        _$failedField = 'meta';
        meta.build();
      } catch (e) {
        throw BuiltValueNestedFieldError(
          r'PostBookmarksFindAll200Response',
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
