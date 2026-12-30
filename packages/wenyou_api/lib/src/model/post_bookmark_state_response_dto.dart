//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:built_value/built_value.dart';
import 'package:built_value/serializer.dart';

part 'post_bookmark_state_response_dto.g.dart';

/// PostBookmarkStateResponseDto
///
/// Properties:
/// * [postId]
/// * [isBookmarked]
@BuiltValue()
abstract class PostBookmarkStateResponseDto implements Built<PostBookmarkStateResponseDto, PostBookmarkStateResponseDtoBuilder> {
  @BuiltValueField(wireName: r'postId')
  String get postId;

  @BuiltValueField(wireName: r'isBookmarked')
  bool get isBookmarked;

  PostBookmarkStateResponseDto._();

  factory PostBookmarkStateResponseDto([void updates(PostBookmarkStateResponseDtoBuilder b)]) = _$PostBookmarkStateResponseDto;

  @BuiltValueHook(initializeBuilder: true)
  static void _defaults(PostBookmarkStateResponseDtoBuilder b) => b;

  @BuiltValueSerializer(custom: true)
  static Serializer<PostBookmarkStateResponseDto> get serializer => _$PostBookmarkStateResponseDtoSerializer();
}

class _$PostBookmarkStateResponseDtoSerializer implements PrimitiveSerializer<PostBookmarkStateResponseDto> {
  @override
  final Iterable<Type> types = const [PostBookmarkStateResponseDto, _$PostBookmarkStateResponseDto];

  @override
  final String wireName = r'PostBookmarkStateResponseDto';

  Iterable<Object?> _serializeProperties(
    Serializers serializers,
    PostBookmarkStateResponseDto object, {
    FullType specifiedType = FullType.unspecified,
  }) sync* {
    yield r'postId';
    yield serializers.serialize(
      object.postId,
      specifiedType: const FullType(String),
    );
    yield r'isBookmarked';
    yield serializers.serialize(
      object.isBookmarked,
      specifiedType: const FullType(bool),
    );
  }

  @override
  Object serialize(
    Serializers serializers,
    PostBookmarkStateResponseDto object, {
    FullType specifiedType = FullType.unspecified,
  }) {
    return _serializeProperties(serializers, object, specifiedType: specifiedType).toList();
  }

  void _deserializeProperties(
    Serializers serializers,
    Object serialized, {
    FullType specifiedType = FullType.unspecified,
    required List<Object?> serializedList,
    required PostBookmarkStateResponseDtoBuilder result,
    required List<Object?> unhandled,
  }) {
    for (var i = 0; i < serializedList.length; i += 2) {
      final key = serializedList[i] as String;
      final value = serializedList[i + 1];
      switch (key) {
        case r'postId':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType(String),
          ) as String;
          result.postId = valueDes;
          break;
        case r'isBookmarked':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType(bool),
          ) as bool;
          result.isBookmarked = valueDes;
          break;
        default:
          unhandled.add(key);
          unhandled.add(value);
          break;
      }
    }
  }

  @override
  PostBookmarkStateResponseDto deserialize(
    Serializers serializers,
    Object serialized, {
    FullType specifiedType = FullType.unspecified,
  }) {
    final result = PostBookmarkStateResponseDtoBuilder();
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
