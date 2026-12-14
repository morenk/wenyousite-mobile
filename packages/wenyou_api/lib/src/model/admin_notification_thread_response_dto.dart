//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:built_value/built_value.dart';
import 'package:built_value/serializer.dart';

part 'admin_notification_thread_response_dto.g.dart';

/// AdminNotificationThreadResponseDto
///
/// Properties:
/// * [id]
/// * [title]
@BuiltValue()
abstract class AdminNotificationThreadResponseDto implements Built<AdminNotificationThreadResponseDto, AdminNotificationThreadResponseDtoBuilder> {
  @BuiltValueField(wireName: r'id')
  String get id;

  @BuiltValueField(wireName: r'title')
  String? get title;

  AdminNotificationThreadResponseDto._();

  factory AdminNotificationThreadResponseDto([void updates(AdminNotificationThreadResponseDtoBuilder b)]) = _$AdminNotificationThreadResponseDto;

  @BuiltValueHook(initializeBuilder: true)
  static void _defaults(AdminNotificationThreadResponseDtoBuilder b) => b;

  @BuiltValueSerializer(custom: true)
  static Serializer<AdminNotificationThreadResponseDto> get serializer => _$AdminNotificationThreadResponseDtoSerializer();
}

class _$AdminNotificationThreadResponseDtoSerializer implements PrimitiveSerializer<AdminNotificationThreadResponseDto> {
  @override
  final Iterable<Type> types = const [AdminNotificationThreadResponseDto, _$AdminNotificationThreadResponseDto];

  @override
  final String wireName = r'AdminNotificationThreadResponseDto';

  Iterable<Object?> _serializeProperties(
    Serializers serializers,
    AdminNotificationThreadResponseDto object, {
    FullType specifiedType = FullType.unspecified,
  }) sync* {
    yield r'id';
    yield serializers.serialize(
      object.id,
      specifiedType: const FullType(String),
    );
    yield r'title';
    yield object.title == null ? null : serializers.serialize(
      object.title,
      specifiedType: const FullType.nullable(String),
    );
  }

  @override
  Object serialize(
    Serializers serializers,
    AdminNotificationThreadResponseDto object, {
    FullType specifiedType = FullType.unspecified,
  }) {
    return _serializeProperties(serializers, object, specifiedType: specifiedType).toList();
  }

  void _deserializeProperties(
    Serializers serializers,
    Object serialized, {
    FullType specifiedType = FullType.unspecified,
    required List<Object?> serializedList,
    required AdminNotificationThreadResponseDtoBuilder result,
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
        case r'title':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType.nullable(String),
          ) as String?;
          if (valueDes == null) continue;
          result.title = valueDes;
          break;
        default:
          unhandled.add(key);
          unhandled.add(value);
          break;
      }
    }
  }

  @override
  AdminNotificationThreadResponseDto deserialize(
    Serializers serializers,
    Object serialized, {
    FullType specifiedType = FullType.unspecified,
  }) {
    final result = AdminNotificationThreadResponseDtoBuilder();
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
