import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:reqres_in/src/core/network/network_service.dart';

class _MockConnectivity extends Mock implements Connectivity {}

void main() {
  late _MockConnectivity connectivity;
  late StreamController<List<ConnectivityResult>> transport;
  late Completer<List<ConnectivityResult>> initialCheck;

  setUp(() {
    connectivity = _MockConnectivity();
    transport = StreamController<List<ConnectivityResult>>.broadcast();
    initialCheck = Completer();
    when(
      () => connectivity.checkConnectivity(),
    ).thenAnswer((_) => initialCheck.future);
    when(
      () => connectivity.onConnectivityChanged,
    ).thenAnswer((_) => transport.stream);
  });

  tearDown(() => transport.close());

  group('initial connectivity check', () {
    test(
      'late initial result does not override a newer change event',
      () async {
        final service = NetworkService(connectivity);

        // 1. Check ban đầu đang chờ platform channel.
        // 2. User tắt WiFi: stream báo none → offline.
        transport.add([ConnectivityResult.none]);
        await Future<void>.delayed(Duration.zero);
        expect(service.lastKnownStatus, isFalse);

        // 3. Kết quả check (chụp từ trước khi tắt WiFi) về muộn.
        initialCheck.complete([ConnectivityResult.wifi]);
        await Future<void>.delayed(Duration.zero);

        expect(
          service.lastKnownStatus,
          isFalse,
          reason: 'kết quả cũ không được ghi đè trạng thái mới hơn',
        );
        service.dispose();
      },
    );

    test('initial result applies when no event came first', () async {
      final service = NetworkService(connectivity);

      initialCheck.complete([ConnectivityResult.none]);
      await Future<void>.delayed(Duration.zero);

      expect(service.lastKnownStatus, isFalse);
      service.dispose();
    });
  });
}
