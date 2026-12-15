// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'preview_notification_campaign_dto.dart';

// **************************************************************************
// BuiltValueGenerator
// **************************************************************************

const PreviewNotificationCampaignDtoRolesEnum
_$previewNotificationCampaignDtoRolesEnum_USER =
    const PreviewNotificationCampaignDtoRolesEnum._('USER');
const PreviewNotificationCampaignDtoRolesEnum
_$previewNotificationCampaignDtoRolesEnum_ADMIN =
    const PreviewNotificationCampaignDtoRolesEnum._('ADMIN');
const PreviewNotificationCampaignDtoRolesEnum
_$previewNotificationCampaignDtoRolesEnum_SUPER_ADMIN =
    const PreviewNotificationCampaignDtoRolesEnum._('SUPER_ADMIN');
const PreviewNotificationCampaignDtoRolesEnum
_$previewNotificationCampaignDtoRolesEnum_unknownDefaultOpenApi =
    const PreviewNotificationCampaignDtoRolesEnum._('unknownDefaultOpenApi');

PreviewNotificationCampaignDtoRolesEnum
_$previewNotificationCampaignDtoRolesEnumValueOf(String name) {
  switch (name) {
    case 'USER':
      return _$previewNotificationCampaignDtoRolesEnum_USER;
    case 'ADMIN':
      return _$previewNotificationCampaignDtoRolesEnum_ADMIN;
    case 'SUPER_ADMIN':
      return _$previewNotificationCampaignDtoRolesEnum_SUPER_ADMIN;
    case 'unknownDefaultOpenApi':
      return _$previewNotificationCampaignDtoRolesEnum_unknownDefaultOpenApi;
    default:
      return _$previewNotificationCampaignDtoRolesEnum_unknownDefaultOpenApi;
  }
}

final BuiltSet<PreviewNotificationCampaignDtoRolesEnum>
_$previewNotificationCampaignDtoRolesEnumValues =
    BuiltSet<PreviewNotificationCampaignDtoRolesEnum>(
      const <PreviewNotificationCampaignDtoRolesEnum>[
        _$previewNotificationCampaignDtoRolesEnum_USER,
        _$previewNotificationCampaignDtoRolesEnum_ADMIN,
        _$previewNotificationCampaignDtoRolesEnum_SUPER_ADMIN,
        _$previewNotificationCampaignDtoRolesEnum_unknownDefaultOpenApi,
      ],
    );

const PreviewNotificationCampaignDtoDestinationTypeEnum
_$previewNotificationCampaignDtoDestinationTypeEnum_THREAD =
    const PreviewNotificationCampaignDtoDestinationTypeEnum._('THREAD');
const PreviewNotificationCampaignDtoDestinationTypeEnum
_$previewNotificationCampaignDtoDestinationTypeEnum_unknownDefaultOpenApi =
    const PreviewNotificationCampaignDtoDestinationTypeEnum._(
      'unknownDefaultOpenApi',
    );

PreviewNotificationCampaignDtoDestinationTypeEnum
_$previewNotificationCampaignDtoDestinationTypeEnumValueOf(String name) {
  switch (name) {
    case 'THREAD':
      return _$previewNotificationCampaignDtoDestinationTypeEnum_THREAD;
    case 'unknownDefaultOpenApi':
      return _$previewNotificationCampaignDtoDestinationTypeEnum_unknownDefaultOpenApi;
    default:
      return _$previewNotificationCampaignDtoDestinationTypeEnum_unknownDefaultOpenApi;
  }
}

final BuiltSet<PreviewNotificationCampaignDtoDestinationTypeEnum>
_$previewNotificationCampaignDtoDestinationTypeEnumValues =
    BuiltSet<PreviewNotificationCampaignDtoDestinationTypeEnum>(const <
      PreviewNotificationCampaignDtoDestinationTypeEnum
    >[
      _$previewNotificationCampaignDtoDestinationTypeEnum_THREAD,
      _$previewNotificationCampaignDtoDestinationTypeEnum_unknownDefaultOpenApi,
    ]);

Serializer<PreviewNotificationCampaignDtoRolesEnum>
_$previewNotificationCampaignDtoRolesEnumSerializer =
    _$PreviewNotificationCampaignDtoRolesEnumSerializer();
Serializer<PreviewNotificationCampaignDtoDestinationTypeEnum>
_$previewNotificationCampaignDtoDestinationTypeEnumSerializer =
    _$PreviewNotificationCampaignDtoDestinationTypeEnumSerializer();

class _$PreviewNotificationCampaignDtoRolesEnumSerializer
    implements PrimitiveSerializer<PreviewNotificationCampaignDtoRolesEnum> {
  static const Map<String, Object> _toWire = const <String, Object>{
    'USER': 'USER',
    'ADMIN': 'ADMIN',
    'SUPER_ADMIN': 'SUPER_ADMIN',
    'unknownDefaultOpenApi': 'unknown_default_open_api',
  };
  static const Map<Object, String> _fromWire = const <Object, String>{
    'USER': 'USER',
    'ADMIN': 'ADMIN',
    'SUPER_ADMIN': 'SUPER_ADMIN',
    'unknown_default_open_api': 'unknownDefaultOpenApi',
  };

  @override
  final Iterable<Type> types = const <Type>[
    PreviewNotificationCampaignDtoRolesEnum,
  ];
  @override
  final String wireName = 'PreviewNotificationCampaignDtoRolesEnum';

  @override
  Object serialize(
    Serializers serializers,
    PreviewNotificationCampaignDtoRolesEnum object, {
    FullType specifiedType = FullType.unspecified,
  }) => _toWire[object.name] ?? object.name;

  @override
  PreviewNotificationCampaignDtoRolesEnum deserialize(
    Serializers serializers,
    Object serialized, {
    FullType specifiedType = FullType.unspecified,
  }) => PreviewNotificationCampaignDtoRolesEnum.valueOf(
    _fromWire[serialized] ?? (serialized is String ? serialized : ''),
  );
}

class _$PreviewNotificationCampaignDtoDestinationTypeEnumSerializer
    implements
        PrimitiveSerializer<PreviewNotificationCampaignDtoDestinationTypeEnum> {
  static const Map<String, Object> _toWire = const <String, Object>{
    'THREAD': 'THREAD',
    'unknownDefaultOpenApi': 'unknown_default_open_api',
  };
  static const Map<Object, String> _fromWire = const <Object, String>{
    'THREAD': 'THREAD',
    'unknown_default_open_api': 'unknownDefaultOpenApi',
  };

  @override
  final Iterable<Type> types = const <Type>[
    PreviewNotificationCampaignDtoDestinationTypeEnum,
  ];
  @override
  final String wireName = 'PreviewNotificationCampaignDtoDestinationTypeEnum';

  @override
  Object serialize(
    Serializers serializers,
    PreviewNotificationCampaignDtoDestinationTypeEnum object, {
    FullType specifiedType = FullType.unspecified,
  }) => _toWire[object.name] ?? object.name;

  @override
  PreviewNotificationCampaignDtoDestinationTypeEnum deserialize(
    Serializers serializers,
    Object serialized, {
    FullType specifiedType = FullType.unspecified,
  }) => PreviewNotificationCampaignDtoDestinationTypeEnum.valueOf(
    _fromWire[serialized] ?? (serialized is String ? serialized : ''),
  );
}

class _$PreviewNotificationCampaignDto extends PreviewNotificationCampaignDto {
  @override
  final BuiltList<PreviewNotificationCampaignDtoRolesEnum>? roles;
  @override
  final PreviewNotificationCampaignDtoDestinationTypeEnum? destinationType;
  @override
  final String? destinationId;

  factory _$PreviewNotificationCampaignDto([
    void Function(PreviewNotificationCampaignDtoBuilder)? updates,
  ]) => (PreviewNotificationCampaignDtoBuilder()..update(updates))._build();

  _$PreviewNotificationCampaignDto._({
    this.roles,
    this.destinationType,
    this.destinationId,
  }) : super._();
  @override
  PreviewNotificationCampaignDto rebuild(
    void Function(PreviewNotificationCampaignDtoBuilder) updates,
  ) => (toBuilder()..update(updates)).build();

  @override
  PreviewNotificationCampaignDtoBuilder toBuilder() =>
      PreviewNotificationCampaignDtoBuilder()..replace(this);

  @override
  bool operator ==(Object other) {
    if (identical(other, this)) return true;
    return other is PreviewNotificationCampaignDto &&
        roles == other.roles &&
        destinationType == other.destinationType &&
        destinationId == other.destinationId;
  }

  @override
  int get hashCode {
    var _$hash = 0;
    _$hash = $jc(_$hash, roles.hashCode);
    _$hash = $jc(_$hash, destinationType.hashCode);
    _$hash = $jc(_$hash, destinationId.hashCode);
    _$hash = $jf(_$hash);
    return _$hash;
  }

  @override
  String toString() {
    return (newBuiltValueToStringHelper(r'PreviewNotificationCampaignDto')
          ..add('roles', roles)
          ..add('destinationType', destinationType)
          ..add('destinationId', destinationId))
        .toString();
  }
}

class PreviewNotificationCampaignDtoBuilder
    implements
        Builder<
          PreviewNotificationCampaignDto,
          PreviewNotificationCampaignDtoBuilder
        > {
  _$PreviewNotificationCampaignDto? _$v;

  ListBuilder<PreviewNotificationCampaignDtoRolesEnum>? _roles;
  ListBuilder<PreviewNotificationCampaignDtoRolesEnum> get roles =>
      _$this._roles ??= ListBuilder<PreviewNotificationCampaignDtoRolesEnum>();
  set roles(ListBuilder<PreviewNotificationCampaignDtoRolesEnum>? roles) =>
      _$this._roles = roles;

  PreviewNotificationCampaignDtoDestinationTypeEnum? _destinationType;
  PreviewNotificationCampaignDtoDestinationTypeEnum? get destinationType =>
      _$this._destinationType;
  set destinationType(
    PreviewNotificationCampaignDtoDestinationTypeEnum? destinationType,
  ) => _$this._destinationType = destinationType;

  String? _destinationId;
  String? get destinationId => _$this._destinationId;
  set destinationId(String? destinationId) =>
      _$this._destinationId = destinationId;

  PreviewNotificationCampaignDtoBuilder() {
    PreviewNotificationCampaignDto._defaults(this);
  }

  PreviewNotificationCampaignDtoBuilder get _$this {
    final $v = _$v;
    if ($v != null) {
      _roles = $v.roles?.toBuilder();
      _destinationType = $v.destinationType;
      _destinationId = $v.destinationId;
      _$v = null;
    }
    return this;
  }

  @override
  void replace(PreviewNotificationCampaignDto other) {
    _$v = other as _$PreviewNotificationCampaignDto;
  }

  @override
  void update(void Function(PreviewNotificationCampaignDtoBuilder)? updates) {
    if (updates != null) updates(this);
  }

  @override
  PreviewNotificationCampaignDto build() => _build();

  _$PreviewNotificationCampaignDto _build() {
    _$PreviewNotificationCampaignDto _$result;
    try {
      _$result =
          _$v ??
          _$PreviewNotificationCampaignDto._(
            roles: _roles?.build(),
            destinationType: destinationType,
            destinationId: destinationId,
          );
    } catch (_) {
      late String _$failedField;
      try {
        _$failedField = 'roles';
        _roles?.build();
      } catch (e) {
        throw BuiltValueNestedFieldError(
          r'PreviewNotificationCampaignDto',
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
