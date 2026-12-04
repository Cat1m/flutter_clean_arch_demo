// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format width=80

// **************************************************************************
// InjectableConfigGenerator
// **************************************************************************

// ignore_for_file: type=lint
// coverage:ignore-file

// ignore_for_file: no_leading_underscores_for_library_prefixes
import 'package:dio/dio.dart' as _i361;
import 'package:get_it/get_it.dart' as _i174;
import 'package:go_router/go_router.dart' as _i583;
import 'package:injectable/injectable.dart' as _i526;
import 'package:shared_preferences/shared_preferences.dart' as _i460;

import '../../features/auth/data/datasources/auth_client.dart' as _i190;
import '../../features/auth/presentation/bloc/login_cubit.dart' as _i281;
import '../../features/auth/repository/auth_repository.dart' as _i871;
import '../../features/auth/repository/auth_repository_impl.dart' as _i932;
import '../../features/quote/cubit/quote_cubit.dart' as _i422;
import '../../features/quote/data/datasources/quote_client.dart' as _i917;
import '../../features/quote/repositories/quote_repository.dart' as _i48;
import '../../features/quote/repositories/quote_repository_impl.dart' as _i922;
import '../../features/user/data/datasources/user_client.dart' as _i840;
import '../../features/user/presentation/bloc/user_cubit.dart' as _i434;
import '../../features/user/repository/user_repository.dart' as _i480;
import '../../features/user/repository/user_repository_impl.dart' as _i57;
import '../../shared/data/remote/file_upload_service.dart' as _i931;
import '../../shared/theme/theme_cubit.dart' as _i0;
import '../ai/firebase_ai_translation_service.dart' as _i147;
import '../ai/translation_service.dart' as _i816;
import '../auth/interceptors/auth_interceptor.dart' as _i164;
import '../auth/interceptors/token_interceptor.dart' as _i823;
import '../crypto/pin_lock_service.dart' as _i1008;
import '../crypto/rust_crypto_service.dart' as _i763;
import '../error/error_cubit.dart' as _i538;
import '../error/error_event_service.dart' as _i860;
import '../navigation/router_module.dart' as _i358;
import '../network/cache_store.dart' as _i705;
import '../network/dio_client.dart' as _i667;
import '../network/network_service.dart' as _i1025;
import '../pdf/domain/i_pdf_service.dart' as _i979;
import '../pdf/infrastructure/pdf_font_helper.dart' as _i589;
import '../pdf/infrastructure/pdf_service_impl.dart' as _i916;
import '../storage/secure_storage_service.dart' as _i666;
import '../storage/settings_service.dart' as _i112;
import 'register_module.dart' as _i291;

extension GetItInjectableX on _i174.GetIt {
  // initializes the registration of main-scope dependencies inside of GetIt
  Future<_i174.GetIt> init({
    String? environment,
    _i526.EnvironmentFilter? environmentFilter,
  }) async {
    final gh = _i526.GetItHelper(this, environment, environmentFilter);
    final registerModule = _$RegisterModule();
    final routerModule = _$RouterModule();
    gh.singleton<_i589.PdfFontHelper>(() => registerModule.pdfFontHelper);
    gh.lazySingleton<_i1008.PinLockService>(() => _i1008.PinLockService());
    gh.lazySingleton<_i763.RustCryptoService>(() => _i763.RustCryptoService());
    await gh.lazySingletonAsync<_i460.SharedPreferences>(
      () => registerModule.prefs,
      preResolve: true,
    );
    gh.lazySingleton<_i860.ErrorEventService>(
      () => _i860.ErrorEventService(),
      dispose: (i) => i.dispose(),
    );
    gh.lazySingleton<_i583.GoRouter>(() => routerModule.router);
    gh.lazySingleton<_i1025.NetworkService>(
      () => _i1025.NetworkService(),
      dispose: (i) => i.dispose(),
    );
    gh.lazySingleton<_i979.IPdfService>(() => _i916.PdfServiceImpl());
    gh.lazySingleton<_i816.TranslationService>(
      () => _i147.FirebaseAiTranslationService(),
    );
    gh.lazySingleton<_i705.CacheStore>(() => _i705.InMemoryCacheStore());
    gh.lazySingleton<_i666.SecureStorageService>(
      () => _i666.SecureStorageService(gh<_i763.RustCryptoService>()),
    );
    gh.lazySingleton<_i705.CacheStore>(
      () => _i705.SharedPrefsCacheStore(gh<_i460.SharedPreferences>()),
      instanceName: 'persistent',
    );
    gh.lazySingleton<_i112.SettingsService>(
      () => _i112.SettingsService(gh<_i460.SharedPreferences>()),
    );
    gh.lazySingleton<_i0.ThemeCubit>(
      () => _i0.ThemeCubit(gh<_i460.SharedPreferences>()),
    );
    gh.lazySingleton<_i538.ErrorCubit>(
      () => _i538.ErrorCubit(gh<_i860.ErrorEventService>()),
    );
    gh.lazySingleton<_i164.AuthInterceptor>(
      () => _i164.AuthInterceptor(gh<_i666.SecureStorageService>()),
    );
    gh.lazySingleton<_i823.TokenInterceptor>(
      () => _i823.TokenInterceptor(
        gh<_i666.SecureStorageService>(),
        gh<_i860.ErrorEventService>(),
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
    gh.lazySingleton<_i190.AuthClient>(
      () => registerModule.authClient(gh<_i361.Dio>()),
    );
    gh.lazySingleton<_i840.UserClient>(
      () => registerModule.userClient(gh<_i361.Dio>()),
    );
    gh.lazySingleton<_i917.QuoteClient>(
      () => registerModule.quoteClient(gh<_i361.Dio>()),
    );
    gh.lazySingleton<_i480.UserRepository>(
      () => _i57.UserRepositoryImpl(gh<_i840.UserClient>()),
    );
    gh.lazySingleton<_i931.FileUploadService>(
      () => _i931.FileUploadService(gh<_i361.Dio>()),
    );
    gh.lazySingleton<_i871.AuthRepository>(
      () => _i932.AuthRepositoryImpl(
        gh<_i190.AuthClient>(),
        gh<_i666.SecureStorageService>(),
        gh<_i112.SettingsService>(),
      ),
    );
    gh.lazySingleton<_i48.QuoteRepository>(
      () => _i922.QuoteRepositoryImpl(gh<_i917.QuoteClient>()),
    );
    gh.factory<_i434.UserCubit>(
      () => _i434.UserCubit(gh<_i480.UserRepository>()),
    );
    gh.singleton<_i281.LoginCubit>(
      () => _i281.LoginCubit(
        gh<_i871.AuthRepository>(),
        gh<_i860.ErrorEventService>(),
      ),
    );
    gh.factory<_i422.QuoteCubit>(
      () => _i422.QuoteCubit(
        gh<_i48.QuoteRepository>(),
        gh<_i816.TranslationService>(),
      ),
    );
    return this;
  }
}

class _$RegisterModule extends _i291.RegisterModule {}

class _$RouterModule extends _i358.RouterModule {}
