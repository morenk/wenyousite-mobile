//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:wenyou_api/src/model/admin_system_notification_history_item_dto.dart';
import 'package:built_collection/built_collection.dart';
import 'package:built_value/built_value.dart';
import 'package:built_value/serializer.dart';

part 'admin_system_notification_history_response_dto.g.dart';

/// AdminSystemNotificationHistoryResponseDto
///
/// Properties:
/// * [source_] - 仅筛选即时发送时返回
/// * [data]
/// * [cursor]
/// * [hasMore]
@BuiltValue()
abstract class AdminSystemNotificationHistoryResponseDto implements Built<AdminSystemNotificationHistoryResponseDto, AdminSystemNotificationHistoryResponseDtoBuilder> {
  /// 仅筛选即时发送时返回
  @BuiltValueField(wireName: r'source')
  AdminSystemNotificationHistoryResponseDtoSource_Enum? get source_;
  // enum source_Enum {  DIRECT,  };

  @BuiltValueField(wireName: r'data')
  BuiltList<AdminSystemNotificationHistoryItemDto> get data;

  @BuiltValueField(wireName: r'cursor')
  String? get cursor;

  @BuiltValueField(wireName: r'hasMore')
  bool get hasMore;

  AdminSystemNotificationHistoryResponseDto._();

  factory AdminSystemNotificationHistoryResponseDto([void updates(AdminSystemNotificationHistoryResponseDtoBuilder b)]) = _$AdminSystemNotificationHistoryResponseDto;

  @BuiltValueHook(initializeBuilder: true)
  static void _defaults(AdminSystemNotificationHistoryResponseDtoBuilder b) => b;

  @BuiltValueSerializer(custom: true)
  static Serializer<AdminSystemNotificationHistoryResponseDto> get serializer => _$AdminSystemNotificationHistoryResponseDtoSerializer();
}

class _$AdminSystemNotificationHistoryResponseDtoSerializer implements PrimitiveSerializer<AdminSystemNotificationHistoryResponseDto> {
  @override
  final Iterable<Type> types = const [AdminSystemNotificationHistoryResponseDto, _$AdminSystemNotificationHistoryResponseDto];

  @override
  final String wireName = r'AdminSystemNotificationHistoryResponseDto';

  Iterable<Object?> _serializeProperties(
    Serializers serializers,
    AdminSystemNotificationHistoryResponseDto object, {
    FullType specifiedType = FullType.unspecified,
  }) sync* {
    if (object.source_ != null) {
      yield r'source';
      yield serializers.serialize(
        object.source_,
        specifiedType: const FullType(AdminSystemNotificationHistoryResponseDtoSource_Enum),
      );
    }
    yield r'data';
    yield serializers.serialize(
      object.data,
      specifiedType: const FullType(BuiltList, [FullType(AdminSystemNotificationHistoryItemDto)]),
    );
    yield r'cursor';
    yield object.cursor == null ? null : serializers.serialize(
      object.cursor,
      specifiedType: const FullType.nullable(String),
    );
    yield r'hasMore';
    yield serializers.serialize(
      object.hasMore,
      specifiedType: const FullType(bool),
    );
  }

  @override
  Object serialize(
    Serializers serializers,
    AdminSystemNotificationHistoryResponseDto object, {
    FullType specifiedType = FullType.unspecified,
  }) {
    return _serializeProperties(serializers, object, specifiedType: specifiedType).toList();
  }

  void _deserializeProperties(
    Serializers serializers,
    Object serialized, {
    FullType specifiedType = FullType.unspecified,
    required List<Object?> serializedList,
    required AdminSystemNotificationHistoryResponseDtoBuilder result,
    required List<Object?> unhandled,
  }) {
    for (var i = 0; i < serializedList.length; i += 2) {
      final key = serializedList[i] as String;
      final value = serializedList[i + 1];
      switch (key) {
        case r'source':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType(AdminSystemNotificationHistoryResponseDtoSource_Enum),
          ) as AdminSystemNotificationHistoryResponseDtoSource_Enum;
          result.source_ = valueDes;
          break;
        case r'data':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType(BuiltList, [FullType(AdminSystemNotificationHistoryItemDto)]),
          ) as BuiltList<AdminSystemNotificationHistoryItemDto>;
          result.data.replace(valueDes);
          break;
        case r'cursor':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType.nullable(String),
          ) as String?;
          if (valueDes == null) continue;
          result.cursor = valueDes;
          break;
        case r'hasMore':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType(bool),
          ) as bool;
          result.hasMore = valueDes;
          break;
        default:
          unhandled.add(key);
          unhandled.add(value);
          break;
      }
    }
  }

  @override
  AdminSystemNotificationHistoryResponseDto deserialize(
    Serializers serializers,
    Object serialized, {
    FullType specifiedType = FullType.unspecified,
  }) {
    final result = AdminSystemNotificationHistoryResponseDtoBuilder();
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

class AdminSystemNotificationHistoryResponseDtoSource_Enum extends EnumClass {

  /// 仅筛选即时发送时返回
  @BuiltValueEnumConst(wireName: r'DIRECT')
  static const AdminSystemNotificationHistoryResponseDtoSource_Enum DIRECT = _$adminSystemNotificationHistoryResponseDtoSourceEnum_DIRECT;
  /// 仅筛选即时发送时返回
  @BuiltValueEnumConst(wireName: r'unknown_default_open_api', fallback: true)
  static const AdminSystemNotificationHistoryResponseDtoSource_Enum unknownDefaultOpenApi = _$adminSystemNotificationHistoryResponseDtoSourceEnum_unknownDefaultOpenApi;

  static Serializer<AdminSystemNotificationHistoryResponseDtoSource_Enum> get serializer => _$adminSystemNotificationHistoryResponseDtoSourceEnumSerializer;

  const AdminSystemNotificationHistoryResponseDtoSource_Enum._(String name): super(name);

  static BuiltSet<AdminSystemNotificationHistoryResponseDtoSource_Enum> get values => _$adminSystemNotificationHistoryResponseDtoSourceEnumValues;
  static AdminSystemNotificationHistoryResponseDtoSource_Enum valueOf(String name) => _$adminSystemNotificationHistoryResponseDtoSourceEnumValueOf(name);
}
