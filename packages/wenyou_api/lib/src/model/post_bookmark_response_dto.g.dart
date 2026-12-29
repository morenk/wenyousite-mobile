// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'post_bookmark_response_dto.dart';

// **************************************************************************
// BuiltValueGenerator
// **************************************************************************

class _$PostBookmarkResponseDto extends PostBookmarkResponseDto {
  @override
  final String postId;
  @override
  final String threadId;
  @override
  final String subthreadId;
  @override
  final String threadTitle;
  @override
  final String subthreadTitle;
  @override
  final String? parentPostId;
  @override
  final num? floorNumber;
  @override
  final num? replyNumber;
  @override
  final String preview;
  @override
  final DateTime createdAt;

  factory _$PostBookmarkResponseDto([
    void Function(PostBookmarkResponseDtoBuilder)? updates,
  ]) => (PostBookmarkResponseDtoBuilder()..update(updates))._build();

  _$PostBookmarkResponseDto._({
    required this.postId,
    required this.threadId,
    required this.subthreadId,
    required this.threadTitle,
    required this.subthreadTitle,
    this.parentPostId,
    this.floorNumber,
    this.replyNumber,
    required this.preview,
    required this.createdAt,
  }) : super._();
  @override
  PostBookmarkResponseDto rebuild(
    void Function(PostBookmarkResponseDtoBuilder) updates,
  ) => (toBuilder()..update(updates)).build();

  @override
  PostBookmarkResponseDtoBuilder toBuilder() =>
      PostBookmarkResponseDtoBuilder()..replace(this);

  @override
  bool operator ==(Object other) {
    if (identical(other, this)) return true;
    return other is PostBookmarkResponseDto &&
        postId == other.postId &&
        threadId == other.threadId &&
        subthreadId == other.subthreadId &&
        threadTitle == other.threadTitle &&
        subthreadTitle == other.subthreadTitle &&
        parentPostId == other.parentPostId &&
        floorNumber == other.floorNumber &&
        replyNumber == other.replyNumber &&
        preview == other.preview &&
        createdAt == other.createdAt;
  }

  @override
  int get hashCode {
    var _$hash = 0;
    _$hash = $jc(_$hash, postId.hashCode);
    _$hash = $jc(_$hash, threadId.hashCode);
    _$hash = $jc(_$hash, subthreadId.hashCode);
    _$hash = $jc(_$hash, threadTitle.hashCode);
    _$hash = $jc(_$hash, subthreadTitle.hashCode);
    _$hash = $jc(_$hash, parentPostId.hashCode);
    _$hash = $jc(_$hash, floorNumber.hashCode);
    _$hash = $jc(_$hash, replyNumber.hashCode);
    _$hash = $jc(_$hash, preview.hashCode);
    _$hash = $jc(_$hash, createdAt.hashCode);
    _$hash = $jf(_$hash);
    return _$hash;
  }

  @override
  String toString() {
    return (newBuiltValueToStringHelper(r'PostBookmarkResponseDto')
          ..add('postId', postId)
          ..add('threadId', threadId)
          ..add('subthreadId', subthreadId)
          ..add('threadTitle', threadTitle)
          ..add('subthreadTitle', subthreadTitle)
          ..add('parentPostId', parentPostId)
          ..add('floorNumber', floorNumber)
          ..add('replyNumber', replyNumber)
          ..add('preview', preview)
          ..add('createdAt', createdAt))
        .toString();
  }
}

class PostBookmarkResponseDtoBuilder
    implements
        Builder<PostBookmarkResponseDto, PostBookmarkResponseDtoBuilder> {
  _$PostBookmarkResponseDto? _$v;

  String? _postId;
  String? get postId => _$this._postId;
  set postId(String? postId) => _$this._postId = postId;

  String? _threadId;
  String? get threadId => _$this._threadId;
  set threadId(String? threadId) => _$this._threadId = threadId;

  String? _subthreadId;
  String? get subthreadId => _$this._subthreadId;
  set subthreadId(String? subthreadId) => _$this._subthreadId = subthreadId;

  String? _threadTitle;
  String? get threadTitle => _$this._threadTitle;
  set threadTitle(String? threadTitle) => _$this._threadTitle = threadTitle;

  String? _subthreadTitle;
  String? get subthreadTitle => _$this._subthreadTitle;
  set subthreadTitle(String? subthreadTitle) =>
      _$this._subthreadTitle = subthreadTitle;

  String? _parentPostId;
  String? get parentPostId => _$this._parentPostId;
  set parentPostId(String? parentPostId) => _$this._parentPostId = parentPostId;

  num? _floorNumber;
  num? get floorNumber => _$this._floorNumber;
  set floorNumber(num? floorNumber) => _$this._floorNumber = floorNumber;

  num? _replyNumber;
  num? get replyNumber => _$this._replyNumber;
  set replyNumber(num? replyNumber) => _$this._replyNumber = replyNumber;

  String? _preview;
  String? get preview => _$this._preview;
  set preview(String? preview) => _$this._preview = preview;

  DateTime? _createdAt;
  DateTime? get createdAt => _$this._createdAt;
  set createdAt(DateTime? createdAt) => _$this._createdAt = createdAt;

  PostBookmarkResponseDtoBuilder() {
    PostBookmarkResponseDto._defaults(this);
  }

  PostBookmarkResponseDtoBuilder get _$this {
    final $v = _$v;
    if ($v != null) {
      _postId = $v.postId;
      _threadId = $v.threadId;
      _subthreadId = $v.subthreadId;
      _threadTitle = $v.threadTitle;
      _subthreadTitle = $v.subthreadTitle;
      _parentPostId = $v.parentPostId;
      _floorNumber = $v.floorNumber;
      _replyNumber = $v.replyNumber;
      _preview = $v.preview;
      _createdAt = $v.createdAt;
      _$v = null;
    }
    return this;
  }

  @override
  void replace(PostBookmarkResponseDto other) {
    _$v = other as _$PostBookmarkResponseDto;
  }

  @override
  void update(void Function(PostBookmarkResponseDtoBuilder)? updates) {
    if (updates != null) updates(this);
  }

  @override
  PostBookmarkResponseDto build() => _build();

  _$PostBookmarkResponseDto _build() {
    final _$result =
        _$v ??
        _$PostBookmarkResponseDto._(
          postId: BuiltValueNullFieldError.checkNotNull(
            postId,
            r'PostBookmarkResponseDto',
            'postId',
          ),
          threadId: BuiltValueNullFieldError.checkNotNull(
            threadId,
            r'PostBookmarkResponseDto',
            'threadId',
          ),
          subthreadId: BuiltValueNullFieldError.checkNotNull(
            subthreadId,
            r'PostBookmarkResponseDto',
            'subthreadId',
          ),
          threadTitle: BuiltValueNullFieldError.checkNotNull(
            threadTitle,
            r'PostBookmarkResponseDto',
            'threadTitle',
          ),
          subthreadTitle: BuiltValueNullFieldError.checkNotNull(
            subthreadTitle,
            r'PostBookmarkResponseDto',
            'subthreadTitle',
          ),
          parentPostId: parentPostId,
          floorNumber: floorNumber,
          replyNumber: replyNumber,
          preview: BuiltValueNullFieldError.checkNotNull(
            preview,
            r'PostBookmarkResponseDto',
            'preview',
          ),
          createdAt: BuiltValueNullFieldError.checkNotNull(
            createdAt,
            r'PostBookmarkResponseDto',
            'createdAt',
          ),
        );
    replace(_$result);
    return _$result;
  }
}

// ignore_for_file: deprecated_member_use_from_same_package,type=lint
