// lib/core/network/response_envelope.dart

// -----------------------------------------------------------------------------
// 🟢 CONFIG KEY: Trung tâm điều khiển Key của API
// -----------------------------------------------------------------------------
class _Keys {
  // 1. Core Keys
  static const String data = 'data';
  static const String message = 'message';
  static const String status = 'status'; // Hoặc 'code'

  // 2. Pagination Keys
  static const String total = 'total';
  static const String page = 'page';
  static const String limit = 'per_page';
  static const String totalPages = 'total_pages';
}

/// Đọc số nguyên chịu lỗi: server có thể trả `"200"` hay `42.0` thay vì `int`.
/// Giá trị không đọc được trả null thay vì ném `TypeError` lúc parse.
int? _readInt(Object? value) => switch (value) {
  final int v => v,
  final num v => v.toInt(),
  final String v => int.tryParse(v.trim()),
  _ => null,
};

/// ✉️ ENVELOPE (Phong bì đơn)
/// Cấu trúc: { "data": {...}, "message": "..." }
class Envelope<T> {
  final int? status;
  final String? message;
  final T? data;

  const Envelope({this.status, this.message, this.data});

  // Getter check success — null status = không xác định, không mặc định success
  bool get isSuccess => status != null && status! >= 200 && status! < 300;

  factory Envelope.fromJson(
    Map<String, dynamic> json,
    T Function(Object? json) fromJsonT,
  ) {
    return Envelope<T>(
      status: _readInt(json[_Keys.status]),
      message: json[_Keys.message] as String?,
      // ✅ Dart 3 Pattern Matching: Xử lý null safety cực gọn
      data: switch (json[_Keys.data]) {
        null => null,
        final Object data => fromJsonT(data),
      },
    );
  }
}

/// ✉️ LIST ENVELOPE (Phong bì danh sách)
/// Cấu trúc: { "data": [...], "page": 1, ... }
class ListEnvelope<T> {
  final int? status;
  final String? message;
  final List<T> data;

  // Metadata phân trang
  final int total;
  final int page;
  final int limit;
  final int totalPages;

  const ListEnvelope({
    this.status,
    this.message,
    this.data = const [],
    this.total = 0,
    this.page = 1,
    this.limit = 10,
    this.totalPages = 1,
  });

  factory ListEnvelope.fromJson(
    Map<String, dynamic> json,
    T Function(Object? json) fromJsonT,
  ) {
    // ✅ REFACTOR SAFETY: Dùng Pattern Matching để cast an toàn tuyệt đối.
    // Nếu json['data'] là List -> map nó.
    // Nếu là null hoặc bất cứ kiểu gì khác (Map, String...) -> trả về rỗng [].
    final items = switch (json[_Keys.data]) {
      final List<dynamic> list => list.map((e) => fromJsonT(e)).toList(),
      _ => <T>[],
    };

    return ListEnvelope<T>(
      status: _readInt(json[_Keys.status]),
      message: json[_Keys.message] as String?,
      data: items,

      // Metadata keys
      total: _readInt(json[_Keys.total]) ?? 0,
      page: _readInt(json[_Keys.page]) ?? 1,
      limit: _readInt(json[_Keys.limit]) ?? 10,
      totalPages: _readInt(json[_Keys.totalPages]) ?? 1,
    );
  }
}
