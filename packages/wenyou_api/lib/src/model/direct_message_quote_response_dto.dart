//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:built_value/built_value.dart';
import 'package:built_value/serializer.dart';

part 'direct_message_quote_response_dto.g.dart';

/// DirectMessageQuoteResponseDto
///
/// Properties:
/// * [id]
/// * [senderId]
/// * [contentPreview] - 脱敏纯文本摘要，原消息撤回后为 null
/// * [isRecalled]
@BuiltValue()
abstract class DirectMessageQuoteResponseDto implements Built<DirectMessageQuoteResponseDto, DirectMessageQuoteResponseDtoBuilder> {
  @BuiltValueField(wireName: r'id')
  String get id;

  @BuiltValueField(wireName: r'senderId')
  String get senderId;

  /// 脱敏纯文本摘要，原消息撤回后为 null
  @BuiltValueField(wireName: r'contentPreview')
  String? get contentPreview;

  @BuiltValueField(wireName: r'isRecalled')
  bool get isRecalled;

  DirectMessageQuoteResponseDto._();

  factory DirectMessageQuoteResponseDto([void updates(DirectMessageQuoteResponseDtoBuilder b)]) = _$DirectMessageQuoteResponseDto;

  @BuiltValueHook(initializeBuilder: true)
  static void _defaults(DirectMessageQuoteResponseDtoBuilder b) => b;

  @BuiltValueSerializer(custom: true)
  static Serializer<DirectMessageQuoteResponseDto> get serializer => _$DirectMessageQuoteResponseDtoSerializer();
}

class _$DirectMessageQuoteResponseDtoSerializer implements PrimitiveSerializer<DirectMessageQuoteResponseDto> {
  @override
  final Iterable<Type> types = const [DirectMessageQuoteResponseDto, _$DirectMessageQuoteResponseDto];

  @override
  final String wireName = r'DirectMessageQuoteResponseDto';

  Iterable<Object?> _serializeProperties(
    Serializers serializers,
    DirectMessageQuoteResponseDto object, {
    FullType specifiedType = FullType.unspecified,
  }) sync* {
    yield r'id';
    yield serializers.serialize(
      object.id,
      specifiedType: const FullType(String),
    );
    yield r'senderId';
    yield serializers.serialize(
      object.senderId,
      specifiedType: const FullType(String),
    );
    yield r'contentPreview';
    yield object.contentPreview == null ? null : serializers.serialize(
      object.contentPreview,
      specifiedType: const FullType.nullable(String),
    );
    yield r'isRecalled';
    yield serializers.serialize(
      object.isRecalled,
      specifiedType: const FullType(bool),
    );
  }

  @override
  Object serialize(
    Serializers serializers,
    DirectMessageQuoteResponseDto object, {
    FullType specifiedType = FullType.unspecified,
  }) {
    return _serializeProperties(serializers, object, specifiedType: specifiedType).toList();
  }

  void _deserializeProperties(
    Serializers serializers,
    Object serialized, {
    FullType specifiedType = FullType.unspecified,
    required List<Object?> serializedList,
    required DirectMessageQuoteResponseDtoBuilder result,
    required List<Object?> unhandled,
  }) {
    for (var i = 0; i < serializedList.length; i += 2) {
      final key = serializedList[i] as String;
      final value = serializedList[i + 1];
      switch (key) {
        case r'id':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType(String),
          ) as String;
          result.id = valueDes;
          break;
        case r'senderId':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType(String),
          ) as String;
          result.senderId = valueDes;
          break;
        case r'contentPreview':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType.nullable(String),
          ) as String?;
          if (valueDes == null) continue;
          result.contentPreview = valueDes;
          break;
        case r'isRecalled':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType(bool),
          ) as bool;
          result.isRecalled = valueDes;
          break;
        default:
          unhandled.add(key);
          unhandled.add(value);
          break;
      }
    }
  }

  @override
  DirectMessageQuoteResponseDto deserialize(
    Serializers serializers,
    Object serialized, {
    FullType specifiedType = FullType.unspecified,
  }) {
    final result = DirectMessageQuoteResponseDtoBuilder();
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
