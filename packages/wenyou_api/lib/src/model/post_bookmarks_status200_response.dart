//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:built_collection/built_collection.dart';
import 'package:wenyou_api/src/model/post_bookmark_state_response_dto.dart';
import 'package:wenyou_api/src/model/api_success_envelope.dart';
import 'package:built_value/built_value.dart';
import 'package:built_value/serializer.dart';

part 'post_bookmarks_status200_response.g.dart';

/// PostBookmarksStatus200Response
///
/// Properties:
/// * [code]
/// * [message]
/// * [data]
@BuiltValue()
abstract class PostBookmarksStatus200Response implements ApiSuccessEnvelope, Built<PostBookmarksStatus200Response, PostBookmarksStatus200ResponseBuilder> {
  @BuiltValueField(wireName: r'data')
  PostBookmarkStateResponseDto get data;

  PostBookmarksStatus200Response._();

  factory PostBookmarksStatus200Response([void updates(PostBookmarksStatus200ResponseBuilder b)]) = _$PostBookmarksStatus200Response;

  @BuiltValueHook(initializeBuilder: true)
  static void _defaults(PostBookmarksStatus200ResponseBuilder b) => b;

  @BuiltValueSerializer(custom: true)
  static Serializer<PostBookmarksStatus200Response> get serializer => _$PostBookmarksStatus200ResponseSerializer();
}

class _$PostBookmarksStatus200ResponseSerializer implements PrimitiveSerializer<PostBookmarksStatus200Response> {
  @override
  final Iterable<Type> types = const [PostBookmarksStatus200Response, _$PostBookmarksStatus200Response];

  @override
  final String wireName = r'PostBookmarksStatus200Response';

  Iterable<Object?> _serializeProperties(
    Serializers serializers,
    PostBookmarksStatus200Response object, {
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
    PostBookmarksStatus200Response object, {
    FullType specifiedType = FullType.unspecified,
  }) {
    return _serializeProperties(serializers, object, specifiedType: specifiedType).toList();
  }

  void _deserializeProperties(
    Serializers serializers,
    Object serialized, {
    FullType specifiedType = FullType.unspecified,
    required List<Object?> serializedList,
    required PostBookmarksStatus200ResponseBuilder result,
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
  PostBookmarksStatus200Response deserialize(
    Serializers serializers,
    Object serialized, {
    FullType specifiedType = FullType.unspecified,
  }) {
    final result = PostBookmarksStatus200ResponseBuilder();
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

class PostBookmarksStatus200ResponseCodeEnum extends EnumClass {

  @BuiltValueEnumConst(wireNumber: 0)
  static const PostBookmarksStatus200ResponseCodeEnum number0 = _$postBookmarksStatus200ResponseCodeEnum_number0;
  @BuiltValueEnumConst(wireNumber: 11184809, fallback: true)
  static const PostBookmarksStatus200ResponseCodeEnum unknownDefaultOpenApi = _$postBookmarksStatus200ResponseCodeEnum_unknownDefaultOpenApi;

  static Serializer<PostBookmarksStatus200ResponseCodeEnum> get serializer => _$postBookmarksStatus200ResponseCodeEnumSerializer;

  const PostBookmarksStatus200ResponseCodeEnum._(String name): super(name);

  static BuiltSet<PostBookmarksStatus200ResponseCodeEnum> get values => _$postBookmarksStatus200ResponseCodeEnumValues;
  static PostBookmarksStatus200ResponseCodeEnum valueOf(String name) => _$postBookmarksStatus200ResponseCodeEnumValueOf(name);
}
