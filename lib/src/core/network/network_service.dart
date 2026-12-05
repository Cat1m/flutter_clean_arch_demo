// lib/src/core/network/network_service.dart

import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:injectable/injectable.dart';
import 'package:rxdart/rxdart.dart';

/// Service theo dõi trạng thái kết nối mạng.
///
/// Phối hợp 2 nguồn tín hiệu:
/// - **connectivity_plus**: phát hiện mất kết nối transport (tắt WiFi/Mobile)
///   → phản hồi tức thì, nhưng không biết internet thực sự hoạt động hay không.
/// - **Dio request thực tế**: khi request fail ([reportConnectionFailure]) hoặc
///   thành công ([reportConnectionSuccess]) → xác nhận chính xác 100%.
///
/// ```
/// connectivity_plus  ──► None → offline ngay
///                    ──► WiFi/Mobile → "có thể online" (chưa chắc)
/// Dio ErrorInterceptor ──► lỗi kết nối → offline, chặn request trong 5s
///                      ──► hết 5s → cho 1 request đi thử (half-open)
/// Dio onResponse       ──► OK → online (chính xác)
/// ```
@lazySingleton
class NetworkService {
  final Connectivity _connectivity;

  /// Nguồn thời gian, thay được trong test để không phải chờ thật.
  final DateTime Function() _clock;

  /// BehaviorSubject "nhớ" giá trị cuối cùng.
  /// Seed = true (lạc quan: giả sử online cho đến khi biết ngược lại).
  final BehaviorSubject<bool> _networkSubject = BehaviorSubject.seeded(true);

  late final StreamSubscription<List<ConnectivityResult>> _connectivitySub;

  /// Thời gian chặn request sau một lỗi kết nối, trước khi cho 1 request đi thử.
  static const openWindow = Duration(seconds: 5);

  /// connectivity_plus báo không có WiFi/Mobile: chặn cho tới khi nó báo lại.
  bool _transportDown = false;

  /// Hết mốc này thì cho 1 request đi thử (half-open). Null khi đang online.
  DateTime? _openUntil;

  /// Tăng mỗi lần trạng thái được cập nhật. Lời gọi `checkConnectivity()` nhớ
  /// giá trị lúc bắt đầu; về muộn mà đã có tin mới hơn thì bỏ kết quả cũ.
  int _version = 0;

  /// Stream phát ra `true` (online) hoặc `false` (offline).
  /// [distinct] lọc duplicate → listener chỉ nhận khi trạng thái thay đổi.
  /// BehaviorSubject phát giá trị cuối ngay cho listener mới.
  Stream<bool> get isOnlineStream => _networkSubject.stream.distinct();

  /// Trạng thái đã biết cuối cùng (đồng bộ, không tốn async).
  bool get lastKnownStatus => _networkSubject.value;

  NetworkService(Connectivity connectivity) : this.withClock(connectivity);

  @visibleForTesting
  NetworkService.withClock(
    this._connectivity, {
    DateTime Function() clock = DateTime.now,
  }) : _clock = clock {
    // Kiểm tra trạng thái thực tế ngay lập tức
    unawaited(_checkConnectivity());

    // Lắng nghe các thay đổi transport trong tương lai
    _connectivitySub = _connectivity.onConnectivityChanged.listen(
      _updateFromConnectivity,
    );
  }

  /// Cập nhật từ connectivity_plus event.
  ///
  /// Chỉ tin tưởng khi báo [ConnectivityResult.none] (chắc chắn offline).
  /// Khi báo WiFi/Mobile → set online, nhưng Dio sẽ correct lại nếu
  /// internet thực tế không hoạt động (captive portal, router mất WAN).
  void _updateFromConnectivity(List<ConnectivityResult> results) {
    _version++;
    _transportDown = results.contains(ConnectivityResult.none);
    if (!_transportDown) _openUntil = null;
    _networkSubject.add(!_transportDown);
  }

  /// Quyết định request có được gửi đi không (circuit breaker).
  ///
  /// Sau [reportConnectionFailure], chặn trong [openWindow]; hết window thì
  /// cho đúng 1 request đi thử và chặn các request khác thêm một window nữa,
  /// để app tự phục hồi khi mạng có lại mà connectivity_plus không báo gì.
  bool allowRequest() {
    if (_networkSubject.value) return true;
    if (_transportDown) return false;

    final now = _clock();
    final openUntil = _openUntil;
    if (openUntil != null && now.isBefore(openUntil)) return false;

    _openUntil = now.add(openWindow);
    return true;
  }

  // ---------------------------------------------------------------------------
  // Được gọi bởi ErrorInterceptor / Dio interceptor chain
  // ---------------------------------------------------------------------------

  /// Gọi khi Dio không kết nối được tới server (không gọi khi timeout:
  /// timeout là server chậm, không phải mất mạng).
  void reportConnectionFailure() {
    _version++;
    _openUntil = _clock().add(openWindow);
    _networkSubject.add(false);
  }

  /// Gọi khi Dio request thành công (onResponse).
  /// → Chắc chắn online. Chỉ emit nếu đang offline để tránh spam.
  void reportConnectionSuccess() {
    _version++;
    _openUntil = null;
    if (!_networkSubject.value) {
      _networkSubject.add(true);
    }
  }

  /// Check trạng thái hiện tại một cách chủ động (bất đồng bộ).
  Future<bool> get isOnline async {
    await _checkConnectivity();
    return _networkSubject.value;
  }

  /// Hỏi connectivity_plus; chỉ áp dụng kết quả nếu trong lúc chờ không có
  /// tín hiệu nào mới hơn (event transport, request thành công/thất bại).
  Future<void> _checkConnectivity() async {
    final startedAt = _version;
    final results = await _connectivity.checkConnectivity();
    if (_version == startedAt) _updateFromConnectivity(results);
  }

  @disposeMethod
  void dispose() {
    unawaited(_connectivitySub.cancel());
    unawaited(_networkSubject.close());
  }
}
