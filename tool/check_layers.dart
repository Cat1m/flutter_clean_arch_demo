// tool/check_layers.dart
//
// Kiểm tra luật phụ thuộc giữa các tầng trong lib/src/ (app → features → kits → core).
// Chạy: dart run tool/check_layers.dart   (exit 1 khi có vi phạm)

import 'dart:io';

import 'layer_allowlist.dart';
import 'layer_rules.dart';

void main() {
  final packageName = File('pubspec.yaml')
      .readAsLinesSync()
      .firstWhere((line) => line.startsWith('name:'))
      .substring('name:'.length)
      .trim();

  final root = Directory('lib/src');
  final sources = <String, String>{};
  for (final entity in root.listSync(recursive: true)) {
    if (entity is File && entity.path.endsWith('.dart')) {
      final relative = entity.path
          .substring(root.path.length + 1)
          .replaceAll(r'\', '/');
      sources[relative] = entity.readAsStringSync();
    }
  }

  final violations = checkLayers(
    packageName: packageName,
    sources: sources,
    allowlist: layerAllowlist,
  );

  if (violations.isEmpty) {
    stdout.writeln('check_layers: OK (${sources.length} file)');
    return;
  }

  violations.forEach(stderr.writeln);
  stderr.writeln(
    '\ncheck_layers: ${violations.length} vi phạm. '
    'Luật: CLAUDE.md › Architecture. Ngoại lệ: tool/layer_allowlist.dart',
  );
  exitCode = 1;
}
