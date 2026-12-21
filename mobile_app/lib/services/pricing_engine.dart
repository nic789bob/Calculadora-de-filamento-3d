// Motor matemático de Distrito 3D en el cliente para calcular precios al instante mientras el usuario escribe.
// Replica exactamente las fórmulas del sistema de PC: filamento, luz, insumos, margen y mayoreo post-ganancia.
import '../models/config_model.dart';
import '../models/product_model.dart';
import '../utils/formatters.dart';

/// Resultado completo del cálculo en tiempo real de una pieza 3D y sus escalas de mayoreo.
class PieceCalculationResult {
  final double gramos;
  final double horasTotales;
  final String tiempoFormateado;
  final ProductAddons adicionales;
  final double costoMaterial;
  final double costoTiempo;
  final double costoAdicionales;
  final double costoProduccionUnit;
  final double margenPct;
  final double montoExtra;
  final double precioVentaUnit;
  final double gananciaUnitNormal;
  final String modoVenta;
  final int cantidadLote;
  final double descuentoMayoreoPct;
  final double ahorroUnitMayoreo;
  final double precioUnitMayoreo;
  final double gananciaUnitMayoreo;
  final double costoTotalLote;
  final double gananciaTotalLote;
  final double valorTotalExportar;
  final List<CalculatedScale> escalas;

  const PieceCalculationResult({
    required this.gramos,
    required this.horasTotales,
    required this.tiempoFormateado,
    required this.adicionales,
    required this.costoMaterial,
    required this.costoTiempo,
    required this.costoAdicionales,
    required this.costoProduccionUnit,
    required this.margenPct,
    required this.montoExtra,
    required this.precioVentaUnit,
    required this.gananciaUnitNormal,
    required this.modoVenta,
    required this.cantidadLote,
    required this.descuentoMayoreoPct,
    required this.ahorroUnitMayoreo,
    required this.precioUnitMayoreo,
    required this.gananciaUnitMayoreo,
    required this.costoTotalLote,
    required this.gananciaTotalLote,
    required this.valorTotalExportar,
    required this.escalas,
  });
}

/// Ejecuta las fórmulas financieras de producción y venta sin esperar al servidor.
class PricingEngine {
  static double discountForQuantity(int quantity, List<WholesaleScaleModel> scales) {
    final sorted = [...scales]..sort((a, b) => a.cantidad.compareTo(b.cantidad));
    double desc = 0.0;
    for (final s in sorted) {
      if (quantity >= s.cantidad) {
        desc = s.descuentoPct;
      }
    }
    return desc;
  }

  static PieceCalculationResult calculate({
    required double gramos,
    required double horas,
    required double minutos,
    required double segundos,
    required bool usaCadena,
    required bool usaBolsa,
    required bool llevaPintura,
    required bool llevaBarniz,
    required double costoOtros,
    required double margenPct,
    required double montoExtra,
    required String modoVenta,
    required int cantidadLote,
    double? descuentoManualPct,
    required AppConfigModel config,
  }) {
    final cb = config.costosBase;
    final g = gramos < 0 ? 0.0 : gramos;
    final horasTotales = (horas < 0 ? 0.0 : horas) +
        ((minutos < 0 ? 0.0 : minutos) / 60.0) +
        ((segundos < 0 ? 0.0 : segundos) / 3600.0);

    final detalle = <String, double>{};
    double costoAdicionales = costoOtros < 0 ? 0.0 : costoOtros;
    if (usaCadena) {
      costoAdicionales += cb.costoCadena;
      detalle['Cadena de llavero'] = cb.costoCadena;
    }
    if (usaBolsa) {
      costoAdicionales += cb.costoBolsa;
      detalle['Bolsa de empaque'] = cb.costoBolsa;
    }
    if (llevaPintura) {
      costoAdicionales += cb.costoPintura;
      detalle['Material de pintura'] = cb.costoPintura;
    }
    if (llevaBarniz) {
      costoAdicionales += cb.costoBarniz;
      detalle['Material de barniz'] = cb.costoBarniz;
    }
    if (costoOtros > 0) {
      detalle['Otros (Switches/imanes)'] = costoOtros;
    }

    final costoMaterial = g * cb.costoPorGramoPla;
    final costoTiempo = horasTotales * cb.costoPorHoraLuz;
    final costoBase = costoMaterial + costoTiempo + costoAdicionales;

    final margen = margenPct < 0 ? 0.0 : margenPct;
    final extra = montoExtra < 0 ? 0.0 : montoExtra;

    final precioDetal = costoBase * (1.0 + margen / 100.0) + extra;
    final ganDetal = precioDetal - costoBase;

    final cant = cantidadLote < 1 ? 1 : cantidadLote;
    final esMayoreo = modoVenta == 'Mayoreo';
    final descPct = esMayoreo
        ? (descuentoManualPct ?? discountForQuantity(cant, config.escalasMayoreo)).clamp(0.0, 95.0)
        : 0.0;

    final ahorroU = precioDetal * (descPct / 100.0);
    final precioFinalU = precioDetal - ahorroU;
    final ganFinalU = precioFinalU - costoBase;

    final costoLote = costoBase * cant;
    final valorLote = precioFinalU * cant;
    final ganLote = valorLote - costoLote;

    final sortedScales = [...config.escalasMayoreo]..sort((a, b) => a.cantidad.compareTo(b.cantidad));
    final escalasCalc = sortedScales.map((s) {
      final aU = precioDetal * (s.descuentoPct / 100.0);
      final pDesc = precioDetal - aU;
      final gDesc = pDesc - costoBase;
      return CalculatedScale(
        cantidadMin: s.cantidad,
        descuentoPct: s.descuentoPct,
        precioUnitDesc: pDesc,
        ahorroUnit: aU,
        gananciaUnit: gDesc,
        totalLoteMin: pDesc * s.cantidad,
        gananciaLoteMin: gDesc * s.cantidad,
      );
    }).toList();

    return PieceCalculationResult(
      gramos: g,
      horasTotales: horasTotales,
      tiempoFormateado: fmtTiempo(horasTotales),
      adicionales: ProductAddons(
        usaCadena: usaCadena,
        usaBolsa: usaBolsa,
        llevaPintura: llevaPintura,
        llevaBarniz: llevaBarniz,
        costoOtrosMateriales: costoOtros < 0 ? 0.0 : costoOtros,
        detalle: detalle,
      ),
      costoMaterial: costoMaterial,
      costoTiempo: costoTiempo,
      costoAdicionales: costoAdicionales,
      costoProduccionUnit: costoBase,
      margenPct: margen,
      montoExtra: extra,
      precioVentaUnit: precioDetal,
      gananciaUnitNormal: ganDetal,
      modoVenta: esMayoreo ? 'Mayoreo' : 'Unidades',
      cantidadLote: cant,
      descuentoMayoreoPct: descPct,
      ahorroUnitMayoreo: ahorroU,
      precioUnitMayoreo: precioFinalU,
      gananciaUnitMayoreo: ganFinalU,
      costoTotalLote: costoLote,
      gananciaTotalLote: ganLote,
      valorTotalExportar: valorLote,
      escalas: escalasCalc,
    );
  }
}
