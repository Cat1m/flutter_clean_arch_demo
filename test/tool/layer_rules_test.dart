import 'package:flutter_test/flutter_test.dart';

import '../../tool/layer_rules.dart';

/// Dựng 1 file nguồn giả chỉ gồm các dòng import tới [targets] (path tính từ lib/src/).
String importsOf(List<String> targets) =>
    targets.map((t) => "import 'package:app/src/$t';").join('\n');

List<LayerViolation> check(
  Map<String, List<String>> files, {
  List<AllowedImport> allowlist = const [],
}) => checkLayers(
  packageName: 'app',
  sources: files.map((path, targets) => MapEntry(path, importsOf(targets))),
  allowlist: allowlist,
);

void main() {
  test('presentation importing datasource is rejected', () {
    final v = check({
      'features/quote/presentation/cubit/quote_cubit.dart': [
        'features/quote/data/datasources/quote_client.dart',
      ],
    });

    expect(v, hasLength(1));
    expect(
      v.single.location,
      'lib/src/features/quote/presentation/cubit/quote_cubit.dart:1',
    );
    expect(v.single.fix, contains('repository'));
  });

  test('presentation importing repository impl is rejected', () {
    final v = check({
      'features/quote/presentation/cubit/quote_cubit.dart': [
        'features/quote/repository/quote_repository_impl.dart',
      ],
    });

    expect(v, hasLength(1));
  });

  test(
    'presentation importing its repository interface and models is allowed',
    () {
      final v = check({
        'features/quote/presentation/cubit/quote_cubit.dart': [
          'features/quote/repository/quote_repository.dart',
          'features/quote/data/models/quote_model.dart',
          'core/network/failures.dart',
          'kits/ai_translation/translation_service.dart',
        ],
      });

      expect(v, isEmpty);
    },
  );

  test('core importing features is rejected', () {
    final v = check({
      'core/storage/secure_storage_service.dart': [
        'features/auth/data/models/auth_models.dart',
      ],
    });

    expect(v, hasLength(1));
    expect(v.single.message, contains('core'));
  });

  test('core importing kits or app is rejected', () {
    final v = check({
      'core/di/register_module.dart': ['kits/pdf/pdf_module.dart'],
      'core/error/global_error_listener.dart': ['app/router/app_router.dart'],
    });

    expect(v, hasLength(2));
  });

  test('kit importing another kit is rejected', () {
    final v = check({
      'kits/pdf/pdf_module.dart': [
        'kits/ai_translation/translation_service.dart',
      ],
    });

    expect(v, hasLength(1));
  });

  test('cross-feature import is rejected unless allowlisted', () {
    final files = {
      'features/home/presentation/pages/home_page.dart': [
        'features/quote/presentation/cubit/quote_cubit.dart',
      ],
    };

    expect(check(files), hasLength(1));
    expect(
      check(
        files,
        allowlist: const [
          AllowedImport(
            from: 'features/home/',
            to: 'features/quote/presentation/',
            reason: 'home là dashboard ghép các feature khác',
          ),
        ],
      ),
      isEmpty,
    );
  });

  test('app may import every tier', () {
    final v = check({
      'app/router/app_router.dart': [
        'features/home/presentation/pages/home_page.dart',
        'kits/pdf/pdf_core_export.dart',
        'core/navigation/root_navigator_key.dart',
      ],
    });

    expect(v, isEmpty);
  });

  test('file outside the four tiers is rejected', () {
    final v = check({
      'shared/theme/theme_cubit.dart': ['core/ui/ui.dart'],
    });

    expect(v, hasLength(1));
    expect(v.single.location, 'lib/src/shared/theme/theme_cubit.dart');
  });

  test('generated files are ignored', () {
    final v = check({
      'core/di/injection.config.dart': [
        'features/auth/presentation/cubit/login_cubit.dart',
      ],
      'rust/frb_generated.dart': [
        'features/benchmark/presentation/pages/benchmark_page.dart',
      ],
    });

    expect(v, isEmpty);
  });

  test('allowlist entry without reason is rejected', () {
    final v = check(
      {
        'features/home/presentation/pages/home_page.dart': [
          'features/quote/presentation/cubit/quote_cubit.dart',
        ],
      },
      allowlist: const [
        AllowedImport(
          from: 'features/home/',
          to: 'features/quote/presentation/',
          reason: ' ',
        ),
      ],
    );

    expect(v, hasLength(1));
    expect(v.single.location, 'tool/layer_allowlist.dart');
    expect(v.single.message, contains('lý do'));
  });

  test('unused allowlist entry is reported so the allowlist does not rot', () {
    final v = check(
      {
        'core/storage/secure_storage_service.dart': [
          'core/crypto/rust_crypto_service.dart',
        ],
      },
      allowlist: const [
        AllowedImport(
          from: 'core/storage/',
          to: 'features/auth/data/models/',
          reason: 'nợ kỹ thuật: lưu LoginResponse',
        ),
      ],
    );

    expect(v, hasLength(1));
    expect(v.single.message, contains('không còn dùng'));
  });
}
