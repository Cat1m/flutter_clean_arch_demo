import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import 'package:reqres_in/src/core/error/error_event.dart';
import 'package:reqres_in/src/core/error/error_event_service.dart';
import 'package:reqres_in/src/core/error/error_state.dart';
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
      return;
    }

    _dedupMap[key] = now;
    emit(ErrorReceived(event));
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
    return super.close();
  }
}
