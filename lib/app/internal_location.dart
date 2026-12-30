String sanitizeReturnLocation(String? value) {
  if (value == null || !value.startsWith('/') || value.startsWith('//')) {
    return '/home';
  }
  // 路由会解析转义字符并规整相对段，不能只检查原始字符串前缀。
  final uri = Uri.tryParse(value);
  if (uri == null || uri.hasAuthority || uri.hasScheme) return '/home';
  final List<String> segments;
  try {
    segments = uri.pathSegments;
    // 查询参数同样会在目标页解码。
    if (uri.hasQuery) Uri.decodeQueryComponent(uri.query);
  } on FormatException {
    return '/home';
  }
  final invalidSeparator = RegExp(r'[/\\\x00-\x1f]');
  if (segments.isEmpty ||
      segments.first.isEmpty ||
      segments.first.toLowerCase() == 'auth' ||
      segments.any(invalidSeparator.hasMatch)) {
    return '/home';
  }
  return uri.toString();
}
