import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:reqres_in/src/core/di/injection.dart';
import 'package:reqres_in/src/features/home/presentation/pages/home_view.dart';
import 'package:reqres_in/src/features/quote/presentation/cubit/quote_cubit.dart';

/// Trang chủ sau đăng nhập.
///
/// Nhận tên và avatar dạng primitive: router (tầng `app/`) lấy từ user của
/// feature auth, nên home không phải import model của auth.
class HomePage extends StatelessWidget {
  final String displayName;
  final String avatarUrl;

  const HomePage({
    super.key,
    required this.displayName,
    required this.avatarUrl,
  });

  @override
  Widget build(BuildContext context) {
    // 2. Cung cấp Cubit cho cây widget
    return BlocProvider(
      create: (context) {
        final cubit = getIt<QuoteCubit>();
        unawaited(cubit.fetchRandomQuote()); // Lấy từ DI và gọi hàm fetch
        return cubit;
      },
      child: HomeView(displayName: displayName, avatarUrl: avatarUrl),
    );
  }
}
