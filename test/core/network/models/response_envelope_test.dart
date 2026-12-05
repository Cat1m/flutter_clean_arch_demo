import 'package:flutter_test/flutter_test.dart';
import 'package:reqres_in/src/core/network/models/response_envelope.dart';

void main() {
  Object? identity(Object? json) => json;

  group('Envelope', () {
    test('string status is parsed as int', () {
      final envelope = Envelope.fromJson({'status': '200'}, identity);

      expect(envelope.status, 200);
      expect(envelope.isSuccess, isTrue);
    });

    test('non-numeric status becomes null instead of throwing', () {
      final envelope = Envelope.fromJson({'status': 'ok'}, identity);

      expect(envelope.status, isNull);
      expect(envelope.isSuccess, isFalse);
    });
  });

  group('ListEnvelope', () {
    test('double pagination values are converted to int', () {
      final envelope = ListEnvelope.fromJson({
        'data': [1, 2],
        'total': 42.0,
        'page': '2',
        'total_pages': 5,
      }, identity);

      expect(envelope.total, 42);
      expect(envelope.page, 2);
      expect(envelope.totalPages, 5);
      expect(envelope.data, [1, 2]);
    });

    test('string status is parsed as int', () {
      final envelope = ListEnvelope.fromJson({'status': '201'}, identity);

      expect(envelope.status, 201);
    });
  });
}
