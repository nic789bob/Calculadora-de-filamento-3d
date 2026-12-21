// Pantalla de inicio (Dashboard): muestra estado de sincronización con PC, resumen financiero,
// accesos rápidos, conteos del catálogo y la lista de órdenes recientes.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../config/app_theme.dart';
import '../providers/auth_provider.dart';
import '../providers/calculator_provider.dart';
import '../providers/catalog_provider.dart';
import '../providers/config_provider.dart';
import '../providers/order_provider.dart';
import '../utils/formatters.dart';
import '../widgets/status_badge.dart';
import 'custom_order_screen.dart';
import 'order_detail_screen.dart';
import 'product_form_screen.dart';
import 'quotes_history_screen.dart';

class HomeScreen extends StatelessWidget {
  final ValueChanged<int> onNavigateTab;
  final Future<void> Function() onRefreshAll;

  const HomeScreen({
    super.key,
    required this.onNavigateTab,
    required this.onRefreshAll,
  });

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final catalog = context.watch<CatalogProvider>();
    final orders = context.watch<OrderProvider>();
    final calc = context.watch<CalculatorProvider>();
    final config = context.watch<ConfigProvider>().config;

    final user = auth.user;
    final health = auth.healthInfo;
    final summary = orders.summary;
    final recentOrders = orders.orders.take(4).toList();
    final firstName = (user?.nombre ?? 'Operador').split(' ').first;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: RefreshIndicator(
        onRefresh: onRefreshAll,
        color: AppColors.primary,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            // Cabecera editorial Navy con resumen flotante limpio
            SliverToBoxAdapter(
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 74),
                    decoration: const BoxDecoration(
                      color: AppColors.navy,
                      borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
                    ),
                    child: SafeArea(
                      bottom: false,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              CircleAvatar(
                                radius: 20,
                                backgroundColor: AppColors.primary.withValues(alpha: 0.25),
                                child: Text(
                                  firstName.isNotEmpty ? firstName[0].toUpperCase() : 'D',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 16,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 11),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Hola, $firstName',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 18,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: -0.2,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Row(
                                      children: [
                                        Container(
                                          width: 7,
                                          height: 7,
                                          decoration: BoxDecoration(
                                            color: health != null
                                                ? const Color(0xFF34D399)
                                                : const Color(0xFFFBBF24),
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: Text(
                                            health?.databaseLabel ?? 'Distrito 3D Móvil',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: Colors.white.withValues(alpha: 0.76),
                                              fontSize: 12,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: 'Historial de cotizaciones',
                                onPressed: () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => QuotesHistoryScreen(
                                        onQuoteLoadedToCart: () => onNavigateTab(2),
                                        onOrderCreated: () => onNavigateTab(3),
                                      ),
                                    ),
                                  );
                                },
                                icon: const Icon(Icons.history_rounded, color: Colors.white),
                              ),
                              IconButton(
                                tooltip: 'Sincronizar datos',
                                onPressed: onRefreshAll,
                                icon: const Icon(Icons.refresh_rounded, color: Colors.white),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Tarjeta Hero Financiera flotante (una sola superficie oscura limpia)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 118, 16, 0),
                    child: Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: AppColors.card,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: AppColors.border),
                        boxShadow: AppColors.softShadow,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Text(
                                'Total generado en el sistema',
                                style: TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const Spacer(),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: AppColors.primary.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  '${summary.totalOrdenes} órdenes',
                                  style: const TextStyle(
                                    color: AppColors.primary,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            fmtCop(summary.totalGenerado),
                            style: const TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 27,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -0.6,
                            ),
                          ),
                          const SizedBox(height: 14),
                          const Divider(),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: _heroSubMetric(
                                  label: 'Ganancia limpia',
                                  value: fmtCopShort(summary.gananciaLimpia),
                                  color: AppColors.secondary,
                                ),
                              ),
                              Container(width: 1, height: 30, color: AppColors.border),
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.only(left: 12),
                                  child: _heroSubMetric(
                                    label: 'Saldo empresa',
                                    value: fmtCopShort(summary.saldoEmpresa),
                                    color: AppColors.accent,
                                  ),
                                ),
                              ),
                              Container(width: 1, height: 30, color: AppColors.border),
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.only(left: 12),
                                  child: _heroSubMetric(
                                    label: 'Por cobrar',
                                    value: fmtCopShort(summary.saldoPendiente),
                                    color: summary.saldoPendiente > 0
                                        ? AppColors.warning
                                        : AppColors.secondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Contenido principal con respiración visual
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 28),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  // Accesos rápidos (sin cajas anidadas)
                  const Text(
                    'Accesos rápidos',
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _quickActionTile(
                          icon: Icons.calculate_rounded,
                          label: 'Cotizar',
                          color: AppColors.primary,
                          onTap: () => onNavigateTab(2),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _quickActionTile(
                          icon: Icons.add_box_rounded,
                          label: 'Producto',
                          color: AppColors.secondary,
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(builder: (_) => const ProductFormScreen()),
                            );
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _quickActionTile(
                          icon: Icons.auto_awesome_rounded,
                          label: 'Especial',
                          color: AppColors.accent,
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(builder: (_) => const CustomOrderScreen()),
                            );
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _quickActionTile(
                          icon: Icons.description_outlined,
                          label: 'Historial',
                          color: AppColors.warning,
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => QuotesHistoryScreen(
                                  onQuoteLoadedToCart: () => onNavigateTab(2),
                                  onOrderCreated: () => onNavigateTab(3),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // Resumen operativo compacto (2 tarjetas navegables)
                  Row(
                    children: [
                      Expanded(
                        child: _summaryLinkCard(
                          icon: Icons.inventory_2_rounded,
                          color: AppColors.primary,
                          title: 'Catálogo 3D',
                          value: '${catalog.allProducts.length} refs',
                          subtitle: 'PLA ${fmtCopShort(config.costosBase.costoPorGramoPla)}/g',
                          onTap: () => onNavigateTab(1),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _summaryLinkCard(
                          icon: Icons.receipt_long_rounded,
                          color: AppColors.accent,
                          title: 'Cotizaciones',
                          value: '${calc.savedQuotes.length} guard.',
                          subtitle: '${summary.ordenesPendientes} órd. con saldo',
                          onTap: () => onNavigateTab(3),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),

                  // Encabezado de Órdenes recientes
                  Row(
                    children: [
                      const Text(
                        'Órdenes recientes',
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const Spacer(),
                      TextButton(
                        onPressed: () => onNavigateTab(3),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          minimumSize: const Size(0, 32),
                        ),
                        child: const Text('Ver todas'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // Lista agrupada limpia en una sola tarjeta oscura
                  Container(
                    decoration: BoxDecoration(
                      color: AppColors.card,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: AppColors.border),
                      boxShadow: AppColors.softShadow,
                    ),
                    child: recentOrders.isEmpty
                        ? const Padding(
                            padding: EdgeInsets.symmetric(vertical: 28, horizontal: 16),
                            child: Center(
                              child: Text(
                                'Aún no hay órdenes registradas en el sistema.',
                                style: TextStyle(color: AppColors.textSecondary, fontSize: 13.5),
                              ),
                            ),
                          )
                        : Column(
                            children: List.generate(recentOrders.length, (idx) {
                              final order = recentOrders[idx];
                              final isLast = idx == recentOrders.length - 1;
                              return Column(
                                children: [
                                  InkWell(
                                    onTap: () {
                                      Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) => OrderDetailScreen(orderId: order.id),
                                        ),
                                      );
                                    },
                                    borderRadius: BorderRadius.vertical(
                                      top: idx == 0 ? const Radius.circular(18) : Radius.zero,
                                      bottom: isLast ? const Radius.circular(18) : Radius.zero,
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 13,
                                      ),
                                      child: Row(
                                        children: [
                                          Container(
                                            width: 40,
                                            height: 40,
                                            decoration: BoxDecoration(
                                              color: (order.isPagado
                                                      ? AppColors.secondary
                                                      : AppColors.warning)
                                                  .withValues(alpha: 0.11),
                                              borderRadius: BorderRadius.circular(12),
                                            ),
                                            child: Icon(
                                              order.isPagado
                                                  ? Icons.check_circle_outline_rounded
                                                  : Icons.schedule_rounded,
                                              color: order.isPagado
                                                  ? AppColors.secondary
                                                  : AppColors.warning,
                                              size: 20,
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  order.cliente,
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    color: AppColors.textPrimary,
                                                    fontWeight: FontWeight.w700,
                                                    fontSize: 14,
                                                  ),
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  '${order.numeroOrden} · ${order.resumenItems}',
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    color: AppColors.textSecondary,
                                                    fontSize: 12,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(width: 10),
                                          Column(
                                            crossAxisAlignment: CrossAxisAlignment.end,
                                            children: [
                                              Text(
                                                fmtCopShort(order.valorTotal),
                                                style: const TextStyle(
                                                  color: AppColors.textPrimary,
                                                  fontWeight: FontWeight.w800,
                                                  fontSize: 14,
                                                ),
                                              ),
                                              const SizedBox(height: 4),
                                              StatusBadge.payment(order.estadoPago),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  if (!isLast) const Divider(indent: 66, endIndent: 14),
                                ],
                              );
                            }),
                          ),
                  ),
                ]),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _heroSubMetric({
    required String label,
    required String value,
    required Color color,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: AppColors.textMuted,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 3),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }

  Widget _quickActionTile({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
          boxShadow: AppColors.softShadow,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.11),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _summaryLinkCard({
    required IconData icon,
    required Color color,
    required String title,
    required String value,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
          boxShadow: AppColors.softShadow,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 18, color: color),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, size: 18, color: AppColors.textMuted),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              value,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.textMuted,
                fontSize: 11.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
