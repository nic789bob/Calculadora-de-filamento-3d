// Provider de costos base y escalas de mayoreo compartidos con Distrito 3D PC.
import 'package:flutter/foundation.dart';
import '../models/config_model.dart';
import '../services/api_client.dart';
import '../services/config_service.dart';

/// Mantiene en memoria los costos vigentes (PLA, luz, insumos, envío Bogotá) y notifica a la UI.
class ConfigProvider extends ChangeNotifier {
  final ConfigService _service;

  AppConfigModel _config = AppConfigModel.defaults();
  bool _isLoading = false;
  bool _isSaving = false;
  String? _errorMessage;

  ConfigProvider({required ApiClient apiClient}) : _service = ConfigService(apiClient);

  AppConfigModel get config => _config;
  bool get isLoading => _isLoading;
  bool get isSaving => _isSaving;
  String? get errorMessage => _errorMessage;

  Future<void> loadConfig() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _config = await _service.fetchConfig();
    } on ApiException catch (e) {
      _errorMessage = e.message;
    } catch (_) {
      _errorMessage = 'No se pudieron cargar los costos base.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> saveConfig(AppConfigModel updated) async {
    _isSaving = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _config = await _service.updateConfig(updated);
      return true;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      return false;
    } catch (_) {
      _errorMessage = 'Error al guardar la configuración.';
      return false;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  Future<bool> resetToDefaults() async {
    _isSaving = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _config = await _service.resetConfig();
      return true;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      return false;
    } catch (_) {
      _errorMessage = 'No se pudo restaurar la configuración.';
      return false;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }
}
