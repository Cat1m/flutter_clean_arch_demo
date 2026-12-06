import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:reqres_in/src/core/error/error_cubit.dart';
import 'package:reqres_in/src/core/error/error_severity.dart';
import 'package:reqres_in/src/core/error/error_state.dart';
import 'package:reqres_in/src/core/logging/app_logger.dart';
import 'package:reqres_in/src/core/navigation/root_navigator_key.dart';
import 'package:reqres_in/src/core/network/failures.dart';
import 'package:reqres_in/src/core/ui/extensions/failure_extension.dart';

/// Widget bọc child trong [BlocListener<ErrorCubit>].
///
/// Đặt trong `MaterialApp.builder` để react toàn cục với error events.
/// Map [ErrorSeverity] → UI action:
/// - info/warning → Snackbar
/// - critical → Dialog
/// - fatal → AuthFailure do LoginCubit xử lý (redirect); fatal khác → Dialog
///
/// Vì widget này nằm **trên** Navigator trong widget tree
/// (MaterialApp.builder), nên dùng [rootNavigatorKey] để lấy
/// context bên dưới Navigator cho showDialog.
class GlobalErrorListener extends StatefulWidget {
  final ErrorCubit errorCubit;
  final Widget child;

  const GlobalErrorListener({
    super.key,
    required this.errorCubit,
    required this.child,
  });

  @override
  State<GlobalErrorListener> createState() => _GlobalErrorListenerState();
}

class _GlobalErrorListenerState extends State<GlobalErrorListener> {
  /// Chỉ một dialog lỗi tại một thời điểm: dialog đang mở thì event
  /// critical/fatal mới bị bỏ (có log), không chồng dialog.
  bool _dialogOpen = false;

  @override
  Widget build(BuildContext context) {
    return BlocListener<ErrorCubit, ErrorState>(
      bloc: widget.errorCubit,
      listener: (context, state) {
        if (state is! ErrorReceived) return;

        // Reset state ngay, trước mọi nhánh return bên dưới — không để
        // state kẹt ở ErrorReceived.
        final event = state.event;
        widget.errorCubit.dismiss();

        final failure = event.failure;

        // Fatal AuthFailure được LoginCubit xử lý
        // (listen ErrorEventService → emit AuthSessionExpired → GoRouter redirect).
        // GlobalErrorListener không cần handle lại.
        if (event.severity == ErrorSeverity.fatal && failure is AuthFailure) {
          return;
        }

        switch (event.severity) {
          case ErrorSeverity.info:
          case ErrorSeverity.warning:
            _showSnackbar(context, failure, event.severity);
          case ErrorSeverity.critical:
          case ErrorSeverity.fatal:
            _showDialogWhenReady(failure);
        }
      },
      child: widget.child,
    );
  }

  /// Snackbar dùng [ScaffoldMessenger] — context của MaterialApp.builder
  /// là OK vì ScaffoldMessenger nằm ở tầng MaterialApp, không cần Navigator.
  void _showSnackbar(
    BuildContext context,
    Failure failure,
    ErrorSeverity severity,
  ) {
    final isWarning = severity == ErrorSeverity.warning;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          // Câu cho người dùng, không phải message kỹ thuật ("Connection Timeout").
          content: Text(
            failure.toShortMessage(),
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w500,
            ),
          ),
          backgroundColor: isWarning ? Colors.orange.shade700 : Colors.blue,
          duration: Duration(seconds: isWarning ? 4 : 3),
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.all(16),
        ),
      );
  }

  /// Dialog cần context bên dưới Navigator. Navigator chưa gắn vào cây
  /// (event tới trước frame đầu) → thử lại một lần sau frame kế, vẫn chưa có
  /// thì bỏ và log, không lặp vô hạn.
  void _showDialogWhenReady(Failure failure, {bool retried = false}) {
    final navContext = rootNavigatorKey.currentContext;
    if (navContext == null) {
      if (retried) {
        AppLogger.debug(
          'Bỏ dialog vì chưa có Navigator: ${failure.runtimeType}',
          tag: 'ErrorBus',
        );
        return;
      }
      WidgetsBinding.instance
        ..addPostFrameCallback((_) {
          if (mounted) _showDialogWhenReady(failure, retried: true);
        })
        ..ensureVisualUpdate();
      return;
    }

    if (_dialogOpen) {
      AppLogger.debug(
        'Bỏ dialog vì đang có dialog lỗi mở: ${failure.runtimeType}',
        tag: 'ErrorBus',
      );
      return;
    }

    _dialogOpen = true;
    unawaited(
      showDialog<void>(
        context: navContext,
        barrierDismissible: false,
        builder: (dialogContext) {
          return AlertDialog(
            title: const Text('Lỗi hệ thống'),
            content: Text(failure.toDisplayMessage()),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('Đã hiểu'),
              ),
            ],
          );
        },
      ).whenComplete(() => _dialogOpen = false),
    );
  }
}
