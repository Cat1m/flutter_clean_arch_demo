import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import 'package:reqres_in/src/core/error/error_event.dart';
import 'package:reqres_in/src/core/error/error_event_service.dart';
import 'package:reqres_in/src/core/error/error_record.dart';
import 'package:reqres_in/src/core/error/error_state.dart';
import 'package:reqres_in/src/core/logging/app_logger.dart';
import 'package:reqres_in/src/core/network/failures.dart';

/// Singleton cubit quản lý error state toàn app.
///
/// Listen [ErrorEventService.errorStream], áp dụng dedup theo
/// [_dedupKey] trong [dedupWindow], rồi emit [ErrorState].
@singleton
class ErrorCubit extends Cubit<ErrorState> {
  final ErrorEventService _errorEventService;
  late final StreamSubscription<ErrorEvent> _subscription;

  /// Map lưu timestamp emit gần nhất theo key dedup ([_dedupKey]).
  /// Dùng cho dedup: cùng loại failure trong [dedupWindow] → bỏ qua.
  final Map<(Type, Object?), DateTime> _dedupMap = {};

  /// Khoảng thời gian dedup. Mặc định 3 giây.
  final Duration dedupWindow;

  /// Số bản ghi tối đa trong [history].
  static const historyLimit = 50;

  /// Bộ đệm vòng: thêm cuối, quá [historyLimit] thì bỏ bản cũ nhất.
  final ListQueue<ErrorRecord> _records = ListQueue();
  final ValueNotifier<List<ErrorRecord>> _history = ValueNotifier(const []);

  /// [historyLimit] event gần nhất (cũ → mới) kèm quyết định shown/deduped,
  /// cho trang debug. Là listenable riêng vì event bị dedup không đổi state.
  ValueListenable<List<ErrorRecord>> get history => _history;

  /// Constructor chính cho DI (Injectable).
  ErrorCubit(this._errorEventService)
    : dedupWindow = const Duration(seconds: 3),
      super(const ErrorIdle()) {
    _subscription = _errorEventService.errorStream.listen(_onErrorEvent);
  }

  /// Constructor cho testing — cho phép override [dedupWindow].
  @visibleForTesting
  ErrorCubit.withConfig(
    this._errorEventService, {
    this.dedupWindow = const Duration(seconds: 3),
  }) : super(const ErrorIdle()) {
    _subscription = _errorEventService.errorStream.listen(_onErrorEvent);
  }

  void _onErrorEvent(ErrorEvent event) {
    final key = _dedupKey(event.failure);
    final now = DateTime.now();

    // Dedup: cùng key trong dedupWindow → bỏ qua
    final lastEmit = _dedupMap[key];
    if (lastEmit != null && now.difference(lastEmit) < dedupWindow) {
      _record(event, ErrorOutcome.deduped);
      return;
    }

    _dedupMap[key] = now;
    _record(event, ErrorOutcome.shown);
    emit(ErrorReceived(event));
  }

  void _record(ErrorEvent event, ErrorOutcome outcome) {
    AppLogger.debug(
      '${outcome.name}: ${event.failure.runtimeType} '
      '(${event.severity.name}) từ ${event.source ?? 'không rõ'}',
      tag: 'ErrorBus',
    );
    _records.addLast(ErrorRecord(event, outcome));
    if (_records.length > historyLimit) _records.removeFirst();
    _history.value = List.unmodifiable(_records);
  }

  /// Key dedup: loại failure + chi tiết phân biệt cách UI báo lỗi, để timeout
  /// không nuốt "mất mạng" và 500 không nuốt 503. Record so sánh theo giá trị.
  static (Type, Object?) _dedupKey(Failure failure) => switch (failure) {
    ConnectionFailure(:final kind) => (ConnectionFailure, kind),
    _ => (failure.runtimeType, failure.statusCode),
  };

  /// UI gọi sau khi đã show error (snackbar/dialog) để reset state.
  void dismiss() => emit(const ErrorIdle());

  @override
  Future<void> close() async {
    await _subscription.cancel();
    _history.dispose();
    return super.close();
  }
}
