// Cliente HTTP centralizado para consumir la API REST del backend Node.js.
// Se encarga de enviar el token JWT, controlar tiempos de espera, traducir errores HTTP
// y reintentar automáticamente si el celular cambia de red (Wi-Fi <-> 4G/5G) descubriendo el enlace remoto.
import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

/// Excepción controlada para mostrar mensajes de error claros en la interfaz.
class ApiException implements Exception {
  final String message;
  final int? statusCode;

  const ApiException(this.message, {this.statusCode});

  bool get isUnauthorized => statusCode == 401;

  @override
  String toString() => message;
}

/// Encapsula peticiones GET, POST, PUT, PATCH y DELETE usando JSON y cabecera Bearer JWT.
class ApiClient {
  String _baseUrl;
  String? _token;
  final http.Client _http;
  final Duration timeout;

  /// Callback opcional que intenta redescubrir el PC por Internet cuando falla la red actual.
  Future<bool> Function()? onConnectionLost;

  ApiClient({
    required String baseUrl,
    String? token,
    http.Client? httpClient,
    this.timeout = const Duration(seconds: 12),
    this.onConnectionLost,
  }) : _baseUrl = baseUrl.trim().endsWith('/')
           ? baseUrl.trim().substring(0, baseUrl.trim().length - 1)
           : baseUrl.trim(),
       _token = token?.trim(),
       _http = httpClient ?? http.Client();

  String get baseUrl => _baseUrl;
  String? get token => _token;

  void updateBaseUrl(String newUrl) {
    final trimmed = newUrl.trim();
    _baseUrl = trimmed.endsWith('/')
        ? trimmed.substring(0, trimmed.length - 1)
        : trimmed;
  }

  void updateToken(String? newToken) {
    _token = newToken;
  }

  Map<String, String> _headers({bool authenticated = true}) {
    final headers = <String, String>{
      'Content-Type': 'application/json; charset=utf-8',
      'Accept': 'application/json',
    };
    if (authenticated && _token != null && _token!.isNotEmpty) {
      headers['Authorization'] = 'Bearer $_token';
    }
    return headers;
  }

  Uri _buildUri(String path, [Map<String, String>? queryParams]) {
    final cleanPath = path.startsWith('/') ? path : '/$path';
    final uri = Uri.parse('$_baseUrl$cleanPath');
    if (queryParams == null || queryParams.isEmpty) return uri;
    return uri.replace(queryParameters: queryParams);
  }

  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, String>? queryParams,
    bool authenticated = true,
    bool allowFailover = true,
    Duration? customTimeout,
  }) async {
    return _send(
      () => _http.get(
        _buildUri(path, queryParams),
        headers: _headers(authenticated: authenticated),
      ),
      allowFailover: allowFailover,
      customTimeout: customTimeout,
    );
  }

  Future<Map<String, dynamic>> post(
    String path, {
    Map<String, dynamic>? body,
    bool authenticated = true,
    bool allowFailover = true,
  }) async {
    return _send(
      () => _http.post(
        _buildUri(path),
        headers: _headers(authenticated: authenticated),
        body: jsonEncode(body ?? const {}),
      ),
      allowFailover: allowFailover,
    );
  }

  Future<Map<String, dynamic>> put(
    String path, {
    Map<String, dynamic>? body,
    bool authenticated = true,
    bool allowFailover = true,
  }) async {
    return _send(
      () => _http.put(
        _buildUri(path),
        headers: _headers(authenticated: authenticated),
        body: jsonEncode(body ?? const {}),
      ),
      allowFailover: allowFailover,
    );
  }

  Future<Map<String, dynamic>> patch(
    String path, {
    Map<String, dynamic>? body,
    bool authenticated = true,
    bool allowFailover = true,
  }) async {
    return _send(
      () => _http.patch(
        _buildUri(path),
        headers: _headers(authenticated: authenticated),
        body: jsonEncode(body ?? const {}),
      ),
      allowFailover: allowFailover,
    );
  }

  Future<Map<String, dynamic>> delete(
    String path, {
    bool authenticated = true,
    bool allowFailover = true,
  }) async {
    return _send(
      () => _http.delete(
        _buildUri(path),
        headers: _headers(authenticated: authenticated),
      ),
      allowFailover: allowFailover,
    );
  }

  /// Ejecuta la petición HTTP, valida el código de respuesta y, si cae la conexión,
  /// intenta reconectar automáticamente al túnel HTTPS del PC Principal.
  Future<Map<String, dynamic>> _send(
    Future<http.Response> Function() request, {
    bool allowFailover = true,
    Duration? customTimeout,
  }) async {
    try {
      return await _executeOnce(request, customTimeout: customTimeout);
    } on ApiException catch (e) {
      // Reintentar autodescubrimiento si hubo fallo de red, timeout o túnel Cloudflare caído (502/503/52x/530)
      final isTunnelDown = e.statusCode == null ||
          const {502, 503, 521, 522, 524, 530}.contains(e.statusCode);
      if (allowFailover && isTunnelDown && onConnectionLost != null) {
        final switched = await onConnectionLost!();
        if (switched) {
          return _executeOnce(request, customTimeout: customTimeout);
        }
      }
      rethrow;
    }
  }

  Future<Map<String, dynamic>> _executeOnce(
    Future<http.Response> Function() request, {
    Duration? customTimeout,
  }) async {
    try {
      final response = await request().timeout(customTimeout ?? timeout);
      Map<String, dynamic> decoded = {};
      if (response.bodyBytes.isNotEmpty) {
        final rawText = utf8.decode(response.bodyBytes);
        final parsed = jsonDecode(rawText);
        if (parsed is Map<String, dynamic>) {
          decoded = parsed;
        }
      }

      if (response.statusCode >= 200 && response.statusCode < 300) {
        return decoded;
      }

      final errorMsg =
          (decoded['error'] ??
                  decoded['message'] ??
                  'Error del servidor (${response.statusCode}).')
              .toString();
      throw ApiException(errorMsg, statusCode: response.statusCode);
    } on ApiException {
      rethrow;
    } on TimeoutException {
      if (_baseUrl.contains('10.0.2.2')) {
        throw const ApiException(
          'No se encontró el servidor del PC Principal. Verifica que el PC esté encendido con Internet y vuelve a intentar.',
        );
      }
      throw ApiException(
        'Tiempo de espera agotado al conectar con $_baseUrl. Verifica que el PC Principal esté encendido.',
      );
    } on FormatException {
      throw const ApiException(
        'La respuesta del servidor no tiene un formato JSON válido.',
      );
    } catch (_) {
      if (_baseUrl.contains('10.0.2.2')) {
        throw const ApiException(
          'No se pudo conectar al PC Principal. Verifica que esté encendido con el servidor activo y reintenta.',
        );
      }
      throw ApiException(
        'No se pudo conectar con el servidor ($_baseUrl). Verifica que el PC Principal esté encendido.',
      );
    }
  }
}
