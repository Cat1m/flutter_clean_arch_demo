// lib/src/features/auth/presentation/cubit/login_cubit.dart
import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:reqres_in/src/core/error/error_event.dart';
import 'package:reqres_in/src/core/error/error_event_service.dart';
import 'package:reqres_in/src/core/error/error_severity.dart';
import 'package:reqres_in/src/core/network/failures.dart' as network;
import 'package:reqres_in/src/features/auth/presentation/cubit/auth_state.dart';
import 'package:reqres_in/src/features/auth/repository/auth_repository.dart';

@singleton
class LoginCubit extends Cubit<AuthState> {
  final AuthRepository _repository;
  final ErrorEventService _errorEventService;
  StreamSubscription<ErrorEvent>? _errorSubscription;

  LoginCubit(this._repository, this._errorEventService) : super(AuthInitial()) {
    _listenToAuthErrors();
  }

  /// Listen Error Bus cho fatal AuthFailure (session expired).
  /// Thay thế AuthEventService — cùng logic, khác nguồn.
  void _listenToAuthErrors() {
    _errorSubscription = _errorEventService.errorStream
        .where(
          (event) =>
              event.severity == ErrorSeverity.fatal &&
              event.failure is network.AuthFailure,
        )
        .listen((_) {
          // Emit state → GoRouter redirect đến /session-expired
          emit(const AuthSessionExpired());
        });
  }

  Future<void> login(String email, String password, bool rememberMe) async {
    emit(AuthLoading());

    final result = await _repository.login(email, password, rememberMe);

    result.fold(
      (failure) => emit(AuthFailure(failure)),
      (user) => emit(AuthSuccess(user)),
    );
  }

  Future<void> logout() async {
    await _repository.logout();
    emit(AuthInitial());
  }

  /// Kiểm tra phiên lúc mở app. Lỗi tạm thời (server, mạng) không đưa về Login
  /// vì repository vẫn giữ token: emit [AuthCheckFailed] để splash cho thử lại.
  /// Bỏ kết quả nếu state đã đổi trong lúc chờ (vd Error Bus báo hết phiên).
  Future<void> checkAuthStatus() async {
    emit(AuthLoading());

    final result = await _repository.checkAuthStatus();

    // Kết quả đã cũ: không ghi đè AuthSessionExpired bằng AuthInitial.
    if (state is! AuthLoading) return;

    result.fold(
      (failure) => emit(switch (failure) {
        network.ServerFailure(statusCode: final code?) when code >= 500 =>
          AuthCheckFailed(failure),
        network.ConnectionFailure() => AuthCheckFailed(failure),
        // Phiên không dùng được (token hỏng, tắt ghi nhớ, lỗi lạ) -> Về Login
        _ => AuthInitial(),
      }),
      (user) => emit(AuthSuccess(user)), // Thành công -> Về màn Home
    );
  }

  @override
  Future<void> close() async {
    await _errorSubscription?.cancel();
    return super.close();
  }
}
