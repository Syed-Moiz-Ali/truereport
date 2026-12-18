class AppFailure implements Exception {
  const AppFailure({
    required this.code,
    required this.messageKey,
    this.traceId,
    this.statusCode,
    this.detail,
    this.retryAfter,
  });

  final String code;
  final String messageKey;
  final String? traceId;
  final int? statusCode;
  final String? detail;

  /// Server-requested wait before retrying (HTTP `Retry-After`), when sent.
  final Duration? retryAfter;

  @override
  String toString() => 'AppFailure(code: $code, messageKey: $messageKey)';
}
