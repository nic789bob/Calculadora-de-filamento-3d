// Modelo de una cotización multi-referencia guardada en el historial de la base de datos.
import '../utils/formatters.dart';
import 'quote_item_model.dart';

/// Cotización persistida con cliente, lista de piezas, envío opcional y totales financieros.
class QuoteModel {
  final int id;
  final String codigo;
  final String fecha;
  final String cliente;
  final String notas;
  final bool aplicarMayoreoGlobal;
  final int cantidadTotal;
  final double subtotalProductos;
  final double costoEnvio;
  final int pasajesEnvio;
  final double costoTotal;
  final double gananciaTotal;
  final double valorTotal;
  final List<QuoteItemModel> items;
  final String creadoPor;

  const QuoteModel({
    required this.id,
    required this.codigo,
    required this.fecha,
    required this.cliente,
    required this.notas,
    required this.aplicarMayoreoGlobal,
    required this.cantidadTotal,
    required this.subtotalProductos,
    required this.costoEnvio,
    required this.pasajesEnvio,
    required this.costoTotal,
    required this.gananciaTotal,
    required this.valorTotal,
    required this.items,
    required this.creadoPor,
  });

  factory QuoteModel.fromJson(Map<String, dynamic> json) {
    final rawItems = (json['items'] as List?) ?? [];
    return QuoteModel(
      id: parseIntSafe(json['id'], 0),
      codigo: (json['codigo'] ?? '').toString(),
      fecha: (json['fecha'] ?? '').toString(),
      cliente: (json['cliente'] ?? 'Cliente General').toString(),
      notas: (json['notas'] ?? '').toString(),
      aplicarMayoreoGlobal: json['aplicar_mayoreo_global'] == true,
      cantidadTotal: parseIntSafe(json['cantidad_total'], 0),
      subtotalProductos: parseDoubleSafe(json['subtotal_productos'], 0.0),
      costoEnvio: parseDoubleSafe(json['costo_envio'], 0.0),
      pasajesEnvio: parseIntSafe(json['pasajes_envio'], 0),
      costoTotal: parseDoubleSafe(json['costo_total'], 0.0),
      gananciaTotal: parseDoubleSafe(json['ganancia_total'], 0.0),
      valorTotal: parseDoubleSafe(json['valor_total'], 0.0),
      items: rawItems.whereType<Map<String, dynamic>>().map(QuoteItemModel.fromJson).toList(),
      creadoPor: (json['creado_por'] ?? '').toString(),
    );
  }
}
