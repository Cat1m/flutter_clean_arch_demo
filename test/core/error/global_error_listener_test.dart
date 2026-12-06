import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reqres_in/src/core/error/error_cubit.dart';
import 'package:reqres_in/src/core/error/error_event.dart';
import 'package:reqres_in/src/core/error/error_event_service.dart';
import 'package:reqres_in/src/core/error/error_severity.dart';
import 'package:reqres_in/src/core/error/error_state.dart';
import 'package:reqres_in/src/core/error/global_error_listener.dart';
import 'package:reqres_in/src/core/navigation/root_navigator_key.dart';
import 'package:reqres_in/src/core/network/failures.dart';

/// Snackbar/dialog của Error Bus hiện câu cho người dùng (FailureExtension),
/// không hiện message kỹ thuật của Failure ("Connection Timeout"...).
void main() {
  late ErrorEventService eventService;
  late ErrorCubit errorCubit;

  // Tạo bus + cubit trong thân testWidgets (không ở setUp): stream subscription
  // gắn với zone lúc tạo, ngoài zone FakeAsync thì tester.pump() không giao event.
  Future<void> pumpApp(WidgetTester tester) {
    eventService = ErrorEventService();
    errorCubit = ErrorCubit(eventService);
    addTearDown(() async {
      await errorCubit.close();
      eventService.dispose();
    });
    return tester.pumpWidget(
      MaterialApp(
        navigatorKey: rootNavigatorKey,
        builder: (context, child) =>
            GlobalErrorListener(errorCubit: errorCubit, child: child!),
        home: const Scaffold(body: SizedBox()),
      ),
    );
  }

  Future<void> emit(
    WidgetTester tester,
    Failure failure,
    ErrorSeverity severity,
  ) async {
    eventService.emit(ErrorEvent(failure: failure, severity: severity));
    await tester.pump(); // Bus giao event
    await tester.pump(); // Listener hiện snackbar/dialog
    await tester.pump(const Duration(milliseconds: 500)); // Animation vào
  }

  testWidgets(
    'timeout (warning) → snackbar tiếng Việt, không phải message thô',
    (tester) async {
      await pumpApp(tester);

      await emit(tester, ConnectionFailure.timeout, ErrorSeverity.warning);

      expect(find.text('Kết nối quá chậm'), findsOneWidget);
      expect(find.text(ConnectionFailure.timeout.message), findsNothing);
    },
  );

  testWidgets('navContext null → state về ErrorIdle, không kẹt ErrorReceived', (
    tester,
  ) async {
    eventService = ErrorEventService();
    errorCubit = ErrorCubit(eventService);
    addTearDown(() async {
      await errorCubit.close();
      eventService.dispose();
    });
    // Không gắn rootNavigatorKey → rootNavigatorKey.currentContext == null.
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) =>
            GlobalErrorListener(errorCubit: errorCubit, child: child!),
        home: const Scaffold(body: SizedBox()),
      ),
    );

    await emit(tester, ConnectionFailure.timeout, ErrorSeverity.warning);

    expect(errorCubit.state, const ErrorIdle());
  });

  testWidgets(
    'server 500 (critical) → dialog tiếng Việt, không phải message thô',
    (tester) async {
      await pumpApp(tester);

      await emit(
        tester,
        const ServerFailure('Internal Server Error', statusCode: 500),
        ErrorSeverity.critical,
      );

      expect(find.text('Lỗi máy chủ. Vui lòng thử lại sau.'), findsOneWidget);
      expect(find.text('Internal Server Error'), findsNothing);
    },
  );
}
