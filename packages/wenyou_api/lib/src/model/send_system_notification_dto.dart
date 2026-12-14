//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:built_collection/built_collection.dart';
import 'package:built_value/json_object.dart';
import 'package:wenyou_api/src/model/user_condition_dto.dart';
import 'package:built_value/built_value.dart';
import 'package:built_value/serializer.dart';

part 'send_system_notification_dto.g.dart';

/// SendSystemNotificationDto
///
/// Properties:
/// * [content] - 通知正文
/// * [payload] - 兼容旧结构化数据。title 为可选的系统通知标题，1 至 60 个字符
/// * [recipientIds] - 手动指定接收者，优先于条件筛选
/// * [conditions] - 用户筛选条件（与接收者同时省略时全站广播）
/// * [threadId] - 已发布的公开主题帖 CUID
@BuiltValue()
abstract class SendSystemNotificationDto implements Built<SendSystemNotificationDto, SendSystemNotificationDtoBuilder> {
  /// 通知正文
  @BuiltValueField(wireName: r'content')
  String get content;

  /// 兼容旧结构化数据。title 为可选的系统通知标题，1 至 60 个字符
  @BuiltValueField(wireName: r'payload')
  BuiltMap<String, JsonObject?>? get payload;

  /// 手动指定接收者，优先于条件筛选
  @BuiltValueField(wireName: r'recipientIds')
  BuiltList<String>? get recipientIds;

  /// 用户筛选条件（与接收者同时省略时全站广播）
  @BuiltValueField(wireName: r'conditions')
  UserConditionDto? get conditions;

  /// 已发布的公开主题帖 CUID
  @BuiltValueField(wireName: r'threadId')
  String? get threadId;

  SendSystemNotificationDto._();

  factory SendSystemNotificationDto([void updates(SendSystemNotificationDtoBuilder b)]) = _$SendSystemNotificationDto;

  @BuiltValueHook(initializeBuilder: true)
  static void _defaults(SendSystemNotificationDtoBuilder b) => b;

  @BuiltValueSerializer(custom: true)
  static Serializer<SendSystemNotificationDto> get serializer => _$SendSystemNotificationDtoSerializer();
}

class _$SendSystemNotificationDtoSerializer implements PrimitiveSerializer<SendSystemNotificationDto> {
  @override
  final Iterable<Type> types = const [SendSystemNotificationDto, _$SendSystemNotificationDto];

  @override
  final String wireName = r'SendSystemNotificationDto';

  Iterable<Object?> _serializeProperties(
    Serializers serializers,
    SendSystemNotificationDto object, {
    FullType specifiedType = FullType.unspecified,
  }) sync* {
    yield r'content';
    yield serializers.serialize(
      object.content,
      specifiedType: const FullType(String),
    );
    if (object.payload != null) {
      yield r'payload';
      yield serializers.serialize(
        object.payload,
        specifiedType: const FullType(BuiltMap, [FullType(String), FullType.nullable(JsonObject)]),
      );
    }
    if (object.recipientIds != null) {
      yield r'recipientIds';
      yield serializers.serialize(
        object.recipientIds,
        specifiedType: const FullType(BuiltList, [FullType(String)]),
      );
    }
    if (object.conditions != null) {
      yield r'conditions';
      yield serializers.serialize(
        object.conditions,
        specifiedType: const FullType(UserConditionDto),
      );
    }
    if (object.threadId != null) {
      yield r'threadId';
      yield serializers.serialize(
        object.threadId,
        specifiedType: const FullType(String),
      );
    }
  }

  @override
  Object serialize(
    Serializers serializers,
    SendSystemNotificationDto object, {
    FullType specifiedType = FullType.unspecified,
  }) {
    return _serializeProperties(serializers, object, specifiedType: specifiedType).toList();
  }

  void _deserializeProperties(
    Serializers serializers,
    Object serialized, {
    FullType specifiedType = FullType.unspecified,
    required List<Object?> serializedList,
    required SendSystemNotificationDtoBuilder result,
    required List<Object?> unhandled,
  }) {
    for (var i = 0; i < serializedList.length; i += 2) {
      final key = serializedList[i] as String;
      final value = serializedList[i + 1];
      switch (key) {
        case r'content':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType(String),
          ) as String;
          result.content = valueDes;
          break;
        case r'payload':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType(BuiltMap, [FullType(String), FullType.nullable(JsonObject)]),
          ) as BuiltMap<String, JsonObject?>;
          result.payload.replace(valueDes);
          break;
        case r'recipientIds':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType(BuiltList, [FullType(String)]),
          ) as BuiltList<String>;
          result.recipientIds.replace(valueDes);
          break;
        case r'conditions':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType(UserConditionDto),
          ) as UserConditionDto;
          result.conditions.replace(valueDes);
          break;
        case r'threadId':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType(String),
          ) as String;
          result.threadId = valueDes;
          break;
        default:
          unhandled.add(key);
          unhandled.add(value);
          break;
      }
    }
  }

  @override
  SendSystemNotificationDto deserialize(
    Serializers serializers,
    Object serialized, {
    FullType specifiedType = FullType.unspecified,
  }) {
    final result = SendSystemNotificationDtoBuilder();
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
