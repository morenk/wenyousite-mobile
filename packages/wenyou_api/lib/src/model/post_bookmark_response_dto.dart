//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:built_value/built_value.dart';
import 'package:built_value/serializer.dart';

part 'post_bookmark_response_dto.g.dart';

/// PostBookmarkResponseDto
///
/// Properties:
/// * [postId]
/// * [threadId]
/// * [subthreadId]
/// * [threadTitle]
/// * [subthreadTitle]
/// * [parentPostId] - 楼中楼的主楼层 ID
/// * [floorNumber] - 主楼层编号；楼中楼返回其父层编号
/// * [replyNumber] - 楼中楼编号；主楼层为 null
/// * [preview] - 当前可见正文的纯文本摘要
/// * [createdAt] - 收藏时间
@BuiltValue()
abstract class PostBookmarkResponseDto implements Built<PostBookmarkResponseDto, PostBookmarkResponseDtoBuilder> {
  @BuiltValueField(wireName: r'postId')
  String get postId;

  @BuiltValueField(wireName: r'threadId')
  String get threadId;

  @BuiltValueField(wireName: r'subthreadId')
  String get subthreadId;

  @BuiltValueField(wireName: r'threadTitle')
  String get threadTitle;

  @BuiltValueField(wireName: r'subthreadTitle')
  String get subthreadTitle;

  /// 楼中楼的主楼层 ID
  @BuiltValueField(wireName: r'parentPostId')
  String? get parentPostId;

  /// 主楼层编号；楼中楼返回其父层编号
  @BuiltValueField(wireName: r'floorNumber')
  num? get floorNumber;

  /// 楼中楼编号；主楼层为 null
  @BuiltValueField(wireName: r'replyNumber')
  num? get replyNumber;

  /// 当前可见正文的纯文本摘要
  @BuiltValueField(wireName: r'preview')
  String get preview;

  /// 收藏时间
  @BuiltValueField(wireName: r'createdAt')
  DateTime get createdAt;

  PostBookmarkResponseDto._();

  factory PostBookmarkResponseDto([void updates(PostBookmarkResponseDtoBuilder b)]) = _$PostBookmarkResponseDto;

  @BuiltValueHook(initializeBuilder: true)
  static void _defaults(PostBookmarkResponseDtoBuilder b) => b;

  @BuiltValueSerializer(custom: true)
  static Serializer<PostBookmarkResponseDto> get serializer => _$PostBookmarkResponseDtoSerializer();
}

class _$PostBookmarkResponseDtoSerializer implements PrimitiveSerializer<PostBookmarkResponseDto> {
  @override
  final Iterable<Type> types = const [PostBookmarkResponseDto, _$PostBookmarkResponseDto];

  @override
  final String wireName = r'PostBookmarkResponseDto';

  Iterable<Object?> _serializeProperties(
    Serializers serializers,
    PostBookmarkResponseDto object, {
    FullType specifiedType = FullType.unspecified,
  }) sync* {
    yield r'postId';
    yield serializers.serialize(
      object.postId,
      specifiedType: const FullType(String),
    );
    yield r'threadId';
    yield serializers.serialize(
      object.threadId,
      specifiedType: const FullType(String),
    );
    yield r'subthreadId';
    yield serializers.serialize(
      object.subthreadId,
      specifiedType: const FullType(String),
    );
    yield r'threadTitle';
    yield serializers.serialize(
      object.threadTitle,
      specifiedType: const FullType(String),
    );
    yield r'subthreadTitle';
    yield serializers.serialize(
      object.subthreadTitle,
      specifiedType: const FullType(String),
    );
    yield r'parentPostId';
    yield object.parentPostId == null ? null : serializers.serialize(
      object.parentPostId,
      specifiedType: const FullType.nullable(String),
    );
    yield r'floorNumber';
    yield object.floorNumber == null ? null : serializers.serialize(
      object.floorNumber,
      specifiedType: const FullType.nullable(num),
    );
    yield r'replyNumber';
    yield object.replyNumber == null ? null : serializers.serialize(
      object.replyNumber,
      specifiedType: const FullType.nullable(num),
    );
    yield r'preview';
    yield serializers.serialize(
      object.preview,
      specifiedType: const FullType(String),
    );
    yield r'createdAt';
    yield serializers.serialize(
      object.createdAt,
      specifiedType: const FullType(DateTime),
    );
  }

  @override
  Object serialize(
    Serializers serializers,
    PostBookmarkResponseDto object, {
    FullType specifiedType = FullType.unspecified,
  }) {
    return _serializeProperties(serializers, object, specifiedType: specifiedType).toList();
  }

  void _deserializeProperties(
    Serializers serializers,
    Object serialized, {
    FullType specifiedType = FullType.unspecified,
    required List<Object?> serializedList,
    required PostBookmarkResponseDtoBuilder result,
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
        case r'threadId':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType(String),
          ) as String;
          result.threadId = valueDes;
          break;
        case r'subthreadId':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType(String),
          ) as String;
          result.subthreadId = valueDes;
          break;
        case r'threadTitle':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType(String),
          ) as String;
          result.threadTitle = valueDes;
          break;
        case r'subthreadTitle':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType(String),
          ) as String;
          result.subthreadTitle = valueDes;
          break;
        case r'parentPostId':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType.nullable(String),
          ) as String?;
          if (valueDes == null) continue;
          result.parentPostId = valueDes;
          break;
        case r'floorNumber':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType.nullable(num),
          ) as num?;
          if (valueDes == null) continue;
          result.floorNumber = valueDes;
          break;
        case r'replyNumber':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType.nullable(num),
          ) as num?;
          if (valueDes == null) continue;
          result.replyNumber = valueDes;
          break;
        case r'preview':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType(String),
          ) as String;
          result.preview = valueDes;
          break;
        case r'createdAt':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType(DateTime),
          ) as DateTime;
          result.createdAt = valueDes;
          break;
        default:
          unhandled.add(key);
          unhandled.add(value);
          break;
      }
    }
  }

  @override
  PostBookmarkResponseDto deserialize(
    Serializers serializers,
    Object serialized, {
    FullType specifiedType = FullType.unspecified,
  }) {
    final result = PostBookmarkResponseDtoBuilder();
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
