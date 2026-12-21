import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:distrito3d_movil/config/app_theme.dart';
import 'package:distrito3d_movil/models/config_model.dart';
import 'package:distrito3d_movil/models/product_model.dart';
import 'package:distrito3d_movil/providers/auth_provider.dart';
import 'package:distrito3d_movil/providers/calculator_provider.dart';
import 'package:distrito3d_movil/screens/login_screen.dart';
import 'package:distrito3d_movil/services/api_client.dart';
import 'package:distrito3d_movil/services/pricing_engine.dart';
import 'package:distrito3d_movil/services/remote_discovery_service.dart';
import 'package:distrito3d_movil/utils/formatters.dart';
import 'package:distrito3d_movil/utils/validators.dart';

void main() {
  group('PricingEngine — Paridad exacta con Distrito 3D PC', () {
    final config = AppConfigModel.defaults();

    test('Calcula costos PLA, luz, adicionales, margen y mayoreo al peso COP', () {
      // Caso idéntico a REF-001 (LLAVERO YAMAHA): 1.97g, 0h 14m 48s, cadena ($200), margen 400%
      final res = PricingEngine.calculate(
        gramos: 1.97,
        horas: 0,
        minutos: 14,
        segundos: 48,
        usaCadena: true,
        usaBolsa: false,
        llevaPintura: false,
        llevaBarniz: false,
        costoOtros: 0,
        margenPct: 400,
        montoExtra: 0,
        modoVenta: 'Unidades',
        cantidadLote: 1,
        config: config,
      );

      expect(res.costoMaterial, closeTo(108.35, 0.01));
      expect(res.costoTiempo, closeTo(123.33, 0.05));
      expect(res.costoAdicionales, 200.0);
      expect(res.costoProduccionUnit, closeTo(431.68, 0.05));
      expect(res.precioVentaUnit, closeTo(2158.42, 0.05));
      expect(res.tiempoFormateado, '0h 14m 48s');
    });

    test('Aplica descuento de mayoreo después de la ganancia', () {
      final res = PricingEngine.calculate(
        gramos: 20,
        horas: 1,
        minutos: 30,
        segundos: 0,
        usaCadena: false,
        usaBolsa: true,
        llevaPintura: false,
        llevaBarniz: false,
        costoOtros: 0,
        margenPct: 150,
        montoExtra: 0,
        modoVenta: 'Mayoreo',
        cantidadLote: 24,
        config: config,
      );

      // Costo base: 20*55 (1100) + 1.5*500 (750) + 300 = 2150; Precio detal = 5375; 24 unds = 9% desc
      expect(res.costoProduccionUnit, closeTo(2150.0, 0.01));
      expect(res.precioVentaUnit, closeTo(5375.0, 0.01));
      expect(res.descuentoMayoreoPct, 9.0);
      expect(res.precioUnitMayoreo, closeTo(5375.0 * 0.91, 0.01));
    });
  });

  group('CalculatorProvider — Carrito multi-referencia y envío Bogotá', () {
    test('Suma múltiples productos y conserva invariante Total = Saldo Empresa + Ganancia Limpia', () {
      final config = AppConfigModel.defaults();
      final calc = CalculatorProvider(apiClient: ApiClient(baseUrl: 'http://localhost:3000'));

      final p1 = ProductModel.fromJson({
        'id': 1,
        'referencia': 'REF-001',
        'producto': 'Llavero Yamaha',
        'costo_produccion_unit': 500,
        'precio_venta_unit': 2500,
        'ganancia_unit_normal': 2000,
      });

      calc.addProductToCart(p1, config, quantity: 12, mode: 'Mayoreo');
      calc.setShippingFares(2, config); // 2 * 3550 = 7100

      final total = calc.grandTotal(config);
      final saldoEmp = calc.totalEmpresaSaldo(config);
      final ganancia = calc.totalCleanProfit();

      expect(calc.shippingCost(config), 7100.0);
      expect(total, closeTo(saldoEmp + ganancia, 0.01));
      // El envío no infla la ganancia limpia
      expect(ganancia, closeTo((2500 * 0.95 - 500) * 12, 0.01));
    });
  });

  group('Formateadores y Validadores', () {
    test('fmtCop formatea pesos colombianos con separador de miles', () {
      expect(fmtCop(3550), '\$3.550 COP');
      expect(fmtCop(139258), '\$139.258 COP');
    });

    test('AppValidators valida usuarios, correos y contraseñas correctamente', () {
      expect(AppValidators.email('invalido'), isNotNull);
      expect(AppValidators.email('calanicolas608@gmail.com'), isNull);
      expect(AppValidators.loginIdentifier('operador'), isNull);
      expect(AppValidators.loginIdentifier('calanicolas608@gmail.com'), isNull);
      expect(AppValidators.loginIdentifier('ab'), isNotNull);
      expect(AppValidators.password('123'), isNotNull);
      expect(AppValidators.password('8545'), isNull);
      expect(AppValidators.password('1034777548'), isNull);
    });
  });

  testWidgets('LoginScreen valida campos vacíos al intentar ingresar', (tester) async {
    final auth = AuthProvider(apiClient: ApiClient(baseUrl: 'http://localhost:3000'));

    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>.value(
        value: auth,
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: const LoginScreen(),
        ),
      ),
    );

    expect(find.text('Distrito 3D Móvil'), findsOneWidget);
    final submitBtn = find.text('Ingresar al Sistema');
    expect(submitBtn, findsOneWidget);

    await tester.ensureVisible(submitBtn);
    await tester.pumpAndSettle();
    await tester.tap(submitBtn);
    await tester.pumpAndSettle();

    expect(find.text('Ingresa tu usuario o correo electrónico.'), findsOneWidget);
    expect(find.text('Ingresa tu contraseña.'), findsOneWidget);
  });

  test('RemoteDiscoveryService deriva tema opaco y rechaza tokens alterados', () {
    final topic = RemoteDiscoveryService.deriveTopic('clave-prueba-remota-2026');
    expect(topic.startsWith('d3dm_'), isTrue);
    expect(topic.length, 33);
    expect(RemoteDiscoveryService.decryptToken('D3DM1:invalido', 'clave-prueba-remota-2026'), isNull);
  });
}
