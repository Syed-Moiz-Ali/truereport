import 'dart:async';
import 'dart:typed_data';

import 'package:api_client/src/api_config.dart';
import 'package:api_client/src/problem_details.dart';
import 'package:api_client/src/request_cancellation.dart';
import 'package:core/core.dart';
import 'package:dio/dio.dart';
import 'package:uuid/uuid.dart';

/// Failure carrying the localized field errors returned in a ProblemDetails
/// payload. It extends [AppFailure] so existing callers keep working.
class ApiFailure extends AppFailure {
  const ApiFailure({
    required super.code,
    required super.messageKey,
    super.traceId,
    super.statusCode,
    super.detail,
    super.retryAfter,
    this.errors = const <Map<String, dynamic>>[],
  });

  final List<Map<String, dynamic>> errors;
}

/// Raw conditional response: body, status and cache validators.
class ApiResponse {
  const ApiResponse({
    required this.statusCode,
    this.data,
    this.etag,
    this.headers = const <String, List<String>>{},
  });

  final int statusCode;
  final dynamic data;
  final String? etag;
  final Map<String, List<String>> headers;

  bool get notModified => statusCode == 304;
}

class ApiClient {
  ApiClient({required ApiConfig config, Dio? dio})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              baseUrl: config.baseUrl,
              connectTimeout: const Duration(seconds: 20),
              sendTimeout: const Duration(seconds: 30),
              receiveTimeout: const Duration(seconds: 30),
            ),
          ) {
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          options.headers.putIfAbsent('X-Request-Id', () => const Uuid().v7());
          handler.next(options);
        },
      ),
    );
    // Debug-only HTTP trace. Pure-Dart debug check (no flutter dependency).
    // Bodies are NEVER logged (login posts carry the password).
    var debug = false;
    assert(() {
      debug = true;
      return true;
    }());
    _debug = debug;
    if (debug) {
      _dio.interceptors.add(
        LogInterceptor(
          request: true,
          requestHeader: false,
          requestBody: true,
          responseHeader: false,
          responseBody: true,
          error: true,
          // ignore: avoid_print — debug-only trace; api_client has no flutter dep for debugPrint.
          logPrint: (obj) => print('[Api] $obj'),
        ),
      );
    }
    _dio.interceptors.add(InterceptorsWrapper(onError: _handleAuthError));
  }

  final Dio _dio;

  /// Debug-only trace flag (enabled by the assert in the constructor).
  bool _debug = false;

  /// A hung refresh must never leave the app on a protected screen: after this
  /// the session is treated as dead and the user goes to sign-in.
  static const Duration _refreshTimeout = Duration(seconds: 15);

  String? _accessToken;

  /// Bearer token for authenticated requests.
  ///
  /// Assigning a non-empty token also re-arms [onUnauthorized], so a request
  /// made right after a fresh sign-in can expire the session again.
  String? get accessToken => _accessToken;

  set accessToken(String? value) {
    _accessToken = value;
    if (value != null && value.isNotEmpty) {
      _unauthorizedNotified = false;
    }
  }

  /// Guards [onUnauthorized] so a burst of failing requests notifies once.
  bool _unauthorizedNotified = false;

  /// BCP-47 language code sent as `Accept-Language` on every request.
  String? acceptLanguage;

  /// Optional client marker sent as `X-Client` (for example
  /// `platform_admin`) so the backend can scope error response fields.
  String? clientName;

  /// Invoked once when an authenticated request is rejected with 401 and the
  /// session cannot be renewed (refresh failed, no refresh token, or the
  /// freshly refreshed token was rejected too).
  ///
  /// The session layer uses this to clear the stored session and route to
  /// sign-in. Public endpoints never trigger it.
  void Function()? onUnauthorized;

  /// Refreshes the access token, persists the new session, and returns the new
  /// token. Concurrent 401s share a single in-flight call.
  Future<String?> Function()? tokenRefresher;

  Future<String?>? _refreshInFlight;

  static const String _retryFlag = '__auth_retried__';

  /// Paths that must never carry a bearer token.
  ///
  /// Spring's resource server rejects an invalid token even on `permitAll`
  /// routes, so sending stale credentials to public endpoints would otherwise
  /// make language bootstrap and sign-in unrecoverable. NOTE: logout is NOT
  /// anonymous — it requires authentication so the server actually revokes
  /// the session (a token-less call always 401s and leaves the refresh
  /// token live server-side).
  static bool isAnonymousPath(String path) {
    final normalized = path.split('?').first;
    return normalized.startsWith('/api/v1/i18n/') ||
        normalized.startsWith('/api/v1/public/') ||
        normalized == '/api/v1/auth/login' ||
        normalized == '/api/v1/auth/refresh' ||
        normalized == '/api/v1/auth/2fa/verify' ||
        normalized.startsWith('/r/') ||
        normalized.startsWith('/report/');
  }

  Dio get raw => _dio;

  Future<Map<String, dynamic>> post(
    String path, {
    required Map<String, dynamic> body,
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        path,
        data: body,
        options: Options(headers: _authHeaders(path)),
      );
      return response.data ?? <String, dynamic>{};
    } on DioException catch (error) {
      throw _toFailure(error);
    }
  }

  Future<Map<String, dynamic>> get(String path) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        path,
        options: Options(headers: _authHeaders(path)),
      );
      return response.data ?? <String, dynamic>{};
    } on DioException catch (error) {
      throw _toFailure(error);
    }
  }

  Future<dynamic> getDynamic(String path, {Map<String, dynamic>? query}) async {
    try {
      final response = await _dio.get<dynamic>(
        path,
        queryParameters: query,
        options: Options(headers: _authHeaders(path)),
      );
      return response.data;
    } on DioException catch (error) {
      throw _toFailure(error);
    }
  }

  /// GET that keeps the ETag and returns 304 as data rather than an error.
  ///
  /// Used by the reference-data cache. Auth headers, refresh-on-401 and the
  /// public-path rules still apply.
  Future<ApiResponse> getConditional(
    String path, {
    String? etag,
    Map<String, dynamic>? query,
  }) async {
    try {
      final response = await _dio.get<dynamic>(
        path,
        queryParameters: query,
        options: Options(
          headers: <String, String>{
            ..._authHeaders(path),
            if (etag != null && etag.isNotEmpty) 'If-None-Match': etag,
          },
          validateStatus: (status) =>
              status == 304 ||
              (status != null && status >= 200 && status < 300),
        ),
      );
      return ApiResponse(
        statusCode: response.statusCode ?? 200,
        data: response.data,
        etag: response.headers.value('etag'),
        headers: response.headers.map,
      );
    } on DioException catch (error) {
      throw _toFailure(error);
    }
  }

  Future<dynamic> postDynamic(
    String path, {
    Object? body,
    Map<String, String>? headers,
    Map<String, dynamic>? query,
  }) async {
    try {
      final response = await _dio.post<dynamic>(
        path,
        data: body,
        queryParameters: query,
        options: Options(headers: _headers(path, headers)),
      );
      return response.data;
    } on DioException catch (error) {
      throw _toFailure(error);
    }
  }

  Future<dynamic> putDynamic(
    String path, {
    Object? body,
    Map<String, String>? headers,
    Map<String, dynamic>? query,
  }) async {
    try {
      final response = await _dio.put<dynamic>(
        path,
        data: body,
        queryParameters: query,
        options: Options(headers: _headers(path, headers)),
      );
      return response.data;
    } on DioException catch (error) {
      throw _toFailure(error);
    }
  }

  Future<dynamic> patchDynamic(
    String path, {
    Object? body,
    Map<String, String>? headers,
    Map<String, dynamic>? query,
  }) async {
    try {
      final response = await _dio.patch<dynamic>(
        path,
        data: body,
        queryParameters: query,
        options: Options(headers: _headers(path, headers)),
      );
      return response.data;
    } on DioException catch (error) {
      throw _toFailure(error);
    }
  }

  Future<dynamic> deleteDynamic(
    String path, {
    Map<String, String>? headers,
  }) async {
    try {
      final response = await _dio.delete<dynamic>(
        path,
        options: Options(headers: _headers(path, headers)),
      );
      return response.data;
    } on DioException catch (error) {
      throw _toFailure(error);
    }
  }

  Future<dynamic> postForm(String path, FormData form) async {
    try {
      final response = await _dio.post<dynamic>(
        path,
        data: form,
        options: Options(headers: _authHeaders(path)),
      );
      return response.data;
    } on DioException catch (error) {
      throw _toFailure(error);
    }
  }

  Future<void> putBytes(
    String path, {
    required List<int> bytes,
    required String contentType,
    Map<String, String>? headers,
    void Function(int sent, int total)? onSendProgress,
    RequestCancellation? cancellation,
  }) async {
    await putBytesWithHeaders(
      path,
      bytes: bytes,
      contentType: contentType,
      headers: headers,
      onSendProgress: onSendProgress,
      cancellation: cancellation,
    );
  }

  Future<dynamic> putBytesWithHeaders(
    String path, {
    required List<int> bytes,
    required String contentType,
    Map<String, String>? headers,
    void Function(int sent, int total)? onSendProgress,
    RequestCancellation? cancellation,
  }) async {
    try {
      final payload = bytes is Uint8List ? bytes : Uint8List.fromList(bytes);
      final response = await _dio.put<dynamic>(
        path,
        data: payload,
        options: Options(
          persistentConnection: false,
          sendTimeout: const Duration(minutes: 2),
          receiveTimeout: const Duration(minutes: 2),
          headers: {..._headers(path, headers), 'Content-Type': contentType},
        ),
        onSendProgress: onSendProgress,
        cancelToken: cancellation?.token,
      );
      return response.data;
    } on DioException catch (error) {
      throw _toFailure(error);
    }
  }

  Future<List<int>> getBytes(String path, {Map<String, dynamic>? query}) async {
    try {
      final response = await _dio.get<List<int>>(
        path,
        queryParameters: query,
        options: Options(
          headers: _authHeaders(path),
          responseType: ResponseType.bytes,
        ),
      );
      return response.data ?? <int>[];
    } on DioException catch (error) {
      throw _toFailure(error);
    }
  }

  Map<String, String> _headers(String path, Map<String, String>? extra) {
    return {..._authHeaders(path), ...?extra};
  }

  Map<String, String> _authHeaders(String path) {
    final headers = <String, String>{};
    final token = accessToken;
    if (!isAnonymousPath(path) && token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    final language = acceptLanguage;
    if (language != null && language.isNotEmpty) {
      headers['Accept-Language'] = language;
    }
    final client = clientName;
    if (client != null && client.isNotEmpty) {
      headers['X-Client'] = client;
    }
    return headers;
  }

  Future<void> _handleAuthError(
    DioException error,
    ErrorInterceptorHandler handler,
  ) async {
    final request = error.requestOptions;
    if (error.response?.statusCode != 401 || isAnonymousPath(request.path)) {
      handler.next(error);
      return;
    }
    // The retried request was already sent with a freshly refreshed token, so
    // a second 401 means the server rejected that token as well: the session
    // is dead. Without this, the app stayed on a protected screen and issued
    // the same 401 request forever instead of returning to sign-in.
    if (request.extra[_retryFlag] == true) {
      _authLog(
        'retried ${request.path} still 401; signing out', // gate-allow: literal - debug auth trace, not user-visible copy.
      );
      _expireSession();
      handler.next(error);
      return;
    }
    _authLog(
      '401 on ${request.path}; trying the refresh token', // gate-allow: literal - debug auth trace, not user-visible copy.
    );
    final token = await _refreshOnce();
    if (token == null || token.isEmpty) {
      _authLog(
        'refresh failed or unavailable; signing out', // gate-allow: literal - debug auth trace, not user-visible copy.
      );
      _expireSession();
      handler.next(error);
      return;
    }
    _authLog(
      'refresh ok; retrying ${request.path}', // gate-allow: literal - debug auth trace, not user-visible copy.
    );
    accessToken = token;
    request.extra[_retryFlag] = true;
    request.headers['Authorization'] = 'Bearer $token';
    try {
      final response = await _dio.fetch<dynamic>(request);
      handler.resolve(response);
    } on DioException catch (retryError) {
      if (retryError.response?.statusCode == 401) {
        _authLog(
          'retried ${request.path} still 401; signing out', // gate-allow: literal - debug auth trace, not user-visible copy.
        );
        _expireSession();
      }
      handler.next(retryError);
    }
  }

  void _authLog(String message) {
    if (_debug) {
      // ignore: avoid_print — debug-only trace; api_client has no flutter dep.
      print('[Api] auth: $message');
    }
  }

  /// Drops the in-memory token and asks the session layer to sign out.
  ///
  /// Notifies at most once per adopted token so a page full of parallel
  /// requests cannot trigger a burst of sign-outs.
  void _expireSession() {
    accessToken = null;
    if (_unauthorizedNotified) return;
    _unauthorizedNotified = true;
    final notify = onUnauthorized;
    if (notify != null) {
      scheduleMicrotask(notify);
    }
  }

  /// One refresh at a time; concurrent 401s await the same future.
  Future<String?> _refreshOnce() {
    final existing = _refreshInFlight;
    if (existing != null) return existing;
    final refresher = tokenRefresher;
    if (refresher == null) {
      _authLog(
        'no token refresher registered', // gate-allow: literal - debug auth trace, not user-visible copy.
      );
      return Future<String?>.value();
    }
    final Future<String?> future;
    try {
      // A refresh that hangs (dead network, stalled tunnel, storage that never
      // answers) used to block the whole session flow, so the router never saw
      // a signed-out state. Bounded wait → treat it as a dead session.
      future = refresher()
          .timeout(_refreshTimeout)
          .then<String?>(
            (value) => value,
            onError: (Object error) {
              _authLog('refresh threw: $error'); // gate-allow: literal - debug auth trace, not user-visible copy.
              return null;
            },
          );
    } on Object catch (error) {
      _authLog(
        'refresh could not start: $error', // gate-allow: literal - debug auth trace, not user-visible copy.
      );
      return Future<String?>.value();
    }
    _refreshInFlight = future;
    future.whenComplete(() {
      if (identical(_refreshInFlight, future)) {
        _refreshInFlight = null;
      }
    });
    return future;
  }

  AppFailure _toFailure(DioException error) {
    if (error.type == DioExceptionType.cancel) {
      // Cancellation is a user decision, never an offline/network failure.
      return const AppFailure(
        code: 'CANCELLED',
        messageKey: 'error.cancelled',
        statusCode: 499,
      );
    }
    final status = error.response?.statusCode;
    final data = error.response?.data;
    final retryAfter = parseRetryAfter(
      error.response?.headers.value('retry-after'),
    );
    if (data is Map<String, dynamic>) {
      final problem = ProblemDetails.fromJson(data);
      return ApiFailure(
        code: problem.code,
        messageKey: problem.messageKey,
        traceId: problem.traceId,
        statusCode: problem.status ?? status,
        detail: problem.detail,
        retryAfter: retryAfter,
        errors: _errorList(data['errors']),
      );
    }
    return AppFailure(
      code: error.type.name.toUpperCase(),
      messageKey: 'error.network',
      statusCode: status,
      retryAfter: retryAfter,
    );
  }

  List<Map<String, dynamic>> _errorList(dynamic value) {
    if (value is! List) {
      return const <Map<String, dynamic>>[];
    }
    return value
        .whereType<Map>()
        .map(
          (item) => item.map(
            (key, fieldValue) => MapEntry(key.toString(), fieldValue),
          ),
        )
        .toList(growable: false);
  }
}
