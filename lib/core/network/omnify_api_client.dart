import 'dart:io';

import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_config.dart';
import '../security/network_security_guard.dart';

/// Public HaidarPlay API client. No Telegram-issued app ID, login, Firebase
/// bearer token, or other credential is sent to this API.
final omnifyDioProvider = Provider<Dio>((ref) {
  final dio = Dio(
      BaseOptions(
      baseUrl: AppConfig.apiBaseUrl,
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 30),
      headers: const <String, String>{'Accept': 'application/json'},
    ),
  );

  if (!kIsWeb) {
    final adapter = dio.httpClientAdapter;
    if (adapter is IOHttpClientAdapter) {
      adapter.createHttpClient = () {
        final client = HttpClient();
        client.findProxy = (_) => 'DIRECT';
        client.maxConnectionsPerHost = 12;
        client.idleTimeout = const Duration(seconds: 90);
        client.connectionTimeout = const Duration(seconds: 15);
        return client;
      };
    }
  }

  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) async {
        if (options.uri.scheme.toLowerCase() != 'https' ||
            options.uri.host.trim().isEmpty) {
          return handler.reject(
            DioException(
              requestOptions: options,
              type: DioExceptionType.cancel,
              message: 'Koneksi API harus menggunakan HTTPS.',
            ),
          );
        }
        final security = await NetworkSecurityService.ensureSafe();
        if (security.isBlocked) {
          return handler.reject(
            DioException(
              requestOptions: options,
              type: DioExceptionType.cancel,
              error: NetworkSecurityBlockedException(security),
              message: security.title,
            ),
          );
        }
        handler.next(options);
      },
    ),
  );

  return dio;
});
