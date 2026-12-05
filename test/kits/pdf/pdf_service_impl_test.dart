import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:reqres_in/src/kits/pdf/domain/i_pdf_service.dart';
import 'package:reqres_in/src/kits/pdf/domain/pdf_config_model.dart';
import 'package:reqres_in/src/kits/pdf/infrastructure/pdf_service_impl.dart';

/// Ghi bytes do builder tạo ra thành file .pdf; mọi lỗi thành [PdfFailure].
void main() {
  late Directory tempDir;
  late PdfServiceImpl service;
  final bytes = Uint8List.fromList('%PDF-1.4 fake'.codeUnits);

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('pdf_service_test');
    service = PdfServiceImpl.withDirectory(() async => tempDir);
  });

  tearDown(() => tempDir.delete(recursive: true));

  Future<PdfResult> generate(
    String fileName, {
    Future<Uint8List> Function(PdfConfigModel)? builder,
  }) => service.generatePdf(
    fileName: fileName,
    config: const PdfConfigModel(),
    builder: builder ?? (_) async => bytes,
  );

  test('writes the built bytes to <name>.pdf', () async {
    final result = await generate('cv');

    final success = result as PdfSuccess;
    expect(success.file.uri.pathSegments.last, 'cv.pdf');
    expect(await success.file.readAsBytes(), bytes);
    expect(success.bytes, bytes);
  });

  test('a name that already ends with .pdf is not doubled', () async {
    final result = await generate('report.pdf');

    expect((result as PdfSuccess).file.path, endsWith('report.pdf'));
    expect(result.file.path, isNot(endsWith('.pdf.pdf')));
  });

  test('builder passes the config it was given', () async {
    PdfConfigModel? received;
    await generate(
      'cv',
      builder: (config) async {
        received = config;
        return bytes;
      },
    );

    expect(received, const PdfConfigModel());
  });

  test('builder throwing becomes a PdfFailure, no file written', () async {
    final result = await generate(
      'cv',
      builder: (_) async => throw StateError('font missing'),
    );

    expect(result, isA<PdfFailure>());
    expect((result as PdfFailure).error, isA<StateError>());
    expect(tempDir.listSync(), isEmpty);
  });

  test('output directory unavailable becomes a PdfFailure', () async {
    service = PdfServiceImpl.withDirectory(
      () async => throw const FileSystemException('no storage'),
    );

    final result = await generate('cv');

    expect(result, isA<PdfFailure>());
  });
}
