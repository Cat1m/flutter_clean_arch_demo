import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/hooks/claude_hook.dart';

void main() {
  group('blockReason (PreToolUse)', () {
    test('editing generated .g.dart is blocked with a build_runner hint', () {
      expect(
        blockReason('lib/src/features/quote/data/models/quote_model.g.dart'),
        contains('build_runner'),
      );
    });

    test('editing freezed output and injection config is blocked', () {
      expect(blockReason('lib/src/x/user_model.freezed.dart'), isNotNull);
      expect(blockReason('lib/src/core/di/injection.config.dart'), isNotNull);
    });

    test('editing Rust bindings and FlutterFire output is blocked', () {
      expect(
        blockReason('lib/src/rust/api/crypto.dart'),
        contains('flutter_rust_bridge_codegen'),
      );
      expect(blockReason('lib/firebase_options.dart'), contains('flutterfire'));
      expect(blockReason('android/app/google-services.json'), isNotNull);
    });

    test('editing .env is blocked but .env.example is allowed', () {
      expect(blockReason('.env'), isNotNull);
      expect(blockReason('.env.example'), isNull);
    });

    test('editing signing files is blocked', () {
      expect(blockReason('android/key.properties'), isNotNull);
      expect(blockReason('android/app/upload-keystore.jks'), isNotNull);
    });

    test('editing normal source is allowed', () {
      expect(
        blockReason(
          'lib/src/features/quote/presentation/cubit/quote_cubit.dart',
        ),
        isNull,
      );
    });

    test('Windows absolute paths with backslashes are normalized', () {
      expect(
        blockReason(r'D:\repo\lib\src\core\di\injection.config.dart'),
        isNotNull,
      );
    });
  });

  group('stop gate', () {
    test('skips when stop_hook_active is true (prevents an endless loop)', () {
      expect(
        shouldRunStopGate(
          input: {'stop_hook_active': true},
          porcelain: ' M lib/src/a.dart',
        ),
        isFalse,
      );
    });

    test('skips when no Dart source file changed', () {
      expect(
        shouldRunStopGate(input: {}, porcelain: ' M README.md\n?? docs/x.md'),
        isFalse,
      );
    });

    test('runs when a Dart source file changed', () {
      expect(
        shouldRunStopGate(input: {}, porcelain: ' M lib/src/a.dart'),
        isTrue,
      );
    });

    test(
      'changedDartFiles ignores generated and deleted files, follows renames',
      () {
        const porcelain =
            ' M lib/src/a.dart\n'
            ' M lib/src/a.g.dart\n'
            ' D lib/src/old.dart\n'
            'R  lib/src/x.dart -> lib/src/y.dart\n'
            '?? test/new_test.dart';

        expect(changedDartFiles(porcelain), [
          'lib/src/a.dart',
          'lib/src/y.dart',
          'test/new_test.dart',
        ]);
      },
    );
  });

  group('process (real stdin → exit code)', () {
    Future<(int, String)> runPreRaw(String stdinText) async {
      final process = await Process.start('dart', [
        'tool/hooks/claude_hook.dart',
        'pre',
      ], runInShell: true);
      process.stdin.write(stdinText);
      await process.stdin.close();
      await process.stdout.drain<void>();
      final err = await process.stderr.transform(utf8.decoder).join();
      return (await process.exitCode, err);
    }

    Future<int> runPre(Map<String, Object?> input) async =>
        (await runPreRaw(jsonEncode(input))).$1;

    test(
      'malformed stdin exits 1 (non-blocking) without a stack trace',
      () async {
        final (code, err) = await runPreRaw('{not json');
        expect(code, 1);
        expect(err, isNot(contains('#0')));
      },
    );

    test('pre exits 2 for a generated file', () async {
      final code = await runPre({
        'tool_name': 'Edit',
        'tool_input': {'file_path': 'lib/src/core/di/injection.config.dart'},
      });
      expect(code, 2);
    });

    test('pre exits 0 for a normal file', () async {
      final code = await runPre({
        'tool_name': 'Write',
        'tool_input': {'file_path': 'lib/src/core/ui/ui.dart'},
      });
      expect(code, 0);
    });
  });
}
