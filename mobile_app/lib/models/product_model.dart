// Modelos del catálogo de productos 3D (tabla consultas compartida con Distrito 3D PC).
import '../utils/formatters.dart';

/// Insumos adicionales que puede incluir una pieza (cadena, bolsa, pintura, barniz u otros).
class ProductAddons {
  final bool usaCadena;
  final bool usaBolsa;
  final bool llevaPintura;
  final bool llevaBarniz;
  final double costoOtrosMateriales;
  final Map<String, double> detalle;

  const ProductAddons({
    this.usaCadena = false,
    this.usaBolsa = false,
    this.llevaPintura = false,
    this.llevaBarniz = false,
    this.costoOtrosMateriales = 0.0,
    this.detalle = const {},
  });

  factory ProductAddons.fromJson(Map<String, dynamic> json) {
    final rawDetalle = (json['detalle'] as Map?) ?? {};
    final det = <String, double>{};
    rawDetalle.forEach((k, v) {
      det[k.toString()] = parseDoubleSafe(v, 0.0);
    });
    return ProductAddons(
      usaCadena: json['usa_cadena'] == true,
      usaBolsa: json['usa_bolsa'] == true,
      llevaPintura: json['lleva_pintura'] == true,
      llevaBarniz: json['lleva_barniz'] == true,
      costoOtrosMateriales: parseDoubleSafe(json['costo_otros_materiales'], 0.0),
      detalle: det,
    );
  }

  Map<String, dynamic> toJson() => {
        'usa_cadena': usaCadena,
        'usa_bolsa': usaBolsa,
        'lleva_pintura': llevaPintura,
        'lleva_barniz': llevaBarniz,
        'costo_otros_materiales': costoOtrosMateriales,
        'detalle': detalle,
      };
}

/// Escala de precio de mayoreo ya calculada para un producto específico.
class CalculatedScale {
  final int cantidadMin;
  final double descuentoPct;
  final double precioUnitDesc;
  final double ahorroUnit;
  final double gananciaUnit;
  final double totalLoteMin;
  final double gananciaLoteMin;

  const CalculatedScale({
    required this.cantidadMin,
    required this.descuentoPct,
    required this.precioUnitDesc,
    required this.ahorroUnit,
    required this.gananciaUnit,
    required this.totalLoteMin,
    required this.gananciaLoteMin,
  });

  factory CalculatedScale.fromJson(Map<String, dynamic> json) {
    return CalculatedScale(
      cantidadMin: parseIntSafe(json['cantidad_min'] ?? json['cantidad'], 12),
      descuentoPct: parseDoubleSafe(json['descuento_pct'], 0.0),
      precioUnitDesc: parseDoubleSafe(json['precio_unit_desc'], 0.0),
      ahorroUnit: parseDoubleSafe(json['ahorro_unit'], 0.0),
      gananciaUnit: parseDoubleSafe(json['ganancia_unit'], 0.0),
      totalLoteMin: parseDoubleSafe(json['total_lote_min'], 0.0),
      gananciaLoteMin: parseDoubleSafe(json['ganancia_lote_min'], 0.0),
    );
  }

  Map<String, dynamic> toJson() => {
        'cantidad_min': cantidadMin,
        'descuento_pct': descuentoPct,
        'precio_unit_desc': precioUnitDesc,
        'ahorro_unit': ahorroUnit,
        'ganancia_unit': gananciaUnit,
        'total_lote_min': totalLoteMin,
        'ganancia_lote_min': gananciaLoteMin,
      };
}

/// Representa un producto guardado en el catálogo con sus costos, margen y precio de venta.
class ProductModel {
  final int id;
  final String fecha;
  final String referencia;
  final String producto;
  final String cliente;
  final double gramos;
  final String tiempoFormateado;
  final double horasTotales;
  final ProductAddons adicionales;
  final double costoMaterial;
  final double costoTiempo;
  final double costoAdicionales;
  final double costoProduccionUnit;
  final double margenPct;
  final double montoExtra;
  final double precioVentaUnit;
  final double gananciaUnitNormal;
  final int cantidadLote;
  final double descuentoMayoreoPct;
  final double precioUnitMayoreo;
  final double gananciaUnitMayoreo;
  final double costoTotalLote;
  final double gananciaTotalLote;
  final double valorTotalExportar;
  final List<CalculatedScale> escalas;
  final String modoVenta;
  final List<Map<String, dynamic>> piezas;

  const ProductModel({
    required this.id,
    required this.fecha,
    required this.referencia,
    required this.producto,
    required this.cliente,
    required this.gramos,
    required this.tiempoFormateado,
    required this.horasTotales,
    required this.adicionales,
    required this.costoMaterial,
    required this.costoTiempo,
    required this.costoAdicionales,
    required this.costoProduccionUnit,
    required this.margenPct,
    required this.montoExtra,
    required this.precioVentaUnit,
    required this.gananciaUnitNormal,
    required this.cantidadLote,
    required this.descuentoMayoreoPct,
    required this.precioUnitMayoreo,
    required this.gananciaUnitMayoreo,
    required this.costoTotalLote,
    required this.gananciaTotalLote,
    required this.valorTotalExportar,
    required this.escalas,
    required this.modoVenta,
    this.piezas = const [],
  });

  factory ProductModel.fromJson(Map<String, dynamic> json) {
    final rawScales = (json['escalas'] as List?) ?? [];
    final rawPiezas = (json['piezas'] as List?) ?? [];

    return ProductModel(
      id: parseIntSafe(json['id'], 0),
      fecha: (json['fecha'] ?? '').toString(),
      referencia: (json['referencia'] ?? '').toString(),
      producto: (json['producto'] ?? '').toString(),
      cliente: (json['cliente'] ?? 'General').toString(),
      gramos: parseDoubleSafe(json['gramos'], 0.0),
      tiempoFormateado: (json['tiempo_formateado'] ?? '0h 0m 0s').toString(),
      horasTotales: parseDoubleSafe(json['horas_totales'], 0.0),
      adicionales: ProductAddons.fromJson(
        (json['adicionales'] as Map<String, dynamic>?) ?? const {},
      ),
      costoMaterial: parseDoubleSafe(json['costo_material'], 0.0),
      costoTiempo: parseDoubleSafe(json['costo_tiempo'], 0.0),
      costoAdicionales: parseDoubleSafe(json['costo_adicionales'], 0.0),
      costoProduccionUnit: parseDoubleSafe(json['costo_produccion_unit'], 0.0),
      margenPct: parseDoubleSafe(json['margen_pct'], 100.0),
      montoExtra: parseDoubleSafe(json['monto_extra'], 0.0),
      precioVentaUnit: parseDoubleSafe(json['precio_venta_unit'], 0.0),
      gananciaUnitNormal: parseDoubleSafe(json['ganancia_unit_normal'], 0.0),
      cantidadLote: parseIntSafe(json['cantidad_lote'], 1),
      descuentoMayoreoPct: parseDoubleSafe(json['descuento_mayoreo_pct'], 0.0),
      precioUnitMayoreo: parseDoubleSafe(
        json['precio_unit_mayoreo'],
        parseDoubleSafe(json['precio_venta_unit'], 0.0),
      ),
      gananciaUnitMayoreo: parseDoubleSafe(json['ganancia_unit_mayoreo'], 0.0),
      costoTotalLote: parseDoubleSafe(json['costo_total_lote'], 0.0),
      gananciaTotalLote: parseDoubleSafe(json['ganancia_total_lote'], 0.0),
      valorTotalExportar: parseDoubleSafe(json['valor_total_exportar'], 0.0),
      escalas: rawScales.whereType<Map<String, dynamic>>().map(CalculatedScale.fromJson).toList(),
      modoVenta: (json['modo_venta'] ?? 'Unidades').toString(),
      piezas: rawPiezas.whereType<Map<String, dynamic>>().toList(),
    );
  }
}
