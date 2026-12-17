// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'notification_campaign_preview201_response.dart';

// **************************************************************************
// BuiltValueGenerator
// **************************************************************************

const NotificationCampaignPreview201ResponseCodeEnum
_$notificationCampaignPreview201ResponseCodeEnum_number0 =
    const NotificationCampaignPreview201ResponseCodeEnum._('number0');
const NotificationCampaignPreview201ResponseCodeEnum
_$notificationCampaignPreview201ResponseCodeEnum_unknownDefaultOpenApi =
    const NotificationCampaignPreview201ResponseCodeEnum._(
      'unknownDefaultOpenApi',
    );

NotificationCampaignPreview201ResponseCodeEnum
_$notificationCampaignPreview201ResponseCodeEnumValueOf(String name) {
  switch (name) {
    case 'number0':
      return _$notificationCampaignPreview201ResponseCodeEnum_number0;
    case 'unknownDefaultOpenApi':
      return _$notificationCampaignPreview201ResponseCodeEnum_unknownDefaultOpenApi;
    default:
      return _$notificationCampaignPreview201ResponseCodeEnum_unknownDefaultOpenApi;
  }
}

final BuiltSet<NotificationCampaignPreview201ResponseCodeEnum>
_$notificationCampaignPreview201ResponseCodeEnumValues =
    BuiltSet<NotificationCampaignPreview201ResponseCodeEnum>(
      const <NotificationCampaignPreview201ResponseCodeEnum>[
        _$notificationCampaignPreview201ResponseCodeEnum_number0,
        _$notificationCampaignPreview201ResponseCodeEnum_unknownDefaultOpenApi,
      ],
    );

Serializer<NotificationCampaignPreview201ResponseCodeEnum>
_$notificationCampaignPreview201ResponseCodeEnumSerializer =
    _$NotificationCampaignPreview201ResponseCodeEnumSerializer();

class _$NotificationCampaignPreview201ResponseCodeEnumSerializer
    implements
        PrimitiveSerializer<NotificationCampaignPreview201ResponseCodeEnum> {
  static const Map<String, Object> _toWire = const <String, Object>{
    'number0': 0,
    'unknownDefaultOpenApi': 11184809,
  };
  static const Map<Object, String> _fromWire = const <Object, String>{
    0: 'number0',
    11184809: 'unknownDefaultOpenApi',
  };

  @override
  final Iterable<Type> types = const <Type>[
    NotificationCampaignPreview201ResponseCodeEnum,
  ];
  @override
  final String wireName = 'NotificationCampaignPreview201ResponseCodeEnum';

  @override
  Object serialize(
    Serializers serializers,
    NotificationCampaignPreview201ResponseCodeEnum object, {
    FullType specifiedType = FullType.unspecified,
  }) => _toWire[object.name] ?? object.name;

  @override
  NotificationCampaignPreview201ResponseCodeEnum deserialize(
    Serializers serializers,
    Object serialized, {
    FullType specifiedType = FullType.unspecified,
  }) => NotificationCampaignPreview201ResponseCodeEnum.valueOf(
    _fromWire[serialized] ?? (serialized is String ? serialized : ''),
  );
}

class _$NotificationCampaignPreview201Response
    extends NotificationCampaignPreview201Response {
  @override
  final AdminRecipientCountResponseDto data;
  @override
  final ApiSuccessEnvelopeCodeEnum code;
  @override
  final String message;

  factory _$NotificationCampaignPreview201Response([
    void Function(NotificationCampaignPreview201ResponseBuilder)? updates,
  ]) => (NotificationCampaignPreview201ResponseBuilder()..update(updates))
      ._build();

  _$NotificationCampaignPreview201Response._({
    required this.data,
    required this.code,
    required this.message,
  }) : super._();
  @override
  NotificationCampaignPreview201Response rebuild(
    void Function(NotificationCampaignPreview201ResponseBuilder) updates,
  ) => (toBuilder()..update(updates)).build();

  @override
  NotificationCampaignPreview201ResponseBuilder toBuilder() =>
      NotificationCampaignPreview201ResponseBuilder()..replace(this);

  @override
  bool operator ==(Object other) {
    if (identical(other, this)) return true;
    return other is NotificationCampaignPreview201Response &&
        data == other.data &&
        code == other.code &&
        message == other.message;
  }

  @override
  int get hashCode {
    var _$hash = 0;
    _$hash = $jc(_$hash, data.hashCode);
    _$hash = $jc(_$hash, code.hashCode);
    _$hash = $jc(_$hash, message.hashCode);
    _$hash = $jf(_$hash);
    return _$hash;
  }

  @override
  String toString() {
    return (newBuiltValueToStringHelper(
            r'NotificationCampaignPreview201Response',
          )
          ..add('data', data)
          ..add('code', code)
          ..add('message', message))
        .toString();
  }
}

class NotificationCampaignPreview201ResponseBuilder
    implements
        Builder<
          NotificationCampaignPreview201Response,
          NotificationCampaignPreview201ResponseBuilder
        >,
        ApiSuccessEnvelopeBuilder {
  _$NotificationCampaignPreview201Response? _$v;

  AdminRecipientCountResponseDtoBuilder? _data;
  AdminRecipientCountResponseDtoBuilder get data =>
      _$this._data ??= AdminRecipientCountResponseDtoBuilder();
  set data(covariant AdminRecipientCountResponseDtoBuilder? data) =>
      _$this._data = data;

  ApiSuccessEnvelopeCodeEnum? _code;
  ApiSuccessEnvelopeCodeEnum? get code => _$this._code;
  set code(covariant ApiSuccessEnvelopeCodeEnum? code) => _$this._code = code;

  String? _message;
  String? get message => _$this._message;
  set message(covariant String? message) => _$this._message = message;

  NotificationCampaignPreview201ResponseBuilder() {
    NotificationCampaignPreview201Response._defaults(this);
  }

  NotificationCampaignPreview201ResponseBuilder get _$this {
    final $v = _$v;
    if ($v != null) {
      _data = $v.data.toBuilder();
      _code = $v.code;
      _message = $v.message;
      _$v = null;
    }
    return this;
  }

  @override
  void replace(covariant NotificationCampaignPreview201Response other) {
    _$v = other as _$NotificationCampaignPreview201Response;
  }

  @override
  void update(
    void Function(NotificationCampaignPreview201ResponseBuilder)? updates,
  ) {
    if (updates != null) updates(this);
  }

  @override
  NotificationCampaignPreview201Response build() => _build();

  _$NotificationCampaignPreview201Response _build() {
    _$NotificationCampaignPreview201Response _$result;
    try {
      _$result =
          _$v ??
          _$NotificationCampaignPreview201Response._(
            data: data.build(),
            code: BuiltValueNullFieldError.checkNotNull(
              code,
              r'NotificationCampaignPreview201Response',
              'code',
            ),
            message: BuiltValueNullFieldError.checkNotNull(
              message,
              r'NotificationCampaignPreview201Response',
              'message',
            ),
          );
    } catch (_) {
      late String _$failedField;
      try {
        _$failedField = 'data';
        data.build();
      } catch (e) {
        throw BuiltValueNestedFieldError(
          r'NotificationCampaignPreview201Response',
          _$failedField,
          e.toString(),
        );
      }
      rethrow;
    }
    replace(_$result);
    return _$result;
  }
}

// ignore_for_file: deprecated_member_use_from_same_package,type=lint
