import 'package:retrofit/retrofit.dart';

/// Định nghĩa các loại xác thực cho API.
///
/// Chưa có kiểu API key: tên header khác nhau theo backend (`x-api-key`,
/// `api-key`...). Khi cần thì thêm giá trị mới và xử lý trong `AuthInterceptor`.
enum AuthType {
  userToken, // Cần Bearer Token
  none, // Không cần gì (Public)
}

// Annotations dùng trong các Retrofit client của feature
const userToken = Extra({'auth_type': AuthType.userToken});
const noAuth = Extra({'auth_type': AuthType.none});
