// Provider del catálogo de productos 3D: consulta, búsqueda local y CRUD contra la API REST.
import 'package:flutter/foundation.dart';
import '../models/product_model.dart';
import '../services/api_client.dart';
import '../services/catalog_service.dart';

/// Gestiona la lista de productos del sistema, el filtro de búsqueda y los estados de carga/error.
class CatalogProvider extends ChangeNotifier {
  final CatalogService _service;

  List<ProductModel> _products = [];
  String _searchQuery = '';
  bool _isLoading = false;
  bool _isSubmitting = false;
  String? _errorMessage;

  CatalogProvider({required ApiClient apiClient}) : _service = CatalogService(apiClient);

  List<ProductModel> get allProducts => _products;
  String get searchQuery => _searchQuery;
  bool get isLoading => _isLoading;
  bool get isSubmitting => _isSubmitting;
  String? get errorMessage => _errorMessage;

  List<ProductModel> get filteredProducts {
    final q = _searchQuery.trim().toLowerCase();
    if (q.isEmpty) return _products;
    return _products.where((p) {
      return p.referencia.toLowerCase().contains(q) ||
          p.producto.toLowerCase().contains(q) ||
          p.cliente.toLowerCase().contains(q);
    }).toList();
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  /// Consulta todos los productos desde GET /api/products usando async/await.
  Future<void> loadProducts() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _products = await _service.fetchProducts();
    } on ApiException catch (e) {
      _errorMessage = e.message;
    } catch (_) {
      _errorMessage = 'No se pudo consultar el catálogo de productos.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<String> getNextReference() async {
    try {
      return await _service.fetchNextReference();
    } catch (_) {
      return 'REF-${(_products.length + 1).toString().padLeft(3, '0')}';
    }
  }

  Future<ProductModel?> createProduct(Map<String, dynamic> payload) async {
    _isSubmitting = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final created = await _service.createProduct(payload);
      await loadProducts();
      return created;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      return null;
    } catch (_) {
      _errorMessage = 'No se pudo guardar el producto.';
      return null;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  Future<ProductModel?> updateProduct(int id, Map<String, dynamic> payload) async {
    _isSubmitting = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final updated = await _service.updateProduct(id, payload);
      await loadProducts();
      return updated;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      return null;
    } catch (_) {
      _errorMessage = 'No se pudo actualizar el producto.';
      return null;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  Future<bool> deleteProduct(int id) async {
    _isSubmitting = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _service.deleteProduct(id);
      _products = _products.where((p) => p.id != id).toList();
      return true;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      return false;
    } catch (_) {
      _errorMessage = 'No se pudo eliminar el producto.';
      return false;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }
}
