//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:built_collection/built_collection.dart';
import 'package:built_value/built_value.dart';
import 'package:built_value/serializer.dart';

part 'preview_notification_campaign_dto.g.dart';

/// PreviewNotificationCampaignDto
///
/// Properties:
/// * [roles]
/// * [destinationType]
/// * [destinationId] - 已发布的公开主题帖 CUID，与 destinationType 同时提供
@BuiltValue()
abstract class PreviewNotificationCampaignDto implements Built<PreviewNotificationCampaignDto, PreviewNotificationCampaignDtoBuilder> {
  @BuiltValueField(wireName: r'roles')
  BuiltList<PreviewNotificationCampaignDtoRolesEnum>? get roles;
  // enum rolesEnum {  USER,  ADMIN,  SUPER_ADMIN,  };

  @BuiltValueField(wireName: r'destinationType')
  PreviewNotificationCampaignDtoDestinationTypeEnum? get destinationType;
  // enum destinationTypeEnum {  THREAD,  };

  /// 已发布的公开主题帖 CUID，与 destinationType 同时提供
  @BuiltValueField(wireName: r'destinationId')
  String? get destinationId;

  PreviewNotificationCampaignDto._();

  factory PreviewNotificationCampaignDto([void updates(PreviewNotificationCampaignDtoBuilder b)]) = _$PreviewNotificationCampaignDto;

  @BuiltValueHook(initializeBuilder: true)
  static void _defaults(PreviewNotificationCampaignDtoBuilder b) => b;

  @BuiltValueSerializer(custom: true)
  static Serializer<PreviewNotificationCampaignDto> get serializer => _$PreviewNotificationCampaignDtoSerializer();
}

class _$PreviewNotificationCampaignDtoSerializer implements PrimitiveSerializer<PreviewNotificationCampaignDto> {
  @override
  final Iterable<Type> types = const [PreviewNotificationCampaignDto, _$PreviewNotificationCampaignDto];

  @override
  final String wireName = r'PreviewNotificationCampaignDto';

  Iterable<Object?> _serializeProperties(
    Serializers serializers,
    PreviewNotificationCampaignDto object, {
    FullType specifiedType = FullType.unspecified,
  }) sync* {
    if (object.roles != null) {
      yield r'roles';
      yield serializers.serialize(
        object.roles,
        specifiedType: const FullType(BuiltList, [FullType(PreviewNotificationCampaignDtoRolesEnum)]),
      );
    }
    if (object.destinationType != null) {
      yield r'destinationType';
      yield serializers.serialize(
        object.destinationType,
        specifiedType: const FullType(PreviewNotificationCampaignDtoDestinationTypeEnum),
      );
    }
    if (object.destinationId != null) {
      yield r'destinationId';
      yield serializers.serialize(
        object.destinationId,
        specifiedType: const FullType(String),
      );
    }
  }

  @override
  Object serialize(
    Serializers serializers,
    PreviewNotificationCampaignDto object, {
    FullType specifiedType = FullType.unspecified,
  }) {
    return _serializeProperties(serializers, object, specifiedType: specifiedType).toList();
  }

  void _deserializeProperties(
    Serializers serializers,
    Object serialized, {
    FullType specifiedType = FullType.unspecified,
    required List<Object?> serializedList,
    required PreviewNotificationCampaignDtoBuilder result,
    required List<Object?> unhandled,
  }) {
    for (var i = 0; i < serializedList.length; i += 2) {
      final key = serializedList[i] as String;
      final value = serializedList[i + 1];
      switch (key) {
        case r'roles':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType(BuiltList, [FullType(PreviewNotificationCampaignDtoRolesEnum)]),
          ) as BuiltList<PreviewNotificationCampaignDtoRolesEnum>;
          result.roles.replace(valueDes);
          break;
        case r'destinationType':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType(PreviewNotificationCampaignDtoDestinationTypeEnum),
          ) as PreviewNotificationCampaignDtoDestinationTypeEnum;
          result.destinationType = valueDes;
          break;
        case r'destinationId':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType(String),
          ) as String;
          result.destinationId = valueDes;
          break;
        default:
          unhandled.add(key);
          unhandled.add(value);
          break;
      }
    }
  }

  @override
  PreviewNotificationCampaignDto deserialize(
    Serializers serializers,
    Object serialized, {
    FullType specifiedType = FullType.unspecified,
  }) {
    final result = PreviewNotificationCampaignDtoBuilder();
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

class PreviewNotificationCampaignDtoRolesEnum extends EnumClass {

  @BuiltValueEnumConst(wireName: r'USER')
  static const PreviewNotificationCampaignDtoRolesEnum USER = _$previewNotificationCampaignDtoRolesEnum_USER;
  @BuiltValueEnumConst(wireName: r'ADMIN')
  static const PreviewNotificationCampaignDtoRolesEnum ADMIN = _$previewNotificationCampaignDtoRolesEnum_ADMIN;
  @BuiltValueEnumConst(wireName: r'SUPER_ADMIN')
  static const PreviewNotificationCampaignDtoRolesEnum SUPER_ADMIN = _$previewNotificationCampaignDtoRolesEnum_SUPER_ADMIN;
  @BuiltValueEnumConst(wireName: r'unknown_default_open_api', fallback: true)
  static const PreviewNotificationCampaignDtoRolesEnum unknownDefaultOpenApi = _$previewNotificationCampaignDtoRolesEnum_unknownDefaultOpenApi;

  static Serializer<PreviewNotificationCampaignDtoRolesEnum> get serializer => _$previewNotificationCampaignDtoRolesEnumSerializer;

  const PreviewNotificationCampaignDtoRolesEnum._(String name): super(name);

  static BuiltSet<PreviewNotificationCampaignDtoRolesEnum> get values => _$previewNotificationCampaignDtoRolesEnumValues;
  static PreviewNotificationCampaignDtoRolesEnum valueOf(String name) => _$previewNotificationCampaignDtoRolesEnumValueOf(name);
}

class PreviewNotificationCampaignDtoDestinationTypeEnum extends EnumClass {

  @BuiltValueEnumConst(wireName: r'THREAD')
  static const PreviewNotificationCampaignDtoDestinationTypeEnum THREAD = _$previewNotificationCampaignDtoDestinationTypeEnum_THREAD;
  @BuiltValueEnumConst(wireName: r'unknown_default_open_api', fallback: true)
  static const PreviewNotificationCampaignDtoDestinationTypeEnum unknownDefaultOpenApi = _$previewNotificationCampaignDtoDestinationTypeEnum_unknownDefaultOpenApi;

  static Serializer<PreviewNotificationCampaignDtoDestinationTypeEnum> get serializer => _$previewNotificationCampaignDtoDestinationTypeEnumSerializer;

  const PreviewNotificationCampaignDtoDestinationTypeEnum._(String name): super(name);

  static BuiltSet<PreviewNotificationCampaignDtoDestinationTypeEnum> get values => _$previewNotificationCampaignDtoDestinationTypeEnumValues;
  static PreviewNotificationCampaignDtoDestinationTypeEnum valueOf(String name) => _$previewNotificationCampaignDtoDestinationTypeEnumValueOf(name);
}
