// Modelo de cada renglón o pieza dentro del carrito de cotización o dentro de una orden.
import '../utils/formatters.dart';
import 'product_model.dart';

/// Ítem cotizado: guarda referencia, cantidad, modalidad (Detal/Mayoreo), costo y subtotal.
class QuoteItemModel {
  final int? productId;
  final String referencia;
  final String producto;
  final double gramos;
  final String tiempoFormateado;
  final double horasTotales;
  final String modoVenta; // 'Unidades' | 'Mayoreo' | 'Personalizado'
  final double costoProduccionUnit;
  final double precioVentaUnit;
  final int cantidadLote;
  final double descuentoMayoreoPct;
  final double precioUnitFinal;
  final double costoTotalLote;
  final double gananciaTotalLote;
  final double valorTotalExportar;
  final List<Map<String, dynamic>> piezas;
  final List<CalculatedScale> escalas;

  const QuoteItemModel({
    this.productId,
    required this.referencia,
    required this.producto,
    this.gramos = 0.0,
    this.tiempoFormateado = '0h 0m 0s',
    this.horasTotales = 0.0,
    this.modoVenta = 'Unidades',
    required this.costoProduccionUnit,
    required this.precioVentaUnit,
    this.cantidadLote = 1,
    this.descuentoMayoreoPct = 0.0,
    required this.precioUnitFinal,
    required this.costoTotalLote,
    required this.gananciaTotalLote,
    required this.valorTotalExportar,
    this.piezas = const [],
    this.escalas = const [],
  });

  double get ahorroUnitMayoreo => (precioVentaUnit - precioUnitFinal).clamp(0.0, double.infinity);
  double get gananciaUnitFinal => precioUnitFinal - costoProduccionUnit;

  factory QuoteItemModel.fromProduct(
    ProductModel product, {
    int cantidad = 1,
    String modoVenta = 'Unidades',
    double descuentoPct = 0.0,
  }) {
    final desc = modoVenta == 'Mayoreo' ? descuentoPct.clamp(0.0, 95.0) : 0.0;
    final pFinal = product.precioVentaUnit * (1.0 - desc / 100.0);
    final costoTot = product.costoProduccionUnit * cantidad;
    final valTot = pFinal * cantidad;
    return QuoteItemModel(
      productId: product.id,
      referencia: product.referencia,
      producto: product.producto,
      gramos: product.gramos,
      tiempoFormateado: product.tiempoFormateado,
      horasTotales: product.horasTotales,
      modoVenta: modoVenta,
      costoProduccionUnit: product.costoProduccionUnit,
      precioVentaUnit: product.precioVentaUnit,
      cantidadLote: cantidad,
      descuentoMayoreoPct: desc,
      precioUnitFinal: pFinal,
      costoTotalLote: costoTot,
      gananciaTotalLote: valTot - costoTot,
      valorTotalExportar: valTot,
      piezas: product.piezas,
      escalas: product.escalas,
    );
  }

  /// Crea una copia recalculada del ítem al cambiar cantidad, modalidad o descuento.
  QuoteItemModel recalculated({
    int? cantidad,
    String? modo,
    double? descuentoPct,
  }) {
    final newCant = (cantidad ?? cantidadLote).clamp(1, 999999);
    final newModo = modo ?? modoVenta;
    final newDesc = newModo == 'Unidades'
        ? 0.0
        : (descuentoPct ?? descuentoMayoreoPct).clamp(0.0, 95.0);
    final pFinal = precioVentaUnit * (1.0 - newDesc / 100.0);
    final costoTot = costoProduccionUnit * newCant;
    final valTot = pFinal * newCant;
    return QuoteItemModel(
      productId: productId,
      referencia: referencia,
      producto: producto,
      gramos: gramos,
      tiempoFormateado: tiempoFormateado,
      horasTotales: horasTotales,
      modoVenta: newModo,
      costoProduccionUnit: costoProduccionUnit,
      precioVentaUnit: precioVentaUnit,
      cantidadLote: newCant,
      descuentoMayoreoPct: newDesc,
      precioUnitFinal: pFinal,
      costoTotalLote: costoTot,
      gananciaTotalLote: valTot - costoTot,
      valorTotalExportar: valTot,
      piezas: piezas,
      escalas: escalas,
    );
  }

  factory QuoteItemModel.fromJson(Map<String, dynamic> json) {
    final pUnit = parseDoubleSafe(json['precio_venta_unit'], 0.0);
    final pFinal = parseDoubleSafe(json['precio_unit_mayoreo'], pUnit);
    final cant = parseIntSafe(json['cantidad_lote'], 1).clamp(1, 999999);
    final costoU = parseDoubleSafe(json['costo_produccion_unit'], 0.0);
    final costoTot = parseDoubleSafe(json['costo_total_lote'], costoU * cant);
    final valTot = parseDoubleSafe(json['valor_total_exportar'], pFinal * cant);
    final rawScales = (json['escalas'] as List?) ?? [];
    final rawPiezas = (json['piezas'] as List?) ?? [];

    return QuoteItemModel(
      productId: json['product_id'] != null ? parseIntSafe(json['product_id']) : null,
      referencia: (json['referencia'] ?? '').toString(),
      producto: (json['producto'] ?? 'Pieza 3D').toString(),
      gramos: parseDoubleSafe(json['gramos'], 0.0),
      tiempoFormateado: (json['tiempo_formateado'] ?? '0h 0m 0s').toString(),
      horasTotales: parseDoubleSafe(json['horas_totales'], 0.0),
      modoVenta: (json['modo_venta'] ?? 'Unidades').toString(),
      costoProduccionUnit: costoU,
      precioVentaUnit: pUnit,
      cantidadLote: cant,
      descuentoMayoreoPct: parseDoubleSafe(json['descuento_mayoreo_pct'], 0.0),
      precioUnitFinal: pFinal,
      costoTotalLote: costoTot,
      gananciaTotalLote: parseDoubleSafe(json['ganancia_total_lote'], valTot - costoTot),
      valorTotalExportar: valTot,
      piezas: rawPiezas.whereType<Map<String, dynamic>>().toList(),
      escalas: rawScales.whereType<Map<String, dynamic>>().map(CalculatedScale.fromJson).toList(),
    );
  }

  Map<String, dynamic> toJson() => {
        'product_id': productId,
        'referencia': referencia,
        'producto': producto,
        'gramos': gramos,
        'tiempo_formateado': tiempoFormateado,
        'horas_totales': horasTotales,
        'modo_venta': modoVenta,
        'costo_produccion_unit': costoProduccionUnit,
        'precio_venta_unit': precioVentaUnit,
        'ganancia_unit_normal': precioVentaUnit - costoProduccionUnit,
        'cantidad_lote': cantidadLote,
        'descuento_mayoreo_pct': descuentoMayoreoPct,
        'ahorro_unit_mayoreo': ahorroUnitMayoreo,
        'precio_unit_mayoreo': precioUnitFinal,
        'ganancia_unit_mayoreo': gananciaUnitFinal,
        'costo_total_lote': costoTotalLote,
        'ganancia_total_lote': gananciaTotalLote,
        'valor_total_exportar': valorTotalExportar,
        'piezas': piezas,
        'escalas': escalas.map((e) => e.toJson()).toList(),
      };
}
