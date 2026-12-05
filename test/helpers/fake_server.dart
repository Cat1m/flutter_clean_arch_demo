import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

/// Server giả cho Dio: mỗi path trả về một kết quả soạn sẵn, không cần mạng thật.
///
/// Gắn vào Dio bằng `dio.httpClientAdapter = FakeServer()`; chuỗi interceptor
/// của Dio vẫn chạy thật, chỉ tầng HTTP bị thay.
class FakeServer implements HttpClientAdapter {
  final Map<String, Object Function(RequestOptions)> routes = {};
  final List<RequestOptions> requests = [];

  /// Header thêm vào response của từng path (vd `Retry-After`).
  final Map<String, Map<String, List<String>>> responseHeaders = {};

  /// Trả response JSON với [status] cho [path].
  void reply(String path, int status, [Object body = const {}]) =>
      routes[path] = (_) => (status, body);

  /// Trả response tuỳ theo request (vd kiểm header Authorization).
  void replyWith(String path, (int, Object) Function(RequestOptions) answer) =>
      routes[path] = answer;

  /// Làm [path] lỗi kết nối (không tới được server).
  void unreachable(String path) => routes[path] = (options) =>
      throw DioException.connectionError(
        requestOptions: options,
        reason: 'network unreachable',
      );

  /// Số request đã gửi tới [path].
  int count(String path) => requests.where((r) => r.path == path).length;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final (status, body) = routes[options.path]!(options) as (int, Object);
    return ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
        ...?responseHeaders[options.path],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
