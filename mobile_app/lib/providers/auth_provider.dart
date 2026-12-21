// Provider de autenticación (gestión de estado con ChangeNotifier).
// Controla el inicio y cierre de sesión, la persistencia del token JWT, la URL del servidor
// y la reconexión automática por Internet desde cualquier red (4G/5G u otro Wi-Fi).
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/api_config.dart';
import '../models/user_model.dart';
import '../services/api_client.dart';
import '../services/auth_service.dart';
import '../services/remote_discovery_service.dart';

/// Estado global del usuario autenticado y de la conexión con el backend.
class AuthProvider extends ChangeNotifier {
  static const String _prefKeyToken = 'distrito3d_auth_token';

  final ApiClient apiClient;
  final AuthService _authService;

  UserModel? _user;
  HealthInfo? _healthInfo;
  String _remoteLinkKey = '';
  bool _autoRemoteEnabled = false;
  bool _isDiscovering = false;
  bool _isInitializing = true;
  bool _isLoading = false;
  String? _errorMessage;

  AuthProvider({required this.apiClient}) : _authService = AuthService(apiClient) {
    // Conecta el failover automático para que cualquier pantalla se recupere al cambiar de red
    apiClient.onConnectionLost = _tryAutoDiscoverAndReconnect;
  }

  UserModel? get user => _user;
  HealthInfo? get healthInfo => _healthInfo;
  String get remoteLinkKey => _remoteLinkKey;
  bool get autoRemoteEnabled => _autoRemoteEnabled;
  bool get isDiscovering => _isDiscovering;
  bool get isInitializing => _isInitializing;
  bool get isLoading => _isLoading;
  bool get isAuthenticated => _user != null && (apiClient.token?.isNotEmpty ?? false);
  String? get errorMessage => _errorMessage;
  String get serverUrl => apiClient.baseUrl;
  bool get isUsingRemoteHttps => serverUrl.startsWith('https://');
  bool get _isEmulatorOnlyUrl => serverUrl.contains('10.0.2.2');

  void clearError() {
    if (_errorMessage != null) {
      _errorMessage = null;
      notifyListeners();
    }
  }

  /// Restaura URL, clave de enlace remoto y sesión JWT.
  /// En celulares físicos con clave remota, prioriza descubrir el túnel HTTPS del PC Principal
  /// para evitar esperas innecesarias contra la IP de emulador (10.0.2.2).
  Future<void> initialize() async {
    _isInitializing = true;
    notifyListeners();

    try {
      final savedUrl = await ApiConfig.loadBaseUrl();
      _remoteLinkKey = await ApiConfig.loadRemoteLinkKey();
      _autoRemoteEnabled = await ApiConfig.loadAutoRemoteEnabled();
      apiClient.updateBaseUrl(savedUrl);

      final prefs = await SharedPreferences.getInstance();
      final savedToken = prefs.getString(_prefKeyToken);

      if (_autoRemoteEnabled && _remoteLinkKey.isNotEmpty && _isEmulatorOnlyUrl) {
        // Celular físico recién instalado: descubrir el PC por Internet primero
        await _tryAutoDiscoverAndReconnect();
        if (_healthInfo == null) {
          // Respaldo rápido por si corre en un emulador Android local
          try {
            final raw = await apiClient.get(
              '/api/health',
              authenticated: false,
              allowFailover: false,
              customTimeout: const Duration(seconds: 2),
            );
            _healthInfo = HealthInfo.fromJson(raw);
          } catch (_) {
            _healthInfo = null;
          }
        }
      } else {
        // 1. Probar la URL guardada rápidamente
        try {
          final raw = await apiClient.get(
            '/api/health',
            authenticated: false,
            allowFailover: false,
            customTimeout: const Duration(seconds: 4),
          );
          _healthInfo = HealthInfo.fromJson(raw);
        } catch (_) {
          _healthInfo = null;
        }

        // 2. Si no respondió (ej. salió del Wi-Fi o el PC reinició el túnel), descubrir por Internet
        if (_healthInfo == null && _autoRemoteEnabled && _remoteLinkKey.isNotEmpty) {
          await _tryAutoDiscoverAndReconnect();
        }
      }

      // 3. Si había token JWT guardado, validar la sesión contra el servidor activo
      if (savedToken != null && savedToken.isNotEmpty) {
        apiClient.updateToken(savedToken);
        try {
          _user = await _authService.fetchMe();
        } on ApiException catch (e) {
          if (e.isUnauthorized) {
            await prefs.remove(_prefKeyToken);
            apiClient.updateToken(null);
            _user = null;
          }
        }
      }
    } finally {
      _isInitializing = false;
      notifyListeners();
    }
  }

  /// Consulta el canal cifrado de la nube y reconecta el ApiClient a la URL HTTPS vigente del PC.
  Future<bool> _tryAutoDiscoverAndReconnect() async {
    if (_isDiscovering || !_autoRemoteEnabled || _remoteLinkKey.trim().isEmpty) {
      return false;
    }
    _isDiscovering = true;
    try {
      final discovered = await RemoteDiscoveryService.discover(_remoteLinkKey);
      if (discovered == null || discovered.url.isEmpty) {
        return false;
      }
      final prevUrl = apiClient.baseUrl;
      apiClient.updateBaseUrl(discovered.url);
      try {
        final raw = await apiClient.get(
          '/api/health',
          authenticated: false,
          allowFailover: false,
          customTimeout: const Duration(seconds: 8),
        );
        _healthInfo = HealthInfo.fromJson(raw);
        await ApiConfig.saveBaseUrl(discovered.url);
        notifyListeners();
        return true;
      } catch (_) {
        apiClient.updateBaseUrl(prevUrl);
        return false;
      }
    } finally {
      _isDiscovering = false;
    }
  }

  /// Permite forzar la detección remota desde el diálogo de servidor con 1 toque.
  Future<HealthInfo> discoverRemotePcNow({String? overrideKey}) async {
    final keyToUse = (overrideKey ?? _remoteLinkKey).trim();
    if (keyToUse.isEmpty) {
      throw const ApiException('Ingresa la clave de enlace remoto configurada en tu PC Principal.');
    }

    _remoteLinkKey = await ApiConfig.saveRemoteLinkKey(keyToUse);
    _autoRemoteEnabled = true;
    await ApiConfig.saveAutoRemoteEnabled(true);
    notifyListeners();

    final discovered = await RemoteDiscoveryService.discover(keyToUse);
    if (discovered == null) {
      throw const ApiException(
        'No se encontró un enlace activo en la nube. Verifica que el backend en tu PC Principal esté encendido y tenga la misma clave remota.',
      );
    }

    final savedUrl = await ApiConfig.saveBaseUrl(discovered.url);
    apiClient.updateBaseUrl(savedUrl);
    final info = await _authService.checkHealth();
    _healthInfo = info;
    notifyListeners();
    return info;
  }

  Future<void> setAutoRemoteConfig({required bool enabled, required String key}) async {
    _autoRemoteEnabled = enabled;
    _remoteLinkKey = await ApiConfig.saveRemoteLinkKey(key);
    await ApiConfig.saveAutoRemoteEnabled(enabled);
    notifyListeners();
  }

  Future<HealthInfo?> refreshHealth() async {
    try {
      _healthInfo = await _authService.checkHealth();
      notifyListeners();
      return _healthInfo;
    } catch (_) {
      _healthInfo = null;
      notifyListeners();
      return null;
    }
  }

  Future<HealthInfo> updateServerUrl(String newUrl) async {
    final saved = await ApiConfig.saveBaseUrl(newUrl);
    apiClient.updateBaseUrl(saved);
    notifyListeners();
    final info = await _authService.checkHealth();
    _healthInfo = info;
    notifyListeners();
    return info;
  }

  Future<void> resetServerUrl() async {
    final def = await ApiConfig.resetBaseUrl();
    apiClient.updateBaseUrl(def);
    await refreshHealth();
  }

  /// Envía credenciales a /api/auth/login, guarda el token JWT y actualiza el estado global.
  Future<bool> login({required String email, required String password}) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      // Si aún no hay conexión confirmada con el PC, intentar autodescubrimiento remoto antes del login
      if (_healthInfo == null && _autoRemoteEnabled && _remoteLinkKey.isNotEmpty) {
        await _tryAutoDiscoverAndReconnect();
      }

      final result = await _authService.login(email: email, password: password);
      apiClient.updateToken(result.token);
      _user = result.user;

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefKeyToken, result.token);

      await refreshHealth();
      return true;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      return false;
    } catch (_) {
      _errorMessage = 'No se pudo iniciar sesión. Intenta nuevamente.';
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> register({
    required String nombre,
    required String email,
    required String password,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      if (_healthInfo == null && _autoRemoteEnabled && _remoteLinkKey.isNotEmpty) {
        await _tryAutoDiscoverAndReconnect();
      }

      final result = await _authService.register(
        nombre: nombre,
        email: email,
        password: password,
      );
      apiClient.updateToken(result.token);
      _user = result.user;

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefKeyToken, result.token);

      await refreshHealth();
      return true;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      return false;
    } catch (_) {
      _errorMessage = 'No se pudo crear la cuenta. Intenta nuevamente.';
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Elimina el token guardado localmente y regresa al usuario a la pantalla de Login.
  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefKeyToken);
    apiClient.updateToken(null);
    _user = null;
    _errorMessage = null;
    notifyListeners();
  }
}
