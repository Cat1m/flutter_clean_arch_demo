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
  /// [withNavigatorKey] false → rootNavigatorKey.currentContext == null
  /// (giống lúc Navigator chưa gắn vào cây).
  Widget app({bool withNavigatorKey = true}) => MaterialApp(
    navigatorKey: withNavigatorKey ? rootNavigatorKey : null,
    builder: (context, child) =>
        GlobalErrorListener(errorCubit: errorCubit, child: child!),
    home: const Scaffold(body: SizedBox()),
  );

  Future<void> pumpApp(WidgetTester tester, {bool withNavigatorKey = true}) {
    eventService = ErrorEventService();
    errorCubit = ErrorCubit(eventService);
    addTearDown(() async {
      await errorCubit.close();
      eventService.dispose();
    });
    return tester.pumpWidget(app(withNavigatorKey: withNavigatorKey));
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
    await pumpApp(tester, withNavigatorKey: false);

    await emit(tester, ConnectionFailure.timeout, ErrorSeverity.warning);

    expect(errorCubit.state, const ErrorIdle());
  });

  testWidgets('navContext null → snackbar vẫn hiện (không cần Navigator)', (
    tester,
  ) async {
    await pumpApp(tester, withNavigatorKey: false);

    await emit(tester, ConnectionFailure.timeout, ErrorSeverity.warning);

    expect(find.text('Kết nối quá chậm'), findsOneWidget);
  });

  testWidgets('navContext có ở frame sau → vẫn hiện dialog', (tester) async {
    await pumpApp(tester, withNavigatorKey: false);

    eventService.emit(
      ErrorEvent(
        failure: const ServerFailure('Internal', statusCode: 500),
        severity: ErrorSeverity.critical,
      ),
    );
    // Event tới khi chưa có Navigator; frame kế gắn rootNavigatorKey.
    await tester.pumpWidget(app());
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byType(AlertDialog), findsOneWidget);
  });

  testWidgets('critical khi dialog đang mở → không mở dialog thứ 2', (
    tester,
  ) async {
    await pumpApp(tester);

    await emit(
      tester,
      const ServerFailure('Internal', statusCode: 500),
      ErrorSeverity.critical,
    );
    // 503 khác key dedup với 500 nên lọt qua ErrorCubit.
    await emit(
      tester,
      const ServerFailure('Maintenance', statusCode: 503),
      ErrorSeverity.critical,
    );

    expect(find.byType(AlertDialog), findsOneWidget);
  });

  testWidgets('đóng dialog rồi critical mới → mở dialog', (tester) async {
    await pumpApp(tester);

    await emit(
      tester,
      const ServerFailure('Internal', statusCode: 500),
      ErrorSeverity.critical,
    );
    await tester.tap(find.text('Đã hiểu'));
    await tester.pump(); // Bắt đầu animation đóng
    await tester.pump(const Duration(milliseconds: 500)); // Route bị gỡ
    expect(find.byType(AlertDialog), findsNothing);

    await emit(
      tester,
      const ServerFailure('Maintenance', statusCode: 503),
      ErrorSeverity.critical,
    );

    expect(find.byType(AlertDialog), findsOneWidget);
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
