import 'package:injectable/injectable.dart';
import 'package:reqres_in/src/kits/pdf/infrastructure/pdf_font_helper.dart';

/// Đăng ký DI của kit PDF ngay trong kit, để port sang app khác chỉ cần
/// chép nguyên thư mục `kits/pdf/` rồi chạy build_runner.
@module
abstract class PdfModule {
  @singleton
  PdfFontHelper get pdfFontHelper => PdfFontHelper.instance;
}
