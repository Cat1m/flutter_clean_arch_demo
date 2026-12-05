/// Mã hoá thêm một lớp cho dữ liệu trước khi [SecureStorageService] ghi xuống.
///
/// Core chỉ định nghĩa interface; app phải đăng ký một bản cài đặt qua DI
/// (repo này: `RustCryptoService` trong `kits/rust_crypto/`, AES-256-GCM ở
/// Rust). Đổi bản cài đặt thì dữ liệu cũ không giải mã được: storage tự xoá
/// key hỏng, user phải đăng nhập lại một lần.
abstract interface class CipherService {
  /// Trả chuỗi đã mã hoá (an toàn để lưu dạng text).
  Future<String> encrypt(String plaintext);

  /// Ném lỗi nếu [payload] không giải mã được (sai khoá, dữ liệu hỏng).
  Future<String> decrypt(String payload);
}
