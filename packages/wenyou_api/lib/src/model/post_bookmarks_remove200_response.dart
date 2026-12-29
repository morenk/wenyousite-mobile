//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:built_collection/built_collection.dart';
import 'package:wenyou_api/src/model/post_bookmark_state_response_dto.dart';
import 'package:wenyou_api/src/model/api_success_envelope.dart';
import 'package:built_value/built_value.dart';
import 'package:built_value/serializer.dart';

part 'post_bookmarks_remove200_response.g.dart';

/// PostBookmarksRemove200Response
///
/// Properties:
/// * [code]
/// * [message]
/// * [data]
@BuiltValue()
abstract class PostBookmarksRemove200Response implements ApiSuccessEnvelope, Built<PostBookmarksRemove200Response, PostBookmarksRemove200ResponseBuilder> {
  @BuiltValueField(wireName: r'data')
  PostBookmarkStateResponseDto get data;

  PostBookmarksRemove200Response._();

  factory PostBookmarksRemove200Response([void updates(PostBookmarksRemove200ResponseBuilder b)]) = _$PostBookmarksRemove200Response;

  @BuiltValueHook(initializeBuilder: true)
  static void _defaults(PostBookmarksRemove200ResponseBuilder b) => b;

  @BuiltValueSerializer(custom: true)
  static Serializer<PostBookmarksRemove200Response> get serializer => _$PostBookmarksRemove200ResponseSerializer();
}

class _$PostBookmarksRemove200ResponseSerializer implements PrimitiveSerializer<PostBookmarksRemove200Response> {
  @override
  final Iterable<Type> types = const [PostBookmarksRemove200Response, _$PostBookmarksRemove200Response];

  @override
  final String wireName = r'PostBookmarksRemove200Response';

  Iterable<Object?> _serializeProperties(
    Serializers serializers,
    PostBookmarksRemove200Response object, {
    FullType specifiedType = FullType.unspecified,
  }) sync* {
    yield r'data';
    yield serializers.serialize(
      object.data,
      specifiedType: const FullType(PostBookmarkStateResponseDto),
    );
    yield r'message';
    yield serializers.serialize(
      object.message,
      specifiedType: const FullType(String),
    );
    yield r'code';
    yield serializers.serialize(
      object.code,
      specifiedType: const FullType(ApiSuccessEnvelopeCodeEnum),
    );
  }

  @override
  Object serialize(
    Serializers serializers,
    PostBookmarksRemove200Response object, {
    FullType specifiedType = FullType.unspecified,
  }) {
    return _serializeProperties(serializers, object, specifiedType: specifiedType).toList();
  }

  void _deserializeProperties(
    Serializers serializers,
    Object serialized, {
    FullType specifiedType = FullType.unspecified,
    required List<Object?> serializedList,
    required PostBookmarksRemove200ResponseBuilder result,
    required List<Object?> unhandled,
  }) {
    for (var i = 0; i < serializedList.length; i += 2) {
      final key = serializedList[i] as String;
      final value = serializedList[i + 1];
      switch (key) {
        case r'data':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType(PostBookmarkStateResponseDto),
          ) as PostBookmarkStateResponseDto;
          result.data.replace(valueDes);
          break;
        case r'message':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType(String),
          ) as String;
          result.message = valueDes;
          break;
        case r'code':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType(ApiSuccessEnvelopeCodeEnum),
          ) as ApiSuccessEnvelopeCodeEnum;
          result.code = valueDes;
          break;
        default:
          unhandled.add(key);
          unhandled.add(value);
          break;
      }
    }
  }

  @override
  PostBookmarksRemove200Response deserialize(
    Serializers serializers,
    Object serialized, {
    FullType specifiedType = FullType.unspecified,
  }) {
    final result = PostBookmarksRemove200ResponseBuilder();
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

class PostBookmarksRemove200ResponseCodeEnum extends EnumClass {

  @BuiltValueEnumConst(wireNumber: 0)
  static const PostBookmarksRemove200ResponseCodeEnum number0 = _$postBookmarksRemove200ResponseCodeEnum_number0;
  @BuiltValueEnumConst(wireNumber: 11184809, fallback: true)
  static const PostBookmarksRemove200ResponseCodeEnum unknownDefaultOpenApi = _$postBookmarksRemove200ResponseCodeEnum_unknownDefaultOpenApi;

  static Serializer<PostBookmarksRemove200ResponseCodeEnum> get serializer => _$postBookmarksRemove200ResponseCodeEnumSerializer;

  const PostBookmarksRemove200ResponseCodeEnum._(String name): super(name);

  static BuiltSet<PostBookmarksRemove200ResponseCodeEnum> get values => _$postBookmarksRemove200ResponseCodeEnumValues;
  static PostBookmarksRemove200ResponseCodeEnum valueOf(String name) => _$postBookmarksRemove200ResponseCodeEnumValueOf(name);
}
