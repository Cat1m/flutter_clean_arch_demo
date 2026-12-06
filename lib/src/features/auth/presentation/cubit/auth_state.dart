import 'package:equatable/equatable.dart';
import 'package:reqres_in/src/core/network/failures.dart';
import 'package:reqres_in/src/features/auth/data/models/auth_models.dart';

sealed class AuthState extends Equatable {
  const AuthState();
  @override
  List<Object?> get props => [];
}

class AuthInitial extends AuthState {}

class AuthLoading extends AuthState {}

class AuthSuccess extends AuthState {
  final AuthUser user;
  const AuthSuccess(this.user);
  @override
  List<Object?> get props => [user];
}

class AuthFailure extends AuthState {
  final Failure failure;
  const AuthFailure(this.failure);
  @override
  List<Object?> get props => [failure];
}

class AuthSessionExpired extends AuthState {
  const AuthSessionExpired();
}

/// Không kiểm tra được phiên lúc mở app vì lỗi tạm thời (server 5xx, mất mạng).
/// Token vẫn giữ nên không đưa về Login: ở lại splash, cho người dùng thử lại.
class AuthCheckFailed extends AuthState {
  final Failure failure;
  const AuthCheckFailed(this.failure);
  @override
  List<Object?> get props => [failure];
}
