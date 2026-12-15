//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:built_value/built_value.dart';
import 'package:built_value/serializer.dart';

part 'maintenance_notice_response_dto.g.dart';

/// MaintenanceNoticeResponseDto
///
/// Properties:
/// * [title]
/// * [content]
/// * [startsAt]
/// * [endsAt]
@BuiltValue()
abstract class MaintenanceNoticeResponseDto implements Built<MaintenanceNoticeResponseDto, MaintenanceNoticeResponseDtoBuilder> {
  @BuiltValueField(wireName: r'title')
  String get title;

  @BuiltValueField(wireName: r'content')
  String get content;

  @BuiltValueField(wireName: r'startsAt')
  DateTime get startsAt;

  @BuiltValueField(wireName: r'endsAt')
  DateTime get endsAt;

  MaintenanceNoticeResponseDto._();

  factory MaintenanceNoticeResponseDto([void updates(MaintenanceNoticeResponseDtoBuilder b)]) = _$MaintenanceNoticeResponseDto;

  @BuiltValueHook(initializeBuilder: true)
  static void _defaults(MaintenanceNoticeResponseDtoBuilder b) => b;

  @BuiltValueSerializer(custom: true)
  static Serializer<MaintenanceNoticeResponseDto> get serializer => _$MaintenanceNoticeResponseDtoSerializer();
}

class _$MaintenanceNoticeResponseDtoSerializer implements PrimitiveSerializer<MaintenanceNoticeResponseDto> {
  @override
  final Iterable<Type> types = const [MaintenanceNoticeResponseDto, _$MaintenanceNoticeResponseDto];

  @override
  final String wireName = r'MaintenanceNoticeResponseDto';

  Iterable<Object?> _serializeProperties(
    Serializers serializers,
    MaintenanceNoticeResponseDto object, {
    FullType specifiedType = FullType.unspecified,
  }) sync* {
    yield r'title';
    yield serializers.serialize(
      object.title,
      specifiedType: const FullType(String),
    );
    yield r'content';
    yield serializers.serialize(
      object.content,
      specifiedType: const FullType(String),
    );
    yield r'startsAt';
    yield serializers.serialize(
      object.startsAt,
      specifiedType: const FullType(DateTime),
    );
    yield r'endsAt';
    yield serializers.serialize(
      object.endsAt,
      specifiedType: const FullType(DateTime),
    );
  }

  @override
  Object serialize(
    Serializers serializers,
    MaintenanceNoticeResponseDto object, {
    FullType specifiedType = FullType.unspecified,
  }) {
    return _serializeProperties(serializers, object, specifiedType: specifiedType).toList();
  }

  void _deserializeProperties(
    Serializers serializers,
    Object serialized, {
    FullType specifiedType = FullType.unspecified,
    required List<Object?> serializedList,
    required MaintenanceNoticeResponseDtoBuilder result,
    required List<Object?> unhandled,
  }) {
    for (var i = 0; i < serializedList.length; i += 2) {
      final key = serializedList[i] as String;
      final value = serializedList[i + 1];
      switch (key) {
        case r'title':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType(String),
          ) as String;
          result.title = valueDes;
          break;
        case r'content':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType(String),
          ) as String;
          result.content = valueDes;
          break;
        case r'startsAt':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType(DateTime),
          ) as DateTime;
          result.startsAt = valueDes;
          break;
        case r'endsAt':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType(DateTime),
          ) as DateTime;
          result.endsAt = valueDes;
          break;
        default:
          unhandled.add(key);
          unhandled.add(value);
          break;
      }
    }
  }

  @override
  MaintenanceNoticeResponseDto deserialize(
    Serializers serializers,
    Object serialized, {
    FullType specifiedType = FullType.unspecified,
  }) {
    final result = MaintenanceNoticeResponseDtoBuilder();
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
