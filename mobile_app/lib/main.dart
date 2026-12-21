// Punto de entrada principal de la aplicación móvil Distrito 3D.
// Configura el cliente HTTP compartido, inyecta los 5 Providers globales
// y decide automáticamente si mostrar el Login o la app principal según la sesión JWT.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'config/api_config.dart';
import 'config/app_theme.dart';
import 'providers/auth_provider.dart';
import 'providers/calculator_provider.dart';
import 'providers/catalog_provider.dart';
import 'providers/config_provider.dart';
import 'providers/order_provider.dart';
import 'screens/login_screen.dart';
import 'screens/main_shell_screen.dart';
import 'services/api_client.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Instancia única del cliente REST compartida entre todos los Providers.
  final apiClient = ApiClient(baseUrl: ApiConfig.defaultBaseUrl);
  runApp(Distrito3DMovilApp(apiClient: apiClient));
}

/// Widget raíz que envuelve la app en MultiProvider para compartir el estado global.
class Distrito3DMovilApp extends StatelessWidget {
  final ApiClient apiClient;

  const Distrito3DMovilApp({super.key, required this.apiClient});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>(
          create: (_) => AuthProvider(apiClient: apiClient)..initialize(),
        ),
        ChangeNotifierProvider<ConfigProvider>(
          create: (_) => ConfigProvider(apiClient: apiClient),
        ),
        ChangeNotifierProvider<CatalogProvider>(
          create: (_) => CatalogProvider(apiClient: apiClient),
        ),
        ChangeNotifierProvider<CalculatorProvider>(
          create: (_) => CalculatorProvider(apiClient: apiClient),
        ),
        ChangeNotifierProvider<OrderProvider>(
          create: (_) => OrderProvider(apiClient: apiClient),
        ),
      ],
      child: MaterialApp(
        title: 'Distrito 3D Móvil',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.darkTheme,
        home: const _AuthGate(),
      ),
    );
  }
}

/// Puerta de autenticación: muestra carga inicial, la app principal si hay sesión o el Login.
class _AuthGate extends StatelessWidget {
  const _AuthGate();

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    if (auth.isInitializing) {
      return const Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.view_in_ar_rounded, size: 54, color: AppColors.primary),
              SizedBox(height: 16),
              Text(
                'Distrito 3D Móvil',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              SizedBox(height: 14),
              CircularProgressIndicator(color: AppColors.primary),
            ],
          ),
        ),
      );
    }

    if (auth.isAuthenticated) {
      return const MainShellScreen();
    }

    return const LoginScreen();
  }
}
