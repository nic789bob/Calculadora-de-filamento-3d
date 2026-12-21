// Pantalla de Órdenes y Saldos Pendientes: filtra por día, estado de pago y búsqueda,
// muestra las 5 tarjetas financieras (Total, Empresa, Ganancia, Cobrado, Pendiente) y abre el detalle.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../config/app_theme.dart';
import '../providers/order_provider.dart';
import '../utils/formatters.dart';
import '../widgets/kpi_metric_card.dart';
import '../widgets/state_views.dart';
import '../widgets/status_badge.dart';
import 'custom_order_screen.dart';
import 'order_detail_screen.dart';

class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key});

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ordersProv = context.watch<OrderProvider>();
    final summary = ordersProv.summary;

    return Scaffold(
      appBar: AppBar(
        title: Text('Órdenes (${ordersProv.orders.length})'),
        actions: [
          IconButton(
            tooltip: 'Actualizar órdenes',
            onPressed: () => ordersProv.loadOrders(refreshDays: true),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const CustomOrderScreen()),
          );
        },
        backgroundColor: AppColors.accent,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.auto_awesome_rounded),
        label: const Text('Orden Personalizada'),
      ),
      body: RefreshIndicator(
        onRefresh: () => ordersProv.loadOrders(refreshDays: true),
        color: AppColors.primary,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 92),
          children: [
            // Búsqueda + Selector de Día
            TextField(
              controller: _searchCtrl,
              onSubmitted: ordersProv.setSearchQuery,
              onChanged: (v) {
                if (v.isEmpty && ordersProv.searchQuery.isNotEmpty) {
                  ordersProv.setSearchQuery('');
                }
              },
              decoration: InputDecoration(
                hintText: 'Buscar por ORD-XXXX, cliente, producto o responsable...',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_searchCtrl.text.isNotEmpty)
                      IconButton(
                        onPressed: () {
                          _searchCtrl.clear();
                          ordersProv.setSearchQuery('');
                        },
                        icon: const Icon(Icons.close_rounded),
                      ),
                    IconButton(
                      onPressed: () => ordersProv.setSearchQuery(_searchCtrl.text),
                      icon: const Icon(Icons.arrow_forward_rounded, color: AppColors.primary),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),

            // Filtros: Día + Estado de Pago
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: ordersProv.selectedDay,
                    isExpanded: true,
                    dropdownColor: AppColors.cardElevated,
                    decoration: const InputDecoration(
                      labelText: 'Filtrar por día',
                      contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    ),
                    items: [
                      const DropdownMenuItem(value: '', child: Text('Todos los días')),
                      ...ordersProv.availableDays.map(
                        (d) => DropdownMenuItem(
                          value: d.dia,
                          child: Text('${d.dia} (${d.count} órd.)'),
                        ),
                      ),
                    ],
                    onChanged: (v) => ordersProv.setDayFilter(v ?? ''),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: ['Todos', 'Pendientes', 'Pagados'].map((st) {
                  final selected = ordersProv.selectedStatus == st;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(
                        st == 'Pendientes'
                            ? 'Pendientes / Abono'
                            : st == 'Pagados'
                                ? 'Pagados 100%'
                                : 'Todos',
                      ),
                      selected: selected,
                      onSelected: (_) => ordersProv.setStatusFilter(st),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 12),

            // 5 Tarjetas Financieras (Scroll Horizontal compacto)
            SizedBox(
              height: 106,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  SizedBox(
                    width: 162,
                    child: KpiMetricCard(
                      label: 'Total Generado',
                      value: fmtCopShort(summary.totalGenerado),
                      icon: Icons.payments_rounded,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 162,
                    child: KpiMetricCard(
                      label: 'Saldo Empresa',
                      value: fmtCopShort(summary.saldoEmpresa),
                      icon: Icons.business_rounded,
                      color: AppColors.accent,
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 162,
                    child: KpiMetricCard(
                      label: 'Ganancia Limpia',
                      value: fmtCopShort(summary.gananciaLimpia),
                      icon: Icons.trending_up_rounded,
                      color: AppColors.secondary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 162,
                    child: KpiMetricCard(
                      label: 'Cobrado',
                      value: fmtCopShort(summary.cobrado),
                      icon: Icons.check_circle_outline_rounded,
                      color: AppColors.secondary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 162,
                    child: KpiMetricCard(
                      label: 'Saldo Pendiente',
                      value: fmtCopShort(summary.saldoPendiente),
                      icon: Icons.warning_amber_rounded,
                      color: summary.saldoPendiente > 0 ? AppColors.warning : AppColors.secondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Lista de órdenes
            if (ordersProv.isLoading && ordersProv.orders.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 40),
                child: LoadingView(message: 'Cargando órdenes...'),
              )
            else if (ordersProv.errorMessage != null && ordersProv.orders.isEmpty)
              ErrorStateView(
                message: ordersProv.errorMessage!,
                onRetry: () => ordersProv.loadOrders(refreshDays: true),
              )
            else if (ordersProv.orders.isEmpty)
              const EmptyStateView(
                icon: Icons.receipt_long_outlined,
                title: 'No hay órdenes en este filtro',
                subtitle: 'Crea una orden desde el Cotizador 3D o usando el botón de Orden Personalizada.',
              )
            else
              ...ordersProv.orders.map((order) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: InkWell(
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => OrderDetailScreen(orderId: order.id),
                        ),
                      );
                    },
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.card,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: order.isPagado
                              ? AppColors.secondary.withValues(alpha: 0.35)
                              : AppColors.border,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                order.numeroOrden,
                                style: const TextStyle(
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13.5,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  order.cliente,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: AppColors.textPrimary,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 15,
                                  ),
                                ),
                              ),
                              StatusBadge.payment(order.estadoPago),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            order.resumenItems,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: AppColors.textSecondary, fontSize: 12.5),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Text(
                                order.fecha,
                                style: const TextStyle(color: AppColors.textMuted, fontSize: 11.5),
                              ),
                              if (order.generadoPor.isNotEmpty) ...[
                                const Text(' · ', style: TextStyle(color: AppColors.textMuted)),
                                Expanded(
                                  child: Text(
                                    order.generadoPor,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(color: AppColors.textMuted, fontSize: 11.5),
                                  ),
                                ),
                              ] else
                                const Spacer(),
                              if (order.costoEnvio > 0)
                                Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: Text(
                                    '🚚 ${fmtCopShort(order.costoEnvio)}',
                                    style: const TextStyle(color: AppColors.primary, fontSize: 11.5, fontWeight: FontWeight.w600),
                                  ),
                                ),
                            ],
                          ),
                          const Divider(height: 16),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Total: ${fmtCopShort(order.valorTotal)}',
                                style: const TextStyle(
                                  color: AppColors.textPrimary,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14,
                                ),
                              ),
                              Text(
                                'Abonado: ${fmtCopShort(order.montoAbono)}',
                                style: const TextStyle(
                                  color: AppColors.secondary,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12.5,
                                ),
                              ),
                              Text(
                                'Saldo: ${fmtCopShort(order.saldoPendiente)}',
                                style: TextStyle(
                                  color: order.saldoPendiente > 0 ? AppColors.warning : AppColors.secondary,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}
