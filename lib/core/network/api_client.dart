import 'package:dio/dio.dart';

import '../config/app_config.dart';

class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

typedef TokenProvider = String? Function();

Dio createApiClient(AppConfig config, {required TokenProvider token}) {
  final dio = Dio(
    BaseOptions(
      baseUrl: config.apiBaseUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 15),
      contentType: Headers.jsonContentType,
      responseType: ResponseType.json,
    ),
  );
  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) {
        final t = token();
        if (t != null) options.headers['Authorization'] = 'Bearer $t';
        handler.next(options);
      },
    ),
  );
  return dio;
}

/// Runs [request] and converts transport errors into [ApiException] so the
/// presentation layer never sees Dio types.
Future<T> guardApi<T>(Future<T> Function() request) async {
  try {
    return await request();
  } on DioException catch (e) {
    final status = e.response?.statusCode;
    final serverMessage = switch (e.response?.data) {
      {'message': final String m} => m,
      _ => null,
    };
    final message = serverMessage ??
        switch (e.type) {
          DioExceptionType.connectionTimeout ||
          DioExceptionType.receiveTimeout ||
          DioExceptionType.sendTimeout =>
            'The server took too long to respond.',
          DioExceptionType.connectionError =>
            'Cannot reach the server. Check the network connection.',
          DioExceptionType.badResponse => 'Server error (${status ?? '?'}).',
          _ => 'Request failed.',
        };
    throw ApiException(message, statusCode: status);
  } on FormatException {
    throw const ApiException('Unexpected response format from the server.');
  } on TypeError {
    throw const ApiException('Unexpected response format from the server.');
  }
}
