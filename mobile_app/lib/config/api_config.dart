// Configuración de la dirección (URL) del backend REST y del enlace remoto automático por Internet.
// Permite guardar en el teléfono tanto una URL manual como la clave de autodescubrimiento cifrado.
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ApiConfig {
  static const String _prefKeyBaseUrl = 'distrito3d_api_base_url';
  static const String _prefKeyRemoteLinkKey = 'distrito3d_remote_link_key';
  static const String _prefKeyAutoRemote = 'distrito3d_auto_remote_enabled';

  /// Clave de enlace remoto opcional inyectada al compilar con --dart-define=REMOTE_LINK_KEY=...
  /// (mantiene el código fuente sin secretos hardcodeados).
  static String get defaultRemoteLinkKey =>
      const String.fromEnvironment('REMOTE_LINK_KEY').trim();

  /// URL por defecto inteligente según plataforma:
  /// - Web: http://localhost:3000
  /// - Emulador Android: http://10.0.2.2:3000 (apunta al localhost del PC)
  /// - iOS Simulator / Desktop: http://localhost:3000
  static String get defaultBaseUrl {
    const fromDefine = String.fromEnvironment('API_BASE_URL');
    if (fromDefine.isNotEmpty) return _normalizeUrl(fromDefine);
    if (kIsWeb) return 'http://localhost:3000';
    if (defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:3000';
    }
    return 'http://localhost:3000';
  }

  static String _normalizeUrl(String raw) {
    final trimmed = raw.trim();
    if (trimmed.endsWith('/')) {
      return trimmed.substring(0, trimmed.length - 1);
    }
    return trimmed;
  }

  /// Recupera la URL guardada por el usuario o usa la dirección por defecto.
  static Future<String> loadBaseUrl() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_prefKeyBaseUrl);
    if (saved != null && saved.trim().isNotEmpty) {
      return _normalizeUrl(saved);
    }
    return defaultBaseUrl;
  }

  /// Guarda una nueva URL del servidor para futuras aperturas de la app.
  static Future<String> saveBaseUrl(String url) async {
    final normalized = _normalizeUrl(url);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefKeyBaseUrl, normalized);
    return normalized;
  }

  static Future<String> resetBaseUrl() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefKeyBaseUrl);
    return defaultBaseUrl;
  }

  /// Recupera la clave de enlace remoto (para detectar el PC por Internet desde 4G/5G u otro Wi-Fi).
  static Future<String> loadRemoteLinkKey() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_prefKeyRemoteLinkKey);
    if (saved != null && saved.trim().isNotEmpty) {
      return saved.trim();
    }
    return defaultRemoteLinkKey;
  }

  static Future<String> saveRemoteLinkKey(String key) async {
    final clean = key.trim();
    final prefs = await SharedPreferences.getInstance();
    if (clean.isEmpty) {
      await prefs.remove(_prefKeyRemoteLinkKey);
    } else {
      await prefs.setString(_prefKeyRemoteLinkKey, clean);
    }
    return clean;
  }

  static Future<bool> loadAutoRemoteEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getBool(_prefKeyAutoRemote);
    if (saved != null) return saved;
    return defaultRemoteLinkKey.isNotEmpty;
  }

  static Future<void> saveAutoRemoteEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefKeyAutoRemote, enabled);
  }
}
