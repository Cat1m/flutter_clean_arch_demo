// tool/hooks/claude_hook.dart
//
// Hook của Claude Code cho repo này (khai báo trong .claude/settings.json).
//   pre  — PreToolUse Edit|Write|MultiEdit: chặn sửa tay file generated / secret / signing (exit 2)
//   post — PostToolUse Edit|Write|MultiEdit: `dart format` file .dart vừa sửa
//   stop — Stop: còn file .dart đổi thì chạy `flutter analyze` + check_layers, lỗi thì exit 2
//
// Chỉ dùng dart:io/dart:convert để `dart run` chạy được trên cả Windows lẫn macOS.

import 'dart:convert';
import 'dart:io';

Future<void> main(List<String> args) async {
  final mode = args.isEmpty ? '' : args.first;
  final raw = await stdin.transform(utf8.decoder).join();
  final Map<String, Object?> input;
  try {
    input = raw.trim().isEmpty
        ? <String, Object?>{}
        : jsonDecode(raw) as Map<String, Object?>;
  } on FormatException catch (e) {
    // Exit 1 = lỗi không chặn: Claude Code báo lỗi hook nhưng vẫn cho tool chạy.
    stderr.writeln('claude_hook: stdin không phải JSON hợp lệ (${e.message})');
    exitCode = 1;
    return;
  }

  switch (mode) {
    case 'pre':
      final reason = blockReason(_filePathOf(input));
      if (reason != null) {
        stderr.writeln(reason);
        exitCode = 2;
      }
    case 'post':
      final path = _filePathOf(input);
      if (path.endsWith('.dart') && blockReason(path) == null) {
        await Process.run('dart', ['format', path], runInShell: true);
      }
    case 'stop':
      exitCode = await _runStopGate(input);
    default:
      stderr.writeln('claude_hook: mode phải là pre | post | stop');
      exitCode = 1;
  }
}

String _filePathOf(Map<String, Object?> input) {
  final toolInput = input['tool_input'];
  if (toolInput is Map && toolInput['file_path'] is String) {
    return toolInput['file_path'] as String;
  }
  return '';
}

/// Lý do không cho agent sửa tay [filePath], hoặc null nếu được sửa.
///
/// Chặn file do generator sinh ra (sửa tay sẽ bị ghi đè hoặc lệch với nguồn),
/// file secret và file ký app.
String? blockReason(String filePath) {
  final path = filePath.replaceAll(r'\', '/');
  final name = path.split('/').last;

  if (path.endsWith('.g.dart') ||
      path.endsWith('.freezed.dart') ||
      path.endsWith('.config.dart')) {
    return '$name là file sinh tự động. Sửa file nguồn (annotation) rồi chạy: '
        'dart run build_runner build --delete-conflicting-outputs';
  }
  if (path.contains('lib/src/rust/') || name == 'frb_generated.rs') {
    return '$name là binding sinh bởi flutter_rust_bridge. Sửa rust/src/api/ rồi chạy: '
        'flutter_rust_bridge_codegen generate';
  }
  if (path.endsWith('lib/firebase_options.dart') ||
      name == 'google-services.json' ||
      name == 'GoogleService-Info.plist') {
    return '$name do flutterfire sinh. Chạy lại: flutterfire configure';
  }
  if (path.contains('lib/gen/')) {
    return '$name do flutter_gen sinh. Chạy lại build_runner';
  }
  if (name == '.env') {
    return '.env chứa secret thật và không được commit. '
        'Nhờ user tự sửa; mẫu biến nằm ở .env.example';
  }
  if (name == 'key.properties' ||
      name.endsWith('.jks') ||
      name.endsWith('.keystore')) {
    return '$name là file ký release. Không sửa; nhờ user tự làm';
  }
  return null;
}

/// File .dart nguồn (không phải generated) đã thêm/sửa theo output `git status --porcelain`.
List<String> changedDartFiles(String porcelain) {
  final files = <String>[];
  for (final line in const LineSplitter().convert(porcelain)) {
    if (line.length < 4) continue;
    final status = line.substring(0, 2);
    if (status.contains('D')) continue;
    var path = line.substring(3).trim();
    if (path.contains(' -> ')) path = path.split(' -> ').last;
    if (path.endsWith('.dart') && blockReason(path) == null) files.add(path);
  }
  return files;
}

/// Có chạy gate lúc Stop không.
///
/// Bỏ qua khi `stop_hook_active` (agent đã bị gate đẩy lại một lần; chạy tiếp sẽ
/// lặp vô hạn nếu lỗi không sửa được) hoặc khi không có file .dart nào đổi.
bool shouldRunStopGate({
  required Map<String, Object?> input,
  required String porcelain,
}) {
  if (input['stop_hook_active'] == true) return false;
  return changedDartFiles(porcelain).isNotEmpty;
}

Future<int> _runStopGate(Map<String, Object?> input) async {
  final status = await Process.run('git', [
    'status',
    '--porcelain',
  ], runInShell: true);
  if (!shouldRunStopGate(input: input, porcelain: status.stdout as String)) {
    return 0;
  }

  final checks = [
    ['flutter', 'analyze', '--no-pub'],
    ['dart', 'run', 'tool/check_layers.dart'],
  ];
  final failures = StringBuffer();
  for (final command in checks) {
    final result = await Process.run(
      command.first,
      command.sublist(1),
      runInShell: true,
    );
    if (result.exitCode != 0) {
      failures
        ..writeln('\$ ${command.join(' ')}')
        ..writeln(result.stdout)
        ..writeln(result.stderr);
    }
  }
  if (failures.isEmpty) return 0;

  stderr
    ..writeln('Stop gate: còn lỗi, sửa trước khi kết thúc lượt.')
    ..write(failures);
  return 2;
}
