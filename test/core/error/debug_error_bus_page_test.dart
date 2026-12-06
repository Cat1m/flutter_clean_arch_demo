import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reqres_in/src/core/di/injection.dart';
import 'package:reqres_in/src/core/error/debug_error_bus_page.dart';
import 'package:reqres_in/src/core/error/error_cubit.dart';
import 'package:reqres_in/src/core/error/error_event_service.dart';

void main() {
  testWidgets('emit 5x ServerFailure 500 → lịch sử có 1 shown + 4 deduped', (
    tester,
  ) async {
    // Màn cao để mục Lịch sử ở cuối ListView được build.
    tester.view.physicalSize = const Size(1080, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    // Tạo trong thân testWidgets: stream subscription phải nằm trong zone FakeAsync.
    final eventService = ErrorEventService();
    final errorCubit = ErrorCubit(eventService);
    getIt
      ..registerSingleton(eventService)
      ..registerSingleton(errorCubit);
    addTearDown(() async {
      await getIt.reset(dispose: false);
      await errorCubit.close();
      eventService.dispose();
    });

    await tester.pumpWidget(const MaterialApp(home: DebugErrorBusPage()));
    expect(find.text('Chưa có event nào'), findsOneWidget);

    await tester.tap(find.text('Emit 5x ServerFailure 500'));
    await tester.pump(); // Bus giao event
    await tester.pump(); // ValueListenableBuilder rebuild

    expect(find.textContaining('· shown ·'), findsOneWidget);
    expect(find.textContaining('· deduped ·'), findsNWidgets(4));
  });
}
