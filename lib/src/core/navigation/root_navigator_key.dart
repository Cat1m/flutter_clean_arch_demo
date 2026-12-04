import 'package:flutter/widgets.dart';

/// Key cho root Navigator — dùng để show dialog/navigate
/// từ những nơi nằm trên Navigator trong widget tree
/// (ví dụ: GlobalErrorListener trong MaterialApp.builder).
///
/// Đặt ở core (không phải trong file router của app/) để core/error dùng được
/// mà không phụ thuộc ngược lên tầng app.
final rootNavigatorKey = GlobalKey<NavigatorState>();
