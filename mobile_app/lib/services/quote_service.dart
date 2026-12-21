// Servicio REST para consultar, guardar y eliminar cotizaciones multi-referencia (/api/quotes).
import '../models/quote_item_model.dart';
import '../models/quote_model.dart';
import 'api_client.dart';

/// Comunica el cotizador móvil con la tabla cotizaciones de la base de datos.
class QuoteService {
  final ApiClient _api;

  QuoteService(this._api);

  Future<List<QuoteModel>> fetchQuotes({String query = ''}) async {
    final params = query.trim().isNotEmpty ? {'q': query.trim()} : null;
    final data = await _api.get('/api/quotes', queryParams: params);
    final raw = (data['quotes'] as List?) ?? [];
    return raw.whereType<Map<String, dynamic>>().map(QuoteModel.fromJson).toList();
  }

  Future<QuoteModel> createQuote({
    required String cliente,
    required String notas,
    required bool aplicarMayoreoGlobal,
    required double costoEnvio,
    required int pasajesEnvio,
    required List<QuoteItemModel> items,
  }) async {
    final data = await _api.post(
      '/api/quotes',
      body: {
        'cliente': cliente.trim().isEmpty ? 'Cliente General' : cliente.trim(),
        'notas': notas.trim(),
        'aplicar_mayoreo_global': aplicarMayoreoGlobal,
        'costo_envio': costoEnvio,
        'pasajes_envio': pasajesEnvio,
        'items': items.map((e) => e.toJson()).toList(),
      },
    );
    return QuoteModel.fromJson((data['quote'] as Map<String, dynamic>?) ?? const {});
  }

  Future<void> deleteQuote(int id) async {
    await _api.delete('/api/quotes/$id');
  }
}
