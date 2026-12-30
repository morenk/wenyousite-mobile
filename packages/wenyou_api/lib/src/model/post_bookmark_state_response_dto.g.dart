// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'post_bookmark_state_response_dto.dart';

// **************************************************************************
// BuiltValueGenerator
// **************************************************************************

class _$PostBookmarkStateResponseDto extends PostBookmarkStateResponseDto {
  @override
  final String postId;
  @override
  final bool isBookmarked;

  factory _$PostBookmarkStateResponseDto([
    void Function(PostBookmarkStateResponseDtoBuilder)? updates,
  ]) => (PostBookmarkStateResponseDtoBuilder()..update(updates))._build();

  _$PostBookmarkStateResponseDto._({
    required this.postId,
    required this.isBookmarked,
  }) : super._();
  @override
  PostBookmarkStateResponseDto rebuild(
    void Function(PostBookmarkStateResponseDtoBuilder) updates,
  ) => (toBuilder()..update(updates)).build();

  @override
  PostBookmarkStateResponseDtoBuilder toBuilder() =>
      PostBookmarkStateResponseDtoBuilder()..replace(this);

  @override
  bool operator ==(Object other) {
    if (identical(other, this)) return true;
    return other is PostBookmarkStateResponseDto &&
        postId == other.postId &&
        isBookmarked == other.isBookmarked;
  }

  @override
  int get hashCode {
    var _$hash = 0;
    _$hash = $jc(_$hash, postId.hashCode);
    _$hash = $jc(_$hash, isBookmarked.hashCode);
    _$hash = $jf(_$hash);
    return _$hash;
  }

  @override
  String toString() {
    return (newBuiltValueToStringHelper(r'PostBookmarkStateResponseDto')
          ..add('postId', postId)
          ..add('isBookmarked', isBookmarked))
        .toString();
  }
}

class PostBookmarkStateResponseDtoBuilder
    implements
        Builder<
          PostBookmarkStateResponseDto,
          PostBookmarkStateResponseDtoBuilder
        > {
  _$PostBookmarkStateResponseDto? _$v;

  String? _postId;
  String? get postId => _$this._postId;
  set postId(String? postId) => _$this._postId = postId;

  bool? _isBookmarked;
  bool? get isBookmarked => _$this._isBookmarked;
  set isBookmarked(bool? isBookmarked) => _$this._isBookmarked = isBookmarked;

  PostBookmarkStateResponseDtoBuilder() {
    PostBookmarkStateResponseDto._defaults(this);
  }

  PostBookmarkStateResponseDtoBuilder get _$this {
    final $v = _$v;
    if ($v != null) {
      _postId = $v.postId;
      _isBookmarked = $v.isBookmarked;
      _$v = null;
    }
    return this;
  }

  @override
  void replace(PostBookmarkStateResponseDto other) {
    _$v = other as _$PostBookmarkStateResponseDto;
  }

  @override
  void update(void Function(PostBookmarkStateResponseDtoBuilder)? updates) {
    if (updates != null) updates(this);
  }

  @override
  PostBookmarkStateResponseDto build() => _build();

  _$PostBookmarkStateResponseDto _build() {
    final _$result =
        _$v ??
        _$PostBookmarkStateResponseDto._(
          postId: BuiltValueNullFieldError.checkNotNull(
            postId,
            r'PostBookmarkStateResponseDto',
            'postId',
          ),
          isBookmarked: BuiltValueNullFieldError.checkNotNull(
            isBookmarked,
            r'PostBookmarkStateResponseDto',
            'isBookmarked',
          ),
        );
    replace(_$result);
    return _$result;
  }
}

// ignore_for_file: deprecated_member_use_from_same_package,type=lint
