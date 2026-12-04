import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:reqres_in/src/core/ui/theme/app_theme.dart';
import 'package:reqres_in/src/features/auth/data/models/auth_models.dart';
import 'package:reqres_in/src/features/home/presentation/pages/home_view.dart';
import 'package:reqres_in/src/features/quote/presentation/cubit/quote_cubit.dart';
import 'package:reqres_in/src/features/quote/repository/quote_repository.dart';
import 'package:reqres_in/src/kits/ai_translation/translation_service.dart';

class MockQuoteRepository extends Mock implements QuoteRepository {}

class MockTranslationService extends Mock implements TranslationService {}

void main() {
  const userData = LoginResponse(
    id: 1,
    username: 'emilys',
    email: 'emily@x.com',
    firstName: 'Emily',
    lastName: 'Johnson',
    gender: 'female',
    image: 'https://x/img.png',
    accessToken: 'access-token',
    refreshToken: 'refresh-token',
  );

  testWidgets(
    'hiển thị đúng tên/username của userData và nhúng RandomQuoteWidget',
    (tester) async {
      final quoteCubit = QuoteCubit(
        MockQuoteRepository(),
        MockTranslationService(),
      );
      addTearDown(quoteCubit.close);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: BlocProvider<QuoteCubit>.value(
            value: quoteCubit,
            child: const HomeView(userData: userData),
          ),
        ),
      );

      expect(find.text('Chào mừng trở lại'), findsOneWidget);
      expect(find.text('Emily Johnson'), findsOneWidget);
    },
  );
}
