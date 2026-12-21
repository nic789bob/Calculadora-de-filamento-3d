// Contenedor principal con barra de navegación inferior (Inicio, Catálogo, Cotizar, Órdenes, Ajustes).
// Al entrar autenticado, precarga en paralelo la configuración, el catálogo, las cotizaciones y las órdenes.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../config/app_theme.dart';
import '../providers/auth_provider.dart';
import '../providers/calculator_provider.dart';
import '../providers/catalog_provider.dart';
import '../providers/config_provider.dart';
import '../providers/order_provider.dart';
import 'calculator_screen.dart';
import 'catalog_screen.dart';
import 'home_screen.dart';
import 'orders_screen.dart';
import 'settings_screen.dart';

class MainShellScreen extends StatefulWidget {
  const MainShellScreen({super.key});

  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends State<MainShellScreen> {
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadInitialData();
    });
  }

  Future<void> _loadInitialData() async {
    if (!mounted) return;
    final auth = context.read<AuthProvider>();
    final config = context.read<ConfigProvider>();
    final catalog = context.read<CatalogProvider>();
    final orders = context.read<OrderProvider>();
    final calc = context.read<CalculatorProvider>();

    await Future.wait([
      auth.refreshHealth(),
      config.loadConfig(),
      catalog.loadProducts(),
      orders.loadOrders(),
      calc.loadSavedQuotes(),
    ]);
  }

  void _navigateToTab(int index) {
    setState(() => _currentIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    final cartCount = context.watch<CalculatorProvider>().cartCount;

    final pages = [
      HomeScreen(onNavigateTab: _navigateToTab, onRefreshAll: _loadInitialData),
      CatalogScreen(onGoToCalculator: () => _navigateToTab(2)),
      CalculatorScreen(onOrderCreated: () => _navigateToTab(3)),
      const OrdersScreen(),
      const SettingsScreen(),
    ];

    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: pages,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: _navigateToTab,
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard_rounded),
            label: 'Inicio',
          ),
          const NavigationDestination(
            icon: Icon(Icons.inventory_2_outlined),
            selectedIcon: Icon(Icons.inventory_2_rounded),
            label: 'Catálogo',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: cartCount > 0,
              label: Text('$cartCount'),
              backgroundColor: AppColors.secondary,
              child: const Icon(Icons.calculate_outlined),
            ),
            selectedIcon: Badge(
              isLabelVisible: cartCount > 0,
              label: Text('$cartCount'),
              backgroundColor: AppColors.secondary,
              child: const Icon(Icons.calculate_rounded),
            ),
            label: 'Cotizar',
          ),
          const NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long_rounded),
            label: 'Órdenes',
          ),
          const NavigationDestination(
            icon: Icon(Icons.tune_outlined),
            selectedIcon: Icon(Icons.tune_rounded),
            label: 'Ajustes',
          ),
        ],
      ),
    );
  }
}
