import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:reqres_in/src/core/ui/theme/app_theme.dart';
import 'package:reqres_in/src/features/auth/data/models/auth_models.dart';
import 'package:reqres_in/src/features/auth/presentation/cubit/auth_state.dart';
import 'package:reqres_in/src/features/auth/presentation/cubit/login_cubit.dart';
import 'package:reqres_in/src/features/auth/presentation/pages/splash_page.dart';

class MockLoginCubit extends MockCubit<AuthState> implements LoginCubit {}

void main() {
  late MockLoginCubit cubit;

  const user = LoginResponse(
    id: 1,
    username: 'emilys',
    email: 'emily@example.com',
    firstName: 'Emily',
    lastName: 'Johnson',
    gender: 'female',
    image: 'https://example.com/a.png',
    accessToken: 'access',
    refreshToken: 'refresh',
  );

  setUp(() => cubit = MockLoginCubit());

  Future<void> pumpSplash(WidgetTester tester) => tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      home: BlocProvider<LoginCubit>.value(
        value: cubit,
        child: SplashPage(
          // Router (tầng app/) quyết định màn hình sau đăng nhập,
          // nên feature auth không phải import feature home.
          authenticatedBuilder: (user) => Text('home of ${user.username}'),
        ),
      ),
    ),
  );

  testWidgets('đã đăng nhập → render màn hình do router truyền vào', (
    tester,
  ) async {
    when(() => cubit.state).thenReturn(const AuthSuccess(user));

    await pumpSplash(tester);

    expect(find.text('home of emilys'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('đang kiểm tra phiên → hiện UI splash', (tester) async {
    when(() => cubit.state).thenReturn(AuthLoading());

    await pumpSplash(tester);

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.textContaining('home of'), findsNothing);
  });
}
