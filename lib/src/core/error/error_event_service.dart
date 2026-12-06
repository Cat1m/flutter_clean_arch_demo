import 'dart:async';

import 'package:injectable/injectable.dart';

import 'package:reqres_in/src/core/error/error_event.dart';
import 'package:reqres_in/src/core/logging/app_logger.dart';

/// Singleton stream broadcast bus cho error events toàn app.
///
/// Bất kỳ layer nào (Interceptor, Cubit, Repository) đều có thể
/// emit [ErrorEvent] lên bus này. [ErrorCubit] listen và xử lý.
@lazySingleton
class ErrorEventService {
  final StreamController<ErrorEvent> _controller =
      StreamController<ErrorEvent>.broadcast();

  /// Stream để [ErrorCubit] subscribe.
  Stream<ErrorEvent> get errorStream => _controller.stream;

  /// Emit một error event lên bus. Trả `false` (và log cảnh báo) khi không ai
  /// nghe: broadcast stream không buffer nên event đó mất hẳn. Chỉ bắt được khi
  /// bus không có listener nào — có LoginCubit nghe mà ErrorCubit chưa tạo thì
  /// vẫn trả `true`.
  bool emit(ErrorEvent event) {
    if (_controller.isClosed) return false;
    if (!_controller.hasListener) {
      AppLogger.warning(
        'Bỏ event vì chưa có listener: ${event.failure.runtimeType} '
        '(${event.severity.name}) từ ${event.source ?? 'không rõ'}',
        tag: 'ErrorBus',
      );
      return false;
    }
    _controller.add(event);
    return true;
  }

  @disposeMethod
  void dispose() {
    unawaited(_controller.close());
  }
}
