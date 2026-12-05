import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import 'package:reqres_in/src/core/logging/app_logger.dart';
import 'package:reqres_in/src/core/network/network.dart';

class LoggerInterceptor extends Interceptor {
  // ✅ Cho phép config từ constructor thay vì hardcode
  final LogMode requestMode;
  final LogMode responseMode;
  final int maxLogLength;
  final bool enabled;
  final String logName;

  /// Nơi nhận từng dòng log; null thì đi qua [AppLogger]. Test thay để đọc log.
  final void Function(String line)? _sink;

  LoggerInterceptor({
    this.requestMode = LogMode.full,
    this.responseMode = LogMode.short,
    this.maxLogLength = 300,
    this.enabled = true,
    this.logName = 'Dio',
    @visibleForTesting void Function(String line)? log,
  }) : _sink = log;

  // ✅ Named constructors cho các use cases phổ biến
  LoggerInterceptor.production()
    : requestMode = LogMode.oneLine,
      responseMode = LogMode.oneLine,
      maxLogLength = 100,
      enabled = false,
      logName = 'Dio',
      _sink = null;

  LoggerInterceptor.development()
    : requestMode = LogMode.full,
      responseMode = LogMode.short,
      maxLogLength = 500,
      enabled = true,
      logName = 'Dio',
      _sink = null;

  LoggerInterceptor.debug()
    : requestMode = LogMode.full,
      responseMode = LogMode.full,
      maxLogLength = 0, // No limit
      enabled = true,
      logName = 'Dio',
      _sink = null;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    if (!enabled) return handler.next(options);

    // Lưu thời gian bắt đầu
    options.extra['start_time'] = DateTime.now().millisecondsSinceEpoch;

    if (requestMode == LogMode.oneLine) {
      _log('🚀 [REQ] ${options.method} ${_safeUri(options.uri)}');
    } else if (requestMode == LogMode.short) {
      _log('🚀 [REQ] ${options.method} ${_safeUri(options.uri)}');
      _logHeaders(options.headers, onlyToken: true);
      _logBody(options.data);
    } else if (requestMode == LogMode.full) {
      _log('🚀 [REQUEST] ${options.method} ${_safeUri(options.uri)}');
      _logHeaders(options.headers, onlyToken: false);
      _logQueryParameters(options.queryParameters);
      _logBody(options.data);
    }

    return handler.next(options);
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    if (!enabled) return handler.next(response);

    final startTime = response.requestOptions.extra['start_time'] as int?;
    final duration = startTime != null
        ? DateTime.now().millisecondsSinceEpoch - startTime
        : 0;

    final status = response.statusCode;
    final icon = (status != null && status >= 200 && status < 300) ? '✅' : '⚠️';
    final basicMsg =
        '$icon [RES] $status ${_safeUri(response.requestOptions.uri)} (${duration}ms)';

    if (responseMode == LogMode.oneLine) {
      _log(basicMsg);
    } else if (responseMode == LogMode.short) {
      _log(basicMsg);
      _logBody(response.data, limit: maxLogLength);
    } else if (responseMode == LogMode.full) {
      _log(basicMsg);
      _logResponseHeaders(response.headers);
      _logBody(response.data);
    }

    return handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    if (!enabled) return handler.next(err);

    final startTime = err.requestOptions.extra['start_time'] as int?;
    final duration = startTime != null
        ? DateTime.now().millisecondsSinceEpoch - startTime
        : 0;

    _log(
      '❌ [ERR] ${err.requestOptions.method} ${_safeUri(err.requestOptions.uri)} (${duration}ms)',
    );
    _log('Type: ${err.type.name}');
    _log('Message: ${err.message}');

    if (err.response != null && responseMode != LogMode.oneLine) {
      _log('Status: ${err.response?.statusCode}');
      _logBody(err.response?.data);
    }

    // ✅ Log stacktrace trong debug mode
    // ignore: unnecessary_null_comparison
    if (responseMode == LogMode.full && err.stackTrace != null) {
      _log('StackTrace: ${err.stackTrace}');
    }

    return handler.next(err);
  }

  // ---------------------------------------------------------------------------
  // 🛠️ HELPER FUNCTIONS
  // ---------------------------------------------------------------------------

  void _log(String message) {
    final sink = _sink;
    if (sink != null) return sink(message);
    AppLogger.debug(message, tag: logName);
  }

  void _logHeaders(Map<String, dynamic> headers, {required bool onlyToken}) {
    if (headers.isEmpty) return;

    if (onlyToken) {
      final authKeys = ['Authorization', 'authorization', 'auth-token'];
      for (final key in authKeys) {
        if (headers.containsKey(key)) {
          _log('🔑 Token: ${_maskValue(headers[key]?.toString() ?? '')}');
          return;
        }
      }
    } else {
      _log('📂 Headers:');
      const sensitiveKeys = {
        'authorization',
        'auth-token',
        'cookie',
        'set-cookie',
      };
      headers.forEach((key, value) {
        final display = sensitiveKeys.contains(key.toLowerCase())
            ? _maskValue(value.toString())
            : value;
        _log('  $key: $display');
      });
    }
  }

  String _maskValue(String value) {
    if (value.length > 20) {
      return '${value.substring(0, 10)}...${value.substring(value.length - 4)}';
    }
    return '***';
  }

  // ✅ Log query parameters
  void _logQueryParameters(Map<String, dynamic> params) {
    if (params.isEmpty) return;
    _log('🔍 Query Parameters: ${_redactSecrets(params)}');
  }

  // ✅ Log response headers
  void _logResponseHeaders(Headers headers) {
    if (headers.map.isEmpty) return;
    _log('📋 Response Headers:');
    headers.forEach((key, values) {
      _log('  $key: ${values.join(', ')}');
    });
  }

  void _logBody(dynamic data, {int? limit}) {
    if (data == null) return;

    final String prettyStr = _prettyJson(_redactSecrets(_toJsonValue(data)));

    if (limit != null && limit > 0 && prettyStr.length > limit) {
      final truncated = prettyStr.substring(0, limit);
      _log('📦 Body (Truncated): $truncated... [${prettyStr.length} chars]');
    } else {
      _log('📦 Body: $prettyStr');
    }
  }

  /// Đổi body sang Map/List/primitive để che được theo key. Object có
  /// `toJson` (DTO freezed) đi qua encode → decode; body không phải JSON
  /// (FormData, chuỗi urlencoded) giữ nguyên và **không được che**.
  Object? _toJsonValue(Object? data) {
    if (data == null || data is Map || data is List || data is num) {
      return data;
    }
    if (data is bool) return data;
    if (data is String) {
      try {
        return jsonDecode(data);
      } on FormatException {
        return data;
      }
    }
    try {
      return jsonDecode(jsonEncode(data));
    } on JsonUnsupportedObjectError {
      return data;
    }
  }

  /// URI với giá trị query nhạy cảm (vd `?token=`) đã che.
  Uri _safeUri(Uri uri) {
    if (uri.queryParameters.isEmpty) return uri;
    return uri.replace(
      queryParameters: {
        for (final MapEntry(:key, :value) in uri.queryParameters.entries)
          key: _isSensitiveKey(key) ? _redacted : value,
      },
    );
  }

  String _prettyJson(dynamic json) {
    if (json == null) return 'null';
    try {
      const encoder = JsonEncoder.withIndent('  ');
      return encoder.convert(json);
    } catch (e) {
      return json.toString();
    }
  }
}

const _redacted = '***';

/// Tên key (đã chuẩn hoá) có giá trị không được in ra log.
const _sensitiveKeys = {
  'password',
  'passwd',
  'pin',
  'otp',
  'token',
  'accesstoken',
  'refreshtoken',
  'idtoken',
  'secret',
  'clientsecret',
  'apikey',
  'authorization',
};

/// So **khớp nguyên key** sau khi bỏ hoa/thường, `_` và `-`: `refresh_token`
/// khớp nhưng `tokenType` thì không, để không che nhầm field vô hại.
bool _isSensitiveKey(String key) =>
    _sensitiveKeys.contains(key.toLowerCase().replaceAll(RegExp('[_-]'), ''));

/// Bản sao của [data] với giá trị của key nhạy cảm thay bằng `***`, duyệt
/// đệ quy qua Map/List. Không sửa [data] gốc (request vẫn gửi đúng dữ liệu).
Object? _redactSecrets(Object? data) => switch (data) {
  final Map<dynamic, dynamic> map => {
    for (final MapEntry(:key, :value) in map.entries)
      key: _isSensitiveKey('$key') ? _redacted : _redactSecrets(value),
  },
  final List<dynamic> list => [for (final item in list) _redactSecrets(item)],
  _ => data,
};
