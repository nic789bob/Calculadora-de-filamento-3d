// Modelos del módulo de Órdenes y Saldos Pendientes (tabla ordenes compartida con PC).
import '../utils/formatters.dart';
import 'quote_item_model.dart';

/// Representa una orden de pedido confirmada con su estado de pago, abonos y envío.
class OrderModel {
  final int id;
  final String numeroOrden;
  final String fecha;
  final String diaIso;
  final String cliente;
  final String resumenItems;
  final int cantidadTotal;
  final double costoTotal;
  final double gananciaTotal;
  final double valorTotal;
  final String estadoPago;
  final double montoAbono;
  final double saldoPendiente;
  final List<QuoteItemModel> items;
  final String notas;
  final String generadoPor;
  final double costoEnvio;
  final int pasajesEnvio;

  const OrderModel({
    required this.id,
    required this.numeroOrden,
    required this.fecha,
    required this.diaIso,
    required this.cliente,
    required this.resumenItems,
    required this.cantidadTotal,
    required this.costoTotal,
    required this.gananciaTotal,
    required this.valorTotal,
    required this.estadoPago,
    required this.montoAbono,
    required this.saldoPendiente,
    required this.items,
    required this.notas,
    required this.generadoPor,
    required this.costoEnvio,
    required this.pasajesEnvio,
  });

  bool get isPagado => estadoPago == 'Pagado' || saldoPendiente.round() <= 0;
  bool get isAbonoParcial => !isPagado && montoAbono > 0;
  double get subtotalArticulos => (valorTotal - costoEnvio).clamp(0.0, double.infinity);

  factory OrderModel.fromJson(Map<String, dynamic> json) {
    final rawItems = (json['items'] as List?) ?? [];
    return OrderModel(
      id: parseIntSafe(json['id'], 0),
      numeroOrden: (json['numero_orden'] ?? '').toString(),
      fecha: (json['fecha'] ?? '').toString(),
      diaIso: (json['dia_iso'] ?? '').toString(),
      cliente: (json['cliente'] ?? 'Cliente General').toString(),
      resumenItems: (json['resumen_items'] ?? 'Pieza 3D').toString(),
      cantidadTotal: parseIntSafe(json['cantidad_total'], 1),
      costoTotal: parseDoubleSafe(json['costo_total'], 0.0),
      gananciaTotal: parseDoubleSafe(json['ganancia_total'], 0.0),
      valorTotal: parseDoubleSafe(json['valor_total'], 0.0),
      estadoPago: (json['estado_pago'] ?? 'Pendiente').toString(),
      montoAbono: parseDoubleSafe(json['monto_abono'], 0.0),
      saldoPendiente: parseDoubleSafe(json['saldo_pendiente'], 0.0),
      items: rawItems.whereType<Map<String, dynamic>>().map(QuoteItemModel.fromJson).toList(),
      notas: (json['notas'] ?? '').toString(),
      generadoPor: (json['generado_por'] ?? '').toString(),
      costoEnvio: parseDoubleSafe(json['costo_envio'], 0.0),
      pasajesEnvio: parseIntSafe(json['pasajes_envio'], 0),
    );
  }
}

/// Totales acumulados de un día o del historial (Total, Saldo Empresa, Ganancia y Pendiente).
class OrdersSummary {
  final int totalOrdenes;
  final int ordenesPagadas;
  final int ordenesPendientes;
  final int totalUnidades;
  final double totalGenerado;
  final double saldoEmpresa;
  final double gananciaLimpia;
  final double cobrado;
  final double saldoPendiente;

  const OrdersSummary({
    this.totalOrdenes = 0,
    this.ordenesPagadas = 0,
    this.ordenesPendientes = 0,
    this.totalUnidades = 0,
    this.totalGenerado = 0.0,
    this.saldoEmpresa = 0.0,
    this.gananciaLimpia = 0.0,
    this.cobrado = 0.0,
    this.saldoPendiente = 0.0,
  });

  factory OrdersSummary.fromJson(Map<String, dynamic> json) {
    return OrdersSummary(
      totalOrdenes: parseIntSafe(json['total_ordenes'], 0),
      ordenesPagadas: parseIntSafe(json['ordenes_pagadas'], 0),
      ordenesPendientes: parseIntSafe(json['ordenes_pendientes'], 0),
      totalUnidades: parseIntSafe(json['total_unidades'], 0),
      totalGenerado: parseDoubleSafe(json['total_generado'], 0.0),
      saldoEmpresa: parseDoubleSafe(json['saldo_empresa'], 0.0),
      gananciaLimpia: parseDoubleSafe(json['ganancia_limpia'], 0.0),
      cobrado: parseDoubleSafe(json['cobrado'], 0.0),
      saldoPendiente: parseDoubleSafe(json['saldo_pendiente'], 0.0),
    );
  }
}

/// Conteo de órdenes registradas en una fecha específica (para el filtro por día).
class OrderDayCount {
  final String dia;
  final int count;

  const OrderDayCount({required this.dia, required this.count});

  factory OrderDayCount.fromJson(Map<String, dynamic> json) {
    return OrderDayCount(
      dia: (json['dia'] ?? '').toString(),
      count: parseIntSafe(json['count'], 0),
    );
  }
}
