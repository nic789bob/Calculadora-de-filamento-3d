// Generador de mensajes listos para copiar y enviar por WhatsApp (cotizaciones y recibos de orden).
import '../models/order_model.dart';
import '../models/quote_item_model.dart';
import '../utils/formatters.dart';

/// Formatea textos comerciales idénticos a los de Distrito 3D PC para clientes.
class WhatsAppFormatter {
  static String formatQuotation({
    required String cliente,
    required List<QuoteItemModel> items,
    double costoEnvio = 0.0,
    int pasajesEnvio = 0,
    String? fecha,
  }) {
    final f = (fecha == null || fecha.isEmpty) ? fmtFechaAhora12h() : fecha;
    final cli = cliente.trim().isEmpty ? 'Cliente General' : cliente.trim();
    final lines = <String>[
      '================================================',
      '         COTIZACIÓN - DISTRITO 3D',
      '================================================',
      '📅 Fecha:      $f',
      '👤 Cliente:    $cli',
    ];

    if (items.length == 1) {
      final it = items.first;
      lines.add('🛍️ Modalidad:  Venta por ${it.modoVenta}');
      if (it.referencia.isNotEmpty && it.referencia.toUpperCase() != 'SIN-REF') {
        lines.add('🏷️ Referencia: ${it.referencia}');
      }
      lines.add('🧩 Producto:   ${it.producto}');
      lines.add('------------------------------------------------');
      lines.add('🔹 Precio Unitario:        ${fmtCop(it.precioVentaUnit)}');
      if (it.descuentoMayoreoPct > 0) {
        lines.add('🏷️ Descuento Mayoreo:      ${fmtDecimal(it.descuentoMayoreoPct)}%');
        lines.add('🔹 Precio Unit. Mayoreo:   ${fmtCop(it.precioUnitFinal)}');
      }
      lines.add('📦 Cantidad Cotizada:      ${it.cantidadLote} unidad(es)');
      lines.add('------------------------------------------------');
      if (costoEnvio > 0) {
        final det = pasajesEnvio > 0 ? ' ($pasajesEnvio pasaje(s) Bogotá)' : ' (Bogotá)';
        lines.add('🔹 Subtotal Producto:      ${fmtCop(it.valorTotalExportar)}');
        lines.add('🚚 Envío$det: ${fmtCop(costoEnvio)}');
      }
      lines.add('💰 VALOR TOTAL COTIZACIÓN: ${fmtCop(it.valorTotalExportar + costoEnvio)}');
      lines.add('================================================');
    } else {
      lines.add('------------------------------------------------');
      lines.add('📦 DETALLE DE REFERENCIAS COTIZADAS:');
      for (int i = 0; i < items.length; i++) {
        final it = items[i];
        final refTag = it.referencia.isNotEmpty && it.referencia.toUpperCase() != 'SIN-REF'
            ? '[${it.referencia}] '
            : '';
        final descInfo = it.descuentoMayoreoPct > 0
            ? ' (${fmtDecimal(it.descuentoMayoreoPct)}% desc. mayoreo)'
            : ' (Precio por Unidades)';
        lines.add('  ${i + 1}. $refTag${it.producto} (${it.modoVenta})');
        lines.add('     • Cantidad: ${it.cantidadLote} und(s) x ${fmtCop(it.precioUnitFinal)} c/u$descInfo');
        lines.add('     • Subtotal: ${fmtCop(it.valorTotalExportar)}');
      }
      final totalUnds = items.fold<int>(0, (acc, e) => acc + e.cantidadLote);
      final subtotal = items.fold<double>(0.0, (acc, e) => acc + e.valorTotalExportar);
      lines.add('------------------------------------------------');
      lines.add('📦 Total Unidades:         $totalUnds unds (${items.length} refs)');
      if (costoEnvio > 0) {
        final det = pasajesEnvio > 0 ? ' ($pasajesEnvio pasaje(s) Bogotá)' : ' (Bogotá)';
        lines.add('🔹 Subtotal Artículos:     ${fmtCop(subtotal)}');
        lines.add('🚚 Envío$det: ${fmtCop(costoEnvio)}');
      }
      lines.add('💰 VALOR TOTAL COTIZACIÓN: ${fmtCop(subtotal + costoEnvio)}');
      lines.add('================================================');
    }

    lines.add('📌 Cotización informativa — ¡Quedamos atentos para confirmar tu pedido en Distrito 3D!');
    return lines.join('\n');
  }

  static String formatOrderReceipt(OrderModel order) {
    final estadoTxt = order.isPagado
        ? '✅ Pagado (100% Cancelado)'
        : order.isAbonoParcial
            ? '🟡 Abono Parcial'
            : '⏳ Pendiente de Pago';

    final lines = <String>[
      '================================================',
      '         ORDEN DE PEDIDO - DISTRITO 3D',
      '================================================',
      '📦 Orden N°:     ${order.numeroOrden}',
      '📅 Fecha:        ${order.fecha}',
      '👤 Cliente:      ${order.cliente}',
    ];
    if (order.generadoPor.isNotEmpty) {
      lines.add('✍️ Generado por: ${order.generadoPor}');
    }
    if (order.notas.isNotEmpty) {
      lines.add('📌 Notas:        ${order.notas}');
    }
    lines.add('------------------------------------------------');
    lines.add('DETALLE DEL PEDIDO:');
    if (order.items.isNotEmpty) {
      for (int i = 0; i < order.items.length; i++) {
        final it = order.items[i];
        final refTag = it.referencia.isNotEmpty && it.referencia.toUpperCase() != 'SIN-REF'
            ? '[${it.referencia}] '
            : '';
        lines.add('${i + 1}. $refTag${it.producto}');
        lines.add('   Cant: ${it.cantidadLote} und(s) x ${fmtCop(it.precioUnitFinal)} = ${fmtCop(it.valorTotalExportar)}');
      }
    } else {
      lines.add(order.resumenItems);
    }
    lines.add('------------------------------------------------');
    if (order.costoEnvio > 0) {
      final det = order.pasajesEnvio > 0 ? ' (${order.pasajesEnvio} pasaje(s) Bogotá)' : ' (Bogotá)';
      lines.add('🔹 Subtotal Artículos: ${fmtCop(order.subtotalArticulos)}');
      lines.add('🚚 Envío$det: ${fmtCop(order.costoEnvio)}');
    }
    lines.add('💰 VALOR TOTAL ORDEN:  ${fmtCop(order.valorTotal)}');
    lines.add('------------------------------------------------');
    lines.add('ESTADO DE PAGO: $estadoTxt');
    lines.add('  💵 Total Abonado:    ${fmtCop(order.montoAbono)}');
    lines.add(
      order.isPagado
          ? '  ✅ SALDO PENDIENTE:  \$0 COP (Al día)'
          : '  ⚠️ SALDO PENDIENTE:  ${fmtCop(order.saldoPendiente)}',
    );
    lines.add('================================================');
    lines.add('¡Gracias por confiar en Distrito 3D!');
    return lines.join('\n');
  }
}
