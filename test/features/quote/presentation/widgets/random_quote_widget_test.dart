import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:reqres_in/src/core/network/failures.dart';
import 'package:reqres_in/src/core/ui/extensions/failure_extension.dart';
import 'package:reqres_in/src/core/ui/theme/app_theme.dart';
import 'package:reqres_in/src/features/quote/data/models/quote_model.dart';
import 'package:reqres_in/src/features/quote/presentation/cubit/quote_cubit.dart';
import 'package:reqres_in/src/features/quote/presentation/cubit/quote_state.dart';
import 'package:reqres_in/src/features/quote/presentation/widgets/random_quote_widget.dart';

class MockQuoteCubit extends MockCubit<QuoteState> implements QuoteCubit {}

/// Mỗi state của [QuoteCubit] hiện đúng UI, và nút bấm gọi đúng hàm của cubit.
/// Feature mới chép `quote` thì chép cả file này làm mẫu widget test.
void main() {
  late MockQuoteCubit cubit;

  const quote = QuoteModel(
    id: 1,
    quote: 'Stay hungry, stay foolish.',
    author: 'Steve Jobs',
  );
  const offline = ConnectionFailure.noInternet;

  setUp(() {
    cubit = MockQuoteCubit();
    when(() => cubit.fetchRandomQuote()).thenAnswer((_) async {});
    when(() => cubit.translateQuote()).thenAnswer((_) async {});
  });

  Future<void> pumpWith(WidgetTester tester, QuoteState state) async {
    whenListen(cubit, const Stream<QuoteState>.empty(), initialState: state);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: BlocProvider<QuoteCubit>.value(
            value: cubit,
            child: const RandomQuoteWidget(),
          ),
        ),
      ),
    );
  }

  /// Nút "Dịch sang Tiếng Việt" (AppButton bọc ElevatedButton).
  ElevatedButton translateButton(WidgetTester tester) => tester.widget(
    find.ancestor(
      of: find.byIcon(Icons.translate),
      matching: find.byType(ElevatedButton),
    ),
  );

  testWidgets('initial state shows nothing', (tester) async {
    await pumpWith(tester, QuoteInitial());

    expect(find.byType(Card), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('loading shows a spinner', (tester) async {
    await pumpWith(tester, QuoteLoading());

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('success shows the quote, the author and a translate button', (
    tester,
  ) async {
    await pumpWith(tester, const QuoteSuccess(quote));

    expect(find.text('"Stay hungry, stay foolish."'), findsOneWidget);
    expect(find.text('— Steve Jobs'), findsOneWidget);
    expect(translateButton(tester).onPressed, isNotNull);
  });

  testWidgets('tapping translate calls translateQuote', (tester) async {
    await pumpWith(tester, const QuoteSuccess(quote));

    await tester.tap(find.byIcon(Icons.translate));

    verify(() => cubit.translateQuote()).called(1);
  });

  testWidgets('while translating the translate button is disabled', (
    tester,
  ) async {
    await pumpWith(tester, const QuoteSuccess(quote, isTranslating: true));

    // AppButton đang loading thì thay icon bằng spinner và tắt onPressed.
    final button = tester.widget<ElevatedButton>(find.byType(ElevatedButton));
    expect(button.onPressed, isNull);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('translated quote is shown under the original', (tester) async {
    await pumpWith(
      tester,
      const QuoteSuccess(quote, translatedQuote: 'Hãy đói khát, hãy dại khờ.'),
    );

    expect(find.text('"Stay hungry, stay foolish."'), findsOneWidget);
    expect(find.text('Hãy đói khát, hãy dại khờ.'), findsOneWidget);
    expect(find.byIcon(Icons.translate), findsNothing);
  });

  testWidgets('translate failure keeps the quote and retry translates again', (
    tester,
  ) async {
    await pumpWith(
      tester,
      const QuoteSuccess(quote, translateFailure: offline),
    );

    expect(find.text('"Stay hungry, stay foolish."'), findsOneWidget);
    expect(find.text(offline.toDisplayMessage()), findsOneWidget);

    await tester.tap(find.text(offline.actionText));

    verify(() => cubit.translateQuote()).called(1);
    verifyNever(() => cubit.fetchRandomQuote());
  });

  testWidgets('fetch failure shows the message and retry fetches again', (
    tester,
  ) async {
    await pumpWith(tester, const QuoteFailure(offline));

    expect(find.text(offline.toDisplayMessage()), findsOneWidget);

    await tester.tap(find.text(offline.actionText));

    verify(() => cubit.fetchRandomQuote()).called(1);
  });

  testWidgets('empty quote shows the empty message', (tester) async {
    await pumpWith(tester, QuoteEmpty());

    expect(find.text('Không có quote nào để hiển thị'), findsOneWidget);
  });
}
