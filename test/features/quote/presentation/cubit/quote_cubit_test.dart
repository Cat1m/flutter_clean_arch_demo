import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:reqres_in/src/core/network/failures.dart';
import 'package:reqres_in/src/features/quote/data/models/quote_model.dart';
import 'package:reqres_in/src/features/quote/presentation/cubit/quote_cubit.dart';
import 'package:reqres_in/src/features/quote/presentation/cubit/quote_state.dart';
import 'package:reqres_in/src/features/quote/repository/quote_repository.dart';
import 'package:reqres_in/src/kits/ai_translation/translation_service.dart';

class MockQuoteRepository extends Mock implements QuoteRepository {}

class MockTranslationService extends Mock implements TranslationService {}

void main() {
  late MockQuoteRepository repository;
  late MockTranslationService translationService;

  /// Kết quả dịch đang "treo", test tự quyết khi nào trả về.
  late Completer<Either<Failure, String>> translationResult;

  const quote = QuoteModel(
    id: 1,
    quote: 'Stay hungry, stay foolish.',
    author: 'Steve Jobs',
  );

  setUp(() {
    repository = MockQuoteRepository();
    translationService = MockTranslationService();
  });

  group('QuoteCubit', () {
    blocTest<QuoteCubit, QuoteState>(
      'fetch thành công, có nội dung → QuoteLoading rồi QuoteSuccess',
      build: () {
        when(
          () => repository.getRandomQuote(),
        ).thenAnswer((_) async => const Right(quote));
        return QuoteCubit(repository, translationService);
      },
      act: (cubit) => cubit.fetchRandomQuote(),
      expect: () => [isA<QuoteLoading>(), const QuoteSuccess(quote)],
    );

    blocTest<QuoteCubit, QuoteState>(
      'fetch thành công nhưng nội dung quote trống → QuoteEmpty',
      build: () {
        when(() => repository.getRandomQuote()).thenAnswer(
          (_) async =>
              const Right(QuoteModel(id: 2, quote: '   ', author: 'Nobody')),
        );
        return QuoteCubit(repository, translationService);
      },
      act: (cubit) => cubit.fetchRandomQuote(),
      expect: () => [isA<QuoteLoading>(), isA<QuoteEmpty>()],
    );

    blocTest<QuoteCubit, QuoteState>(
      'fetch thất bại → QuoteLoading rồi QuoteFailure chứa đúng Failure gốc',
      build: () {
        when(
          () => repository.getRandomQuote(),
        ).thenAnswer((_) async => const Left(ConnectionFailure.noInternet));
        return QuoteCubit(repository, translationService);
      },
      act: (cubit) => cubit.fetchRandomQuote(),
      expect: () => [
        isA<QuoteLoading>(),
        isA<QuoteFailure>().having(
          (s) => s.failure,
          'failure',
          isA<ConnectionFailure>(),
        ),
      ],
    );

    blocTest<QuoteCubit, QuoteState>(
      'translateQuote thành công → QuoteSuccess kèm translatedQuote',
      build: () {
        when(
          () => repository.getRandomQuote(),
        ).thenAnswer((_) async => const Right(quote));
        when(
          () => translationService.translate(text: quote.quote),
        ).thenAnswer((_) async => const Right('Hãy đói khát, hãy dại khờ.'));
        return QuoteCubit(repository, translationService);
      },
      act: (cubit) async {
        await cubit.fetchRandomQuote();
        await cubit.translateQuote();
      },
      skip: 2,
      expect: () => [
        const QuoteSuccess(quote, isTranslating: true),
        const QuoteSuccess(
          quote,
          translatedQuote: 'Hãy đói khát, hãy dại khờ.',
        ),
      ],
    );

    blocTest<QuoteCubit, QuoteState>(
      'translateQuote khi chưa có quote → không làm gì, không gọi Gemini',
      build: () => QuoteCubit(repository, translationService),
      seed: () => const QuoteFailure(ConnectionFailure.noInternet),
      act: (cubit) => cubit.translateQuote(),
      expect: () => <QuoteState>[],
      verify: (_) => verifyNever(
        () => translationService.translate(text: any(named: 'text')),
      ),
    );

    blocTest<QuoteCubit, QuoteState>(
      'translateQuote lỗi → giữ quote gốc, gắn translateFailure',
      build: () {
        when(
          () => translationService.translate(text: quote.quote),
        ).thenAnswer((_) async => const Left(ConnectionFailure.noInternet));
        return QuoteCubit(repository, translationService);
      },
      seed: () => const QuoteSuccess(quote),
      act: (cubit) => cubit.translateQuote(),
      expect: () => [
        const QuoteSuccess(quote, isTranslating: true),
        const QuoteSuccess(
          quote,
          translateFailure: ConnectionFailure.noInternet,
        ),
      ],
    );

    blocTest<QuoteCubit, QuoteState>(
      'bản dịch về muộn sau khi đã tải quote khác → bỏ, không gắn vào quote mới',
      build: () {
        const newer = QuoteModel(id: 2, quote: 'Less is more.', author: 'Mies');
        final pending = Completer<Either<Failure, String>>();
        when(
          () => translationService.translate(text: quote.quote),
        ).thenAnswer((_) => pending.future);
        when(
          () => repository.getRandomQuote(),
        ).thenAnswer((_) async => const Right(newer));
        addTearDown(() {
          if (!pending.isCompleted) pending.complete(const Right('cũ'));
        });
        translationResult = pending;
        return QuoteCubit(repository, translationService);
      },
      seed: () => const QuoteSuccess(quote),
      act: (cubit) async {
        final translating = cubit.translateQuote();
        await cubit.fetchRandomQuote(); // user tải quote khác giữa chừng
        translationResult.complete(const Right('Hãy đói khát, hãy dại khờ.'));
        await translating;
      },
      expect: () => [
        const QuoteSuccess(quote, isTranslating: true),
        isA<QuoteLoading>(),
        const QuoteSuccess(
          QuoteModel(id: 2, quote: 'Less is more.', author: 'Mies'),
        ),
      ],
    );
  });
}
