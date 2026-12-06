import 'package:equatable/equatable.dart';

import 'package:reqres_in/src/core/error/error_event.dart';

/// [ErrorCubit] đã làm gì với một event.
enum ErrorOutcome {
  /// Emit ErrorReceived → UI hiện snackbar/dialog.
  shown,

  /// Bị bỏ vì cùng key dedup trong dedupWindow.
  deduped,
}

/// Một dòng trong lịch sử Error Bus: event + quyết định của [ErrorCubit].
/// Dùng để lần theo "lỗi này có lên bus không, sao không hiện" khi debug.
class ErrorRecord extends Equatable {
  final ErrorEvent event;
  final ErrorOutcome outcome;

  const ErrorRecord(this.event, this.outcome);

  @override
  List<Object?> get props => [event, outcome];
}
