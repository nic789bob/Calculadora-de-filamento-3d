// Servicio REST para leer, actualizar y restaurar los costos base compartidos (/api/config).
import '../models/config_model.dart';
import 'api_client.dart';

/// Conecta con los endpoints /api/config para sincronizar precios de PLA, luz, insumos y envío.
class ConfigService {
  final ApiClient _api;

  ConfigService(this._api);

  Future<AppConfigModel> fetchConfig() async {
    final data = await _api.get('/api/config');
    return AppConfigModel.fromJson((data['config'] as Map<String, dynamic>?) ?? const {});
  }

  Future<AppConfigModel> updateConfig(AppConfigModel config) async {
    final data = await _api.put('/api/config', body: config.toJson());
    return AppConfigModel.fromJson((data['config'] as Map<String, dynamic>?) ?? const {});
  }

  Future<AppConfigModel> resetConfig() async {
    final data = await _api.post('/api/config/reset');
    return AppConfigModel.fromJson((data['config'] as Map<String, dynamic>?) ?? const {});
  }
}
