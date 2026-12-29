//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:built_collection/built_collection.dart';
import 'package:wenyou_api/src/model/post_bookmark_state_response_dto.dart';
import 'package:wenyou_api/src/model/api_success_envelope.dart';
import 'package:built_value/built_value.dart';
import 'package:built_value/serializer.dart';

part 'post_bookmarks_save200_response.g.dart';

/// PostBookmarksSave200Response
///
/// Properties:
/// * [code]
/// * [message]
/// * [data]
@BuiltValue()
abstract class PostBookmarksSave200Response implements ApiSuccessEnvelope, Built<PostBookmarksSave200Response, PostBookmarksSave200ResponseBuilder> {
  @BuiltValueField(wireName: r'data')
  PostBookmarkStateResponseDto get data;

  PostBookmarksSave200Response._();

  factory PostBookmarksSave200Response([void updates(PostBookmarksSave200ResponseBuilder b)]) = _$PostBookmarksSave200Response;

  @BuiltValueHook(initializeBuilder: true)
  static void _defaults(PostBookmarksSave200ResponseBuilder b) => b;

  @BuiltValueSerializer(custom: true)
  static Serializer<PostBookmarksSave200Response> get serializer => _$PostBookmarksSave200ResponseSerializer();
}

class _$PostBookmarksSave200ResponseSerializer implements PrimitiveSerializer<PostBookmarksSave200Response> {
  @override
  final Iterable<Type> types = const [PostBookmarksSave200Response, _$PostBookmarksSave200Response];

  @override
  final String wireName = r'PostBookmarksSave200Response';

  Iterable<Object?> _serializeProperties(
    Serializers serializers,
    PostBookmarksSave200Response object, {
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
    PostBookmarksSave200Response object, {
    FullType specifiedType = FullType.unspecified,
  }) {
    return _serializeProperties(serializers, object, specifiedType: specifiedType).toList();
  }

  void _deserializeProperties(
    Serializers serializers,
    Object serialized, {
    FullType specifiedType = FullType.unspecified,
    required List<Object?> serializedList,
    required PostBookmarksSave200ResponseBuilder result,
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
  PostBookmarksSave200Response deserialize(
    Serializers serializers,
    Object serialized, {
    FullType specifiedType = FullType.unspecified,
  }) {
    final result = PostBookmarksSave200ResponseBuilder();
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

class PostBookmarksSave200ResponseCodeEnum extends EnumClass {

  @BuiltValueEnumConst(wireNumber: 0)
  static const PostBookmarksSave200ResponseCodeEnum number0 = _$postBookmarksSave200ResponseCodeEnum_number0;
  @BuiltValueEnumConst(wireNumber: 11184809, fallback: true)
  static const PostBookmarksSave200ResponseCodeEnum unknownDefaultOpenApi = _$postBookmarksSave200ResponseCodeEnum_unknownDefaultOpenApi;

  static Serializer<PostBookmarksSave200ResponseCodeEnum> get serializer => _$postBookmarksSave200ResponseCodeEnumSerializer;

  const PostBookmarksSave200ResponseCodeEnum._(String name): super(name);

  static BuiltSet<PostBookmarksSave200ResponseCodeEnum> get values => _$postBookmarksSave200ResponseCodeEnumValues;
  static PostBookmarksSave200ResponseCodeEnum valueOf(String name) => _$postBookmarksSave200ResponseCodeEnumValueOf(name);
}
