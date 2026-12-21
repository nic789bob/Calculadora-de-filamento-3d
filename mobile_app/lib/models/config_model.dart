// Modelos de configuración compartida: costos base de producción, escalas de mayoreo y responsables.
import '../utils/formatters.dart';

/// Costos base por gramo de PLA, hora de luz, insumos extra y pasaje de envío en Bogotá.
class BaseCostsModel {
  final double costoPorGramoPla;
  final double costoPorHoraLuz;
  final double costoCadena;
  final double costoBolsa;
  final double costoPintura;
  final double costoBarniz;
  final double costoPasajeBogota;

  const BaseCostsModel({
    this.costoPorGramoPla = 55.0,
    this.costoPorHoraLuz = 500.0,
    this.costoCadena = 200.0,
    this.costoBolsa = 300.0,
    this.costoPintura = 2087.0,
    this.costoBarniz = 3750.0,
    this.costoPasajeBogota = 3550.0,
  });

  factory BaseCostsModel.fromJson(Map<String, dynamic> json) {
    return BaseCostsModel(
      costoPorGramoPla: parseDoubleSafe(json['costo_por_gramo_pla'], 55.0),
      costoPorHoraLuz: parseDoubleSafe(json['costo_por_hora_luz'], 500.0),
      costoCadena: parseDoubleSafe(json['costo_cadena'], 200.0),
      costoBolsa: parseDoubleSafe(json['costo_bolsa'], 300.0),
      costoPintura: parseDoubleSafe(json['costo_pintura'], 2087.0),
      costoBarniz: parseDoubleSafe(json['costo_barniz'], 3750.0),
      costoPasajeBogota: parseDoubleSafe(json['costo_pasaje_bogota'], 3550.0),
    );
  }

  Map<String, dynamic> toJson() => {
        'costo_por_gramo_pla': costoPorGramoPla,
        'costo_por_hora_luz': costoPorHoraLuz,
        'costo_cadena': costoCadena,
        'costo_bolsa': costoBolsa,
        'costo_pintura': costoPintura,
        'costo_barniz': costoBarniz,
        'costo_pasaje_bogota': costoPasajeBogota,
      };
}

/// Escala de descuento por volumen (cantidad mínima y porcentaje de descuento).
class WholesaleScaleModel {
  final int cantidad;
  final double descuentoPct;

  const WholesaleScaleModel({
    required this.cantidad,
    required this.descuentoPct,
  });

  factory WholesaleScaleModel.fromJson(Map<String, dynamic> json) {
    return WholesaleScaleModel(
      cantidad: parseIntSafe(json['cantidad'] ?? json['cantidad_min'], 12),
      descuentoPct: parseDoubleSafe(json['descuento_pct'], 5.0),
    );
  }

  Map<String, dynamic> toJson() => {
        'cantidad': cantidad,
        'descuento_pct': descuentoPct,
      };
}

/// Configuración completa sincronizada con config_distrito3d.json y la base de datos.
class AppConfigModel {
  final BaseCostsModel costosBase;
  final List<WholesaleScaleModel> escalasMayoreo;
  final List<String> generadoresOrden;

  const AppConfigModel({
    required this.costosBase,
    required this.escalasMayoreo,
    required this.generadoresOrden,
  });

  factory AppConfigModel.defaults() => const AppConfigModel(
        costosBase: BaseCostsModel(),
        escalasMayoreo: [
          WholesaleScaleModel(cantidad: 12, descuentoPct: 5.0),
          WholesaleScaleModel(cantidad: 24, descuentoPct: 9.0),
          WholesaleScaleModel(cantidad: 45, descuentoPct: 12.0),
          WholesaleScaleModel(cantidad: 90, descuentoPct: 15.0),
        ],
        generadoresOrden: ['Sebastian Ballesteros', 'Nicolas Cala'],
      );

  factory AppConfigModel.fromJson(Map<String, dynamic> json) {
    final rawScales = (json['escalas_mayoreo'] as List?) ?? [];
    final scales = rawScales
        .whereType<Map<String, dynamic>>()
        .map(WholesaleScaleModel.fromJson)
        .toList()
      ..sort((a, b) => a.cantidad.compareTo(b.cantidad));

    final rawGens = (json['generadores_orden'] as List?) ?? [];
    final gens = rawGens.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toList();

    return AppConfigModel(
      costosBase: BaseCostsModel.fromJson(
        (json['costos_base'] as Map<String, dynamic>?) ?? const {},
      ),
      escalasMayoreo: scales.isNotEmpty ? scales : AppConfigModel.defaults().escalasMayoreo,
      generadoresOrden: gens.isNotEmpty ? gens : AppConfigModel.defaults().generadoresOrden,
    );
  }

  Map<String, dynamic> toJson() => {
        'costos_base': costosBase.toJson(),
        'escalas_mayoreo': escalasMayoreo.map((e) => e.toJson()).toList(),
        'generadores_orden': generadoresOrden,
      };
}
