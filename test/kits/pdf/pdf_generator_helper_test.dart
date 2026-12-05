import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:reqres_in/src/kits/pdf/domain/pdf_config_model.dart';
import 'package:reqres_in/src/kits/pdf/infrastructure/pdf_font_helper.dart';
import 'package:reqres_in/src/kits/pdf/infrastructure/pdf_generator_helper.dart';

/// Dựng tài liệu PDF thật (package `pdf`, không cần thiết bị) với font tiếng Việt
/// nạp từ `assets/fonts/`.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  /// Số trang: mỗi trang là một object `/Type /Page` (khác `/Type /Pages`).
  int pageCount(List<int> bytes) =>
      RegExp(r'/Type\s*/Page(?!s)').allMatches(latin1.decode(bytes)).length;

  test('Roboto is loaded from assets, not the Courier fallback', () async {
    await PdfFontHelper.instance.init();

    // Courier không có dấu tiếng Việt; fallback còn lại thì tải qua mạng.
    expect(PdfFontHelper.instance.regularFont, isA<pw.TtfFont>());
    expect(PdfFontHelper.instance.boldFont, isA<pw.TtfFont>());
    expect(PdfFontHelper.instance.italicFont, isA<pw.TtfFont>());
  });

  test('builds a valid PDF with Vietnamese text', () async {
    final bytes = await PdfGeneratorHelper.buildDocumentBytes(
      config: const PdfConfigModel(),
      content: [pw.Text('Xin chào, Lê Minh Chiến — Tiếng Việt có dấu')],
    );

    expect(latin1.decode(bytes.sublist(0, 5)), '%PDF-');
    expect(pageCount(bytes), 1);
  });

  test('multi-page mode breaks long content onto several pages', () async {
    final bytes = await PdfGeneratorHelper.buildDocumentBytes(
      config: const PdfConfigModel(),
      content: [for (var i = 0; i < 120; i++) pw.Text('Dòng số $i')],
    );

    expect(pageCount(bytes), greaterThan(1));
  });

  test('single-page mode keeps one page and only the first widget', () async {
    final bytes = await PdfGeneratorHelper.buildDocumentBytes(
      config: const PdfConfigModel(),
      content: [pw.Text('Đơn xin nghỉ phép'), pw.Text('bị bỏ qua')],
      isMultiPage: false,
    );

    expect(pageCount(bytes), 1);
  });
}
