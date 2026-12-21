// Servicio de autenticación: consulta estado del servidor, login, registro y perfil JWT.
import '../models/user_model.dart';
import 'api_client.dart';

/// Resultado devuelto al iniciar sesión o registrarse (token JWT + datos del usuario).
class AuthResult {
  final String token;
  final UserModel user;

  const AuthResult({required this.token, required this.user});
}

/// Información del servidor y base de datos devuelta por GET /api/health.
class HealthInfo {
  final String engine;
  final bool sharedWithDesktop;
  final String databaseLabel;
  final int productos;
  final int ordenes;
  final int cotizaciones;

  const HealthInfo({
    required this.engine,
    required this.sharedWithDesktop,
    required this.databaseLabel,
    required this.productos,
    required this.ordenes,
    required this.cotizaciones,
  });

  factory HealthInfo.fromJson(Map<String, dynamic> json) {
    final db = (json['database'] as Map<String, dynamic>?) ?? const {};
    final counts = (json['counts'] as Map<String, dynamic>?) ?? const {};
    return HealthInfo(
      engine: (db['engine'] ?? 'sqlite').toString(),
      sharedWithDesktop: db['sharedWithDesktop'] == true,
      databaseLabel: (db['databaseLabel'] ?? 'Conectado').toString(),
      productos: (counts['productos'] as num?)?.toInt() ?? 0,
      ordenes: (counts['ordenes'] as num?)?.toInt() ?? 0,
      cotizaciones: (counts['cotizaciones'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Consume los endpoints /api/health y /api/auth/* del backend.
class AuthService {
  final ApiClient _api;

  AuthService(this._api);

  Future<HealthInfo> checkHealth() async {
    final data = await _api.get('/api/health', authenticated: false);
    return HealthInfo.fromJson(data);
  }

  Future<AuthResult> login({
    required String email,
    required String password,
  }) async {
    final data = await _api.post(
      '/api/auth/login',
      authenticated: false,
      body: {
        'email': email.trim(),
        'password': password,
      },
    );
    return AuthResult(
      token: (data['token'] ?? '').toString(),
      user: UserModel.fromJson((data['user'] as Map<String, dynamic>?) ?? const {}),
    );
  }

  Future<AuthResult> register({
    required String nombre,
    required String email,
    required String password,
  }) async {
    final data = await _api.post(
      '/api/auth/register',
      authenticated: false,
      body: {
        'nombre': nombre.trim(),
        'email': email.trim(),
        'password': password,
      },
    );
    return AuthResult(
      token: (data['token'] ?? '').toString(),
      user: UserModel.fromJson((data['user'] as Map<String, dynamic>?) ?? const {}),
    );
  }

  Future<UserModel> fetchMe() async {
    final data = await _api.get('/api/auth/me');
    return UserModel.fromJson((data['user'] as Map<String, dynamic>?) ?? const {});
  }
}
