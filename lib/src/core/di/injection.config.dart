// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format width=80

// **************************************************************************
// InjectableConfigGenerator
// **************************************************************************

// ignore_for_file: type=lint
// coverage:ignore-file

// ignore_for_file: no_leading_underscores_for_library_prefixes
import 'package:connectivity_plus/connectivity_plus.dart' as _i895;
import 'package:dio/dio.dart' as _i361;
import 'package:get_it/get_it.dart' as _i174;
import 'package:go_router/go_router.dart' as _i583;
import 'package:injectable/injectable.dart' as _i526;
import 'package:shared_preferences/shared_preferences.dart' as _i460;

import '../../app/router/app_router.dart' as _i180;
import '../../features/auth/data/datasources/auth_client.dart' as _i190;
import '../../features/auth/data/datasources/auth_refresh_client.dart' as _i299;
import '../../features/auth/presentation/cubit/login_cubit.dart' as _i69;
import '../../features/auth/repository/auth_repository.dart' as _i871;
import '../../features/auth/repository/auth_repository_impl.dart' as _i932;
import '../../features/auth/repository/auth_token_refresher.dart' as _i196;
import '../../features/quote/data/datasources/quote_client.dart' as _i917;
import '../../features/quote/presentation/cubit/quote_cubit.dart' as _i337;
import '../../features/quote/repository/quote_repository.dart' as _i57;
import '../../features/quote/repository/quote_repository_impl.dart' as _i816;
import '../../features/user/data/datasources/user_client.dart' as _i840;
import '../../features/user/presentation/cubit/user_cubit.dart' as _i617;
import '../../features/user/repository/user_repository.dart' as _i480;
import '../../features/user/repository/user_repository_impl.dart' as _i57;
import '../../kits/ai_translation/firebase_ai_translation_service.dart'
    as _i774;
import '../../kits/ai_translation/translation_service.dart' as _i563;
import '../../kits/pdf/domain/i_pdf_service.dart' as _i559;
import '../../kits/pdf/infrastructure/pdf_font_helper.dart' as _i329;
import '../../kits/pdf/infrastructure/pdf_service_impl.dart' as _i129;
import '../../kits/pdf/pdf_module.dart' as _i639;
import '../../kits/rust_crypto/pin_lock_service.dart' as _i558;
import '../../kits/rust_crypto/rust_crypto_service.dart' as _i493;
import '../auth/interceptors/auth_interceptor.dart' as _i164;
import '../auth/interceptors/token_interceptor.dart' as _i823;
import '../auth/token_refresher.dart' as _i599;
import '../error/error_cubit.dart' as _i538;
import '../error/error_event_service.dart' as _i860;
import '../network/cache_store.dart' as _i705;
import '../network/dio_client.dart' as _i667;
import '../network/network_service.dart' as _i1025;
import '../storage/cipher_service.dart' as _i727;
import '../storage/secure_storage_service.dart' as _i666;
import '../storage/settings_service.dart' as _i112;
import '../ui/theme/theme_cubit.dart' as _i967;
import 'register_module.dart' as _i291;

extension GetItInjectableX on _i174.GetIt {
  // initializes the registration of main-scope dependencies inside of GetIt
  Future<_i174.GetIt> init({
    String? environment,
    _i526.EnvironmentFilter? environmentFilter,
  }) async {
    final gh = _i526.GetItHelper(this, environment, environmentFilter);
    final pdfModule = _$PdfModule();
    final routerModule = _$RouterModule();
    final registerModule = _$RegisterModule();
    gh.singleton<_i329.PdfFontHelper>(() => pdfModule.pdfFontHelper);
    gh.lazySingleton<_i583.GoRouter>(() => routerModule.router);
    await gh.lazySingletonAsync<_i460.SharedPreferences>(
      () => registerModule.prefs,
      preResolve: true,
    );
    gh.lazySingleton<_i895.Connectivity>(() => registerModule.connectivity);
    gh.lazySingleton<_i860.ErrorEventService>(
      () => _i860.ErrorEventService(),
      dispose: (i) => i.dispose(),
    );
    gh.lazySingleton<_i558.PinLockService>(() => _i558.PinLockService());
    gh.lazySingleton<_i727.CipherService>(() => _i493.RustCryptoService());
    gh.lazySingleton<_i563.TranslationService>(
      () => _i774.FirebaseAiTranslationService(),
    );
    gh.lazySingleton<_i361.Dio>(
      () => registerModule.bareDio(),
      instanceName: 'bare',
    );
    gh.lazySingleton<_i1025.NetworkService>(
      () => _i1025.NetworkService(gh<_i895.Connectivity>()),
      dispose: (i) => i.dispose(),
    );
    gh.lazySingleton<_i299.AuthRefreshClient>(
      () => _i299.AuthRefreshClient(gh<_i361.Dio>(instanceName: 'bare')),
    );
    gh.lazySingleton<_i599.TokenRefresher>(
      () => _i196.AuthTokenRefresher(gh<_i299.AuthRefreshClient>()),
    );
    gh.lazySingleton<_i705.CacheStore>(() => _i705.InMemoryCacheStore());
    gh.lazySingleton<_i559.IPdfService>(() => _i129.PdfServiceImpl());
    gh.lazySingleton<_i705.CacheStore>(
      () => _i705.SharedPrefsCacheStore(gh<_i460.SharedPreferences>()),
      instanceName: 'persistent',
    );
    gh.lazySingleton<_i112.SettingsService>(
      () => _i112.SettingsService(gh<_i460.SharedPreferences>()),
    );
    gh.lazySingleton<_i967.ThemeCubit>(
      () => _i967.ThemeCubit(gh<_i460.SharedPreferences>()),
    );
    gh.lazySingleton<_i538.ErrorCubit>(
      () => _i538.ErrorCubit(gh<_i860.ErrorEventService>()),
    );
    gh.lazySingleton<_i666.SecureStorageService>(
      () => _i666.SecureStorageService(gh<_i727.CipherService>()),
    );
    gh.lazySingleton<_i164.AuthInterceptor>(
      () => _i164.AuthInterceptor(gh<_i666.SecureStorageService>()),
    );
    gh.lazySingleton<_i823.TokenInterceptor>(
      () => _i823.TokenInterceptor(
        gh<_i666.SecureStorageService>(),
        gh<_i860.ErrorEventService>(),
        gh<_i599.TokenRefresher>(),
        gh<_i361.Dio>(instanceName: 'bare'),
      ),
    );
    gh.lazySingleton<_i667.DioClient>(
      () => registerModule.dioClient(
        gh<_i164.AuthInterceptor>(),
        gh<_i823.TokenInterceptor>(),
        gh<_i1025.NetworkService>(),
        gh<_i860.ErrorEventService>(),
      ),
    );
    gh.lazySingleton<_i361.Dio>(
      () => registerModule.dio(gh<_i667.DioClient>()),
    );
    gh.lazySingleton<_i190.AuthClient>(() => _i190.AuthClient(gh<_i361.Dio>()));
    gh.lazySingleton<_i917.QuoteClient>(
      () => _i917.QuoteClient(gh<_i361.Dio>()),
    );
    gh.lazySingleton<_i840.UserClient>(() => _i840.UserClient(gh<_i361.Dio>()));
    gh.lazySingleton<_i480.UserRepository>(
      () => _i57.UserRepositoryImpl(gh<_i840.UserClient>()),
    );
    gh.lazySingleton<_i871.AuthRepository>(
      () => _i932.AuthRepositoryImpl(
        gh<_i190.AuthClient>(),
        gh<_i666.SecureStorageService>(),
        gh<_i112.SettingsService>(),
        gh<_i705.CacheStore>(),
        gh<_i705.CacheStore>(instanceName: 'persistent'),
      ),
    );
    gh.factory<_i617.UserCubit>(
      () => _i617.UserCubit(gh<_i480.UserRepository>()),
    );
    gh.lazySingleton<_i57.QuoteRepository>(
      () => _i816.QuoteRepositoryImpl(gh<_i917.QuoteClient>()),
    );
    gh.factory<_i337.QuoteCubit>(
      () => _i337.QuoteCubit(
        gh<_i57.QuoteRepository>(),
        gh<_i563.TranslationService>(),
      ),
    );
    gh.singleton<_i69.LoginCubit>(
      () => _i69.LoginCubit(
        gh<_i871.AuthRepository>(),
        gh<_i860.ErrorEventService>(),
      ),
    );
    return this;
  }
}

class _$PdfModule extends _i639.PdfModule {}

class _$RouterModule extends _i180.RouterModule {}

class _$RegisterModule extends _i291.RegisterModule {}
