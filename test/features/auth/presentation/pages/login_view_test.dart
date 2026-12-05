import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reqres_in/src/core/network/failures.dart';
import 'package:reqres_in/src/core/ui/extensions/failure_extension.dart';
import 'package:reqres_in/src/core/ui/theme/app_theme.dart';
import 'package:reqres_in/src/features/auth/presentation/cubit/auth_state.dart'
    as auth;
import 'package:reqres_in/src/features/auth/presentation/cubit/login_cubit.dart';
import 'package:reqres_in/src/features/auth/presentation/pages/login_view.dart';

class MockLoginCubit extends MockCubit<auth.AuthState> implements LoginCubit {}

/// Snackbar lỗi đăng nhập có nút "Thử lại". Từ Flutter 3.x snackbar có action
/// mặc định `persist: true` (không tự tắt) → còn đứng đó khi mạng đã có lại.
void main() {
  late MockLoginCubit cubit;
  late StreamController<auth.AuthState> states;

  final offlineMessage = ConnectionFailure.noInternet.toDisplayMessage();

  setUp(() {
    cubit = MockLoginCubit();
    states = StreamController<auth.AuthState>();
    whenListen(cubit, states.stream, initialState: auth.AuthInitial());
  });

  tearDown(() => states.close());

  Future<void> pumpLogin(WidgetTester tester) => tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      home: BlocProvider<LoginCubit>.value(
        value: cubit,
        child: const LoginView(),
      ),
    ),
  );

  Future<void> emit(WidgetTester tester, auth.AuthState state) async {
    states.add(state);
    // Không dùng pumpAndSettle: AuthLoading có spinner quay mãi. Pump từng
    // nhịp nhỏ: một lần pump(1s) duy nhất chỉ là frame đầu của animation
    // (elapsed = 0), snackbar chưa kịp chạy animation ra.
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets(
    'error snackbar with retry action closes by itself after 4 seconds',
    (tester) async {
      await pumpLogin(tester);
      await emit(tester, const auth.AuthFailure(ConnectionFailure.noInternet));
      expect(find.text(offlineMessage), findsOneWidget);

      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      expect(find.text(offlineMessage), findsNothing);
    },
  );

  testWidgets('starting a new login hides the previous error snackbar', (
    tester,
  ) async {
    await pumpLogin(tester);
    await emit(tester, const auth.AuthFailure(ConnectionFailure.noInternet));
    expect(find.text(offlineMessage), findsOneWidget);

    // User bấm ĐĂNG NHẬP lại (không qua nút Thử lại trên snackbar).
    await emit(tester, auth.AuthLoading());

    expect(find.text(offlineMessage), findsNothing);
  });
}
