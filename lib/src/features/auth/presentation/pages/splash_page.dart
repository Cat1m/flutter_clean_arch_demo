// lib/src/features/auth/presentation/pages/splash_page.dart
// (File cũ là auth_wrapper_page.dart)

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:reqres_in/src/core/ui/ui.dart';
import 'package:reqres_in/src/features/auth/data/models/auth_models.dart';
import 'package:reqres_in/src/features/auth/presentation/cubit/auth_state.dart';
import 'package:reqres_in/src/features/auth/presentation/cubit/login_cubit.dart';

/// Màn hình ở route `/`: hiện splash khi đang kiểm tra phiên, và render
/// [authenticatedBuilder] khi đã đăng nhập.
///
/// Màn hình sau đăng nhập do router (tầng `app/`) truyền vào, để feature auth
/// không phải import feature home.
class SplashPage extends StatelessWidget {
  const SplashPage({required this.authenticatedBuilder, super.key});

  final Widget Function(AuthUser user) authenticatedBuilder;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<LoginCubit, AuthState>(
      builder: (context, state) {
        // 2. NẾU THÀNH CÔNG: render màn hình chính do router truyền vào
        if (state is AuthSuccess) {
          return authenticatedBuilder(state.user);
        }

        // Không kiểm tra được phiên (server 5xx, mất mạng): token vẫn còn,
        // nên báo lỗi và cho thử lại thay vì đẩy về Login.
        if (state is AuthCheckFailed) {
          return Scaffold(
            body: SafeArea(
              child: AppErrorView(
                failure: state.failure,
                onRetry: () =>
                    unawaited(context.read<LoginCubit>().checkAuthStatus()),
              ),
            ),
          );
        }

        // 3. MẶC ĐỊNH: HIỂN THỊ UI SPLASH SCREEN MỚI
        // (Bao gồm AuthLoading và các state ban đầu)
        // GoRouter sẽ redirect nếu state là Initial/Failure,
        // nhưng trong milli-giây chờ đợi đó, nó sẽ hiển thị UI này.
        // Dùng đúng màu primary của design system thay vì hex hardcode,
        // để splash luôn khớp brand kể cả khi đổi palette.
        return Scaffold(
          backgroundColor: context.colors.primary,
          body: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.verified_user_outlined,
                  size: AppDimens.icXL * 2.5,
                  color: Colors.white,
                ),
                const SizedBox(height: AppDimens.s24),
                Text(
                  'Clean Arch Demo',
                  style: context.text.h1.copyWith(
                    fontSize: 28,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: AppDimens.s48),
                const CircularProgressIndicator(color: Colors.white),
              ],
            ),
          ),
        );
      },
    );
  }
}
