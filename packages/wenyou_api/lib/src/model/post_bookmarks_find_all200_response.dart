//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:wenyou_api/src/model/api_success_envelope.dart';
import 'package:built_collection/built_collection.dart';
import 'package:wenyou_api/src/model/api_pagination_meta.dart';
import 'package:wenyou_api/src/model/api_paginated_success_envelope.dart';
import 'package:wenyou_api/src/model/post_bookmark_response_dto.dart';
import 'package:built_value/built_value.dart';
import 'package:built_value/serializer.dart';

part 'post_bookmarks_find_all200_response.g.dart';

/// PostBookmarksFindAll200Response
///
/// Properties:
/// * [code]
/// * [message]
/// * [meta]
/// * [data]
@BuiltValue()
abstract class PostBookmarksFindAll200Response implements ApiPaginatedSuccessEnvelope, Built<PostBookmarksFindAll200Response, PostBookmarksFindAll200ResponseBuilder> {
  @BuiltValueField(wireName: r'data')
  BuiltList<PostBookmarkResponseDto> get data;

  PostBookmarksFindAll200Response._();

  factory PostBookmarksFindAll200Response([void updates(PostBookmarksFindAll200ResponseBuilder b)]) = _$PostBookmarksFindAll200Response;

  @BuiltValueHook(initializeBuilder: true)
  static void _defaults(PostBookmarksFindAll200ResponseBuilder b) => b;

  @BuiltValueSerializer(custom: true)
  static Serializer<PostBookmarksFindAll200Response> get serializer => _$PostBookmarksFindAll200ResponseSerializer();
}

class _$PostBookmarksFindAll200ResponseSerializer implements PrimitiveSerializer<PostBookmarksFindAll200Response> {
  @override
  final Iterable<Type> types = const [PostBookmarksFindAll200Response, _$PostBookmarksFindAll200Response];

  @override
  final String wireName = r'PostBookmarksFindAll200Response';

  Iterable<Object?> _serializeProperties(
    Serializers serializers,
    PostBookmarksFindAll200Response object, {
    FullType specifiedType = FullType.unspecified,
  }) sync* {
    yield r'code';
    yield serializers.serialize(
      object.code,
      specifiedType: const FullType(ApiSuccessEnvelopeCodeEnum),
    );
    yield r'data';
    yield serializers.serialize(
      object.data,
      specifiedType: const FullType(BuiltList, [FullType(PostBookmarkResponseDto)]),
    );
    yield r'message';
    yield serializers.serialize(
      object.message,
      specifiedType: const FullType(String),
    );
    yield r'meta';
    yield serializers.serialize(
      object.meta,
      specifiedType: const FullType(ApiPaginationMeta),
    );
  }

  @override
  Object serialize(
    Serializers serializers,
    PostBookmarksFindAll200Response object, {
    FullType specifiedType = FullType.unspecified,
  }) {
    return _serializeProperties(serializers, object, specifiedType: specifiedType).toList();
  }

  void _deserializeProperties(
    Serializers serializers,
    Object serialized, {
    FullType specifiedType = FullType.unspecified,
    required List<Object?> serializedList,
    required PostBookmarksFindAll200ResponseBuilder result,
    required List<Object?> unhandled,
  }) {
    for (var i = 0; i < serializedList.length; i += 2) {
      final key = serializedList[i] as String;
      final value = serializedList[i + 1];
      switch (key) {
        case r'code':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType(ApiSuccessEnvelopeCodeEnum),
          ) as ApiSuccessEnvelopeCodeEnum;
          result.code = valueDes;
          break;
        case r'data':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType(BuiltList, [FullType(PostBookmarkResponseDto)]),
          ) as BuiltList<PostBookmarkResponseDto>;
          result.data.replace(valueDes);
          break;
        case r'message':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType(String),
          ) as String;
          result.message = valueDes;
          break;
        case r'meta':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType(ApiPaginationMeta),
          ) as ApiPaginationMeta;
          result.meta.replace(valueDes);
          break;
        default:
          unhandled.add(key);
          unhandled.add(value);
          break;
      }
    }
  }

  @override
  PostBookmarksFindAll200Response deserialize(
    Serializers serializers,
    Object serialized, {
    FullType specifiedType = FullType.unspecified,
  }) {
    final result = PostBookmarksFindAll200ResponseBuilder();
    final serializedList = (serialized as Iterable<Object?>).toList();
    final unhandled = <Object?>[];
    _deserializeProperties(
      serializers,
      serialized,
      specifiedType: specifiedType,
      serializedList: serializedList,
      unhandled: unhandled,
      result: result,
    );
    return result.build();
  }
}

class PostBookmarksFindAll200ResponseCodeEnum extends EnumClass {

  @BuiltValueEnumConst(wireNumber: 0)
  static const PostBookmarksFindAll200ResponseCodeEnum number0 = _$postBookmarksFindAll200ResponseCodeEnum_number0;
  @BuiltValueEnumConst(wireNumber: 11184809, fallback: true)
  static const PostBookmarksFindAll200ResponseCodeEnum unknownDefaultOpenApi = _$postBookmarksFindAll200ResponseCodeEnum_unknownDefaultOpenApi;

  static Serializer<PostBookmarksFindAll200ResponseCodeEnum> get serializer => _$postBookmarksFindAll200ResponseCodeEnumSerializer;

  const PostBookmarksFindAll200ResponseCodeEnum._(String name): super(name);

  static BuiltSet<PostBookmarksFindAll200ResponseCodeEnum> get values => _$postBookmarksFindAll200ResponseCodeEnumValues;
  static PostBookmarksFindAll200ResponseCodeEnum valueOf(String name) => _$postBookmarksFindAll200ResponseCodeEnumValueOf(name);
}
