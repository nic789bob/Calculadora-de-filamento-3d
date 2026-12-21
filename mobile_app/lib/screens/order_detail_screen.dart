// Pantalla de detalle de una orden: desglose de artículos, balance financiero,
// registro de abonos (con liquidación al 100%), edición, eliminación y recibo para WhatsApp.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../config/app_theme.dart';
import '../models/order_model.dart';
import '../providers/config_provider.dart';
import '../providers/order_provider.dart';
import '../services/whatsapp_formatter.dart';
import '../utils/formatters.dart';
import '../utils/validators.dart';
import '../widgets/section_card.dart';
import '../widgets/state_views.dart';
import '../widgets/status_badge.dart';

class OrderDetailScreen extends StatelessWidget {
  final int orderId;

  const OrderDetailScreen({super.key, required this.orderId});

  Future<void> _copyReceipt(BuildContext context, OrderModel order) async {
    final text = WhatsAppFormatter.formatOrderReceipt(order);
    await Clipboard.setData(ClipboardData(text: text));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Recibo de orden copiado para WhatsApp.'),
        backgroundColor: AppColors.primaryDark,
      ),
    );
  }

  Future<void> _showPaymentDialog(BuildContext context, OrderModel order) async {
    final formKey = GlobalKey<FormState>();
    final abonoCtrl = TextEditingController(
      text: order.saldoPendiente > 0 ? order.saldoPendiente.round().toString() : '0',
    );

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.card,
        title: const Row(
          children: [
            Icon(Icons.payments_rounded, color: AppColors.secondary),
            SizedBox(width: 8),
            Text('Registrar Abono'),
          ],
        ),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Saldo pendiente actual: ${fmtCop(order.saldoPendiente)}',
                style: const TextStyle(
                  color: AppColors.warning,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: abonoCtrl,
                keyboardType: TextInputType.number,
                validator: (v) => AppValidators.positiveNumber(v, label: 'El abono'),
                decoration: const InputDecoration(
                  labelText: 'Monto a abonar ahora (COP)',
                  prefixIcon: Icon(Icons.attach_money_rounded),
                ),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () async {
                  final prov = context.read<OrderProvider>();
                  final updated = await prov.registerPayment(order.id, marcarPagado: true);
                  if (!ctx.mounted) return;
                  Navigator.of(ctx).pop();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        updated != null
                            ? 'Orden marcada como Pagada 100%.'
                            : (prov.errorMessage ?? 'Error al registrar pago.'),
                      ),
                      backgroundColor: updated != null ? AppColors.secondary : AppColors.danger,
                    ),
                  );
                },
                icon: const Icon(Icons.check_circle_rounded, color: AppColors.secondary),
                label: const Text('Liquidar 100% (Marcar Pagado)'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () async {
              if (!formKey.currentState!.validate()) return;
              final prov = context.read<OrderProvider>();
              final updated = await prov.registerPayment(
                order.id,
                abonoAdicional: parseDoubleSafe(abonoCtrl.text, 0),
              );
              if (!ctx.mounted) return;
              Navigator.of(ctx).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    updated != null
                        ? (updated.isPagado
                            ? 'Pago completado al 100%.'
                            : 'Abono registrado. Nuevo saldo: ${fmtCop(updated.saldoPendiente)}')
                        : (prov.errorMessage ?? 'Error al registrar abono.'),
                  ),
                  backgroundColor: updated != null ? AppColors.secondary : AppColors.danger,
                ),
              );
            },
            child: const Text('Guardar Abono'),
          ),
        ],
      ),
    );
  }

  Future<void> _showEditDialog(BuildContext context, OrderModel order) async {
    final formKey = GlobalKey<FormState>();
    final cliCtrl = TextEditingController(text: order.cliente);
    final notasCtrl = TextEditingController(text: order.notas);
    final envioCtrl = TextEditingController(text: order.costoEnvio.round().toString());
    final config = context.read<ConfigProvider>().config;
    final gens = {...config.generadoresOrden, if (order.generadoPor.isNotEmpty) order.generadoPor}.toList();
    String selectedGen = order.generadoPor.isNotEmpty ? order.generadoPor : gens.first;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          backgroundColor: AppColors.card,
          title: Text('Editar ${order.numeroOrden}'),
          content: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: cliCtrl,
                    validator: (v) => AppValidators.requiredText(v, label: 'Cliente', minLength: 2),
                    decoration: const InputDecoration(labelText: 'Cliente'),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: gens.contains(selectedGen) ? selectedGen : gens.first,
                    dropdownColor: AppColors.cardElevated,
                    decoration: const InputDecoration(labelText: 'Generado por'),
                    items: gens.map((g) => DropdownMenuItem(value: g, child: Text(g))).toList(),
                    onChanged: (v) => setDlgState(() => selectedGen = v ?? selectedGen),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: envioCtrl,
                    keyboardType: TextInputType.number,
                    validator: (v) => AppValidators.nonNegativeNumber(v, label: 'Envío'),
                    decoration: const InputDecoration(labelText: 'Costo de envío (COP)'),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: notasCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(labelText: 'Notas'),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancelar')),
            FilledButton(
              onPressed: () async {
                if (!formKey.currentState!.validate()) return;
                final prov = context.read<OrderProvider>();
                final updated = await prov.updateOrder(order.id, {
                  'cliente': cliCtrl.text.trim(),
                  'notas': notasCtrl.text.trim(),
                  'generado_por': selectedGen,
                  'costo_envio': parseDoubleSafe(envioCtrl.text, 0),
                });
                if (!ctx.mounted) return;
                Navigator.of(ctx).pop();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      updated != null
                          ? 'Orden actualizada correctamente.'
                          : (prov.errorMessage ?? 'Error al actualizar orden.'),
                    ),
                    backgroundColor: updated != null ? AppColors.secondary : AppColors.danger,
                  ),
                );
              },
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, OrderModel order) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.card,
        title: const Text('Eliminar Orden'),
        content: Text('¿Deseas eliminar permanentemente ${order.numeroOrden} (${order.cliente})?'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;
    final prov = context.read<OrderProvider>();
    final ok = await prov.deleteOrder(order.id);
    if (!context.mounted) return;
    if (ok) {
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Orden ${order.numeroOrden} eliminada.'),
          backgroundColor: AppColors.secondary,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final ordersProv = context.watch<OrderProvider>();
    final matches = ordersProv.orders.where((o) => o.id == orderId).toList();
    if (matches.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Detalle de Orden')),
        body: const EmptyStateView(
          icon: Icons.receipt_long_outlined,
          title: 'Orden no disponible',
          subtitle: 'La orden fue eliminada o ya no está en el filtro actual.',
        ),
      );
    }

    final order = matches.first;

    return Scaffold(
      appBar: AppBar(
        title: Text(order.numeroOrden),
        actions: [
          IconButton(
            tooltip: 'Editar orden',
            onPressed: () => _showEditDialog(context, order),
            icon: const Icon(Icons.edit_rounded),
          ),
          IconButton(
            tooltip: 'Eliminar orden',
            onPressed: () => _confirmDelete(context, order),
            icon: const Icon(Icons.delete_outline_rounded, color: AppColors.danger),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          // Cabecera de estado
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: (order.isPagado ? AppColors.secondary : AppColors.warning).withValues(alpha: 0.45),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        order.cliente,
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    StatusBadge.payment(order.estadoPago),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  '📅 ${order.fecha}${order.generadoPor.isNotEmpty ? '  ·  ✍️ ${order.generadoPor}' : ''}',
                  style: const TextStyle(color: AppColors.textSecondary, fontSize: 12.5),
                ),
                if (order.notas.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '📌 ${order.notas}',
                      style: const TextStyle(color: AppColors.textPrimary, fontSize: 12.5),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Desglose de artículos
          SectionCard(
            title: 'DETALLE DE ARTÍCULOS (${order.cantidadTotal} UNDS)',
            icon: Icons.inventory_2_outlined,
            child: order.items.isEmpty
                ? Text(
                    order.resumenItems,
                    style: const TextStyle(color: AppColors.textPrimary, fontSize: 13.5),
                  )
                : Column(
                    children: order.items.map((it) {
                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(11),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${it.referencia.isNotEmpty ? '[${it.referencia}] ' : ''}${it.producto}',
                                    style: const TextStyle(
                                      color: AppColors.textPrimary,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13.5,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    '${it.cantidadLote} und(s) x ${fmtCopShort(it.precioUnitFinal)} (${it.modoVenta})',
                                    style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              fmtCopShort(it.valorTotalExportar),
                              style: const TextStyle(
                                color: AppColors.primary,
                                fontWeight: FontWeight.w800,
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
          ),
          const SizedBox(height: 12),

          // Desglose financiero y contable
          SectionCard(
            title: 'BALANCE FINANCIERO DE LA ORDEN',
            icon: Icons.account_balance_wallet_outlined,
            accentColor: AppColors.secondary,
            child: Column(
              children: [
                _row('Subtotal Artículos', fmtCop(order.subtotalArticulos)),
                if (order.costoEnvio > 0)
                  _row(
                    'Envío Bogotá${order.pasajesEnvio > 0 ? ' (${order.pasajesEnvio} pasajes)' : ''}',
                    fmtCop(order.costoEnvio),
                    color: AppColors.primary,
                  ),
                const Divider(height: 18),
                _row('VALOR TOTAL ORDEN', fmtCop(order.valorTotal), bold: true),
                _row('Total Abonado', fmtCop(order.montoAbono), color: AppColors.secondary, bold: true),
                _row(
                  'SALDO PENDIENTE',
                  fmtCop(order.saldoPendiente),
                  color: order.isPagado ? AppColors.secondary : AppColors.warning,
                  bold: true,
                ),
                const Divider(height: 18),
                _row('Saldo Empresa (Material + Envío)', fmtCop(order.costoTotal), color: AppColors.accent),
                _row('Ganancia Limpia Taller', fmtCop(order.gananciaTotal), color: AppColors.secondary),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Acciones principales
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _copyReceipt(context, order),
                  icon: const Icon(Icons.copy_rounded, size: 18),
                  label: const Text('Recibo WhatsApp'),
                ),
              ),
              if (!order.isPagado) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: AppColors.secondary),
                    onPressed: () => _showPaymentDialog(context, order),
                    icon: const Icon(Icons.payments_rounded, size: 18),
                    label: const Text('Registrar Abono'),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _row(String label, String value, {Color? color, bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: bold ? AppColors.textPrimary : AppColors.textSecondary,
                fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
                fontSize: 13.5,
              ),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              color: color ?? AppColors.textPrimary,
              fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
              fontSize: bold ? 15 : 13.5,
            ),
          ),
        ],
      ),
    );
  }
}
