import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:reqres_in/src/core/navigation/stream_listenable.dart';

/// GoRouter chỉ chạy lại redirect khi Listenable báo: mỗi event của cubit phải
/// thành một lần notify, và dispose phải huỷ subscription.
void main() {
  late StreamController<int> controller;

  setUp(() => controller = StreamController<int>.broadcast());
  tearDown(() => controller.close());

  test('each stream event notifies listeners once', () async {
    final listenable = StreamListenable(controller.stream);
    var notified = 0;
    listenable.addListener(() => notified++);

    controller
      ..add(1)
      ..add(2);
    await Future<void>.delayed(Duration.zero);

    expect(notified, 2);
    listenable.dispose();
  });

  test('dispose cancels the stream subscription', () async {
    final listenable = StreamListenable(controller.stream);
    expect(controller.hasListener, isTrue);

    listenable.dispose();
    await Future<void>.delayed(Duration.zero);

    expect(controller.hasListener, isFalse);
  });
}
