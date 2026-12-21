// Servicio REST para gestionar el catálogo de productos 3D (/api/products).
import '../models/product_model.dart';
import 'api_client.dart';

/// Ejecuta operaciones CRUD (listar, crear, editar, eliminar) sobre el catálogo compartido.
class CatalogService {
  final ApiClient _api;

  CatalogService(this._api);

  Future<List<ProductModel>> fetchProducts({String query = ''}) async {
    final params = query.trim().isNotEmpty ? {'q': query.trim()} : null;
    final data = await _api.get('/api/products', queryParams: params);
    final rawList = (data['products'] as List?) ?? [];
    return rawList.whereType<Map<String, dynamic>>().map(ProductModel.fromJson).toList();
  }

  Future<String> fetchNextReference() async {
    final data = await _api.get('/api/products/next-ref');
    return (data['referencia'] ?? 'REF-001').toString();
  }

  Future<ProductModel> createProduct(Map<String, dynamic> payload) async {
    final data = await _api.post('/api/products', body: payload);
    return ProductModel.fromJson((data['product'] as Map<String, dynamic>?) ?? const {});
  }

  Future<ProductModel> updateProduct(int id, Map<String, dynamic> payload) async {
    final data = await _api.put('/api/products/$id', body: payload);
    return ProductModel.fromJson((data['product'] as Map<String, dynamic>?) ?? const {});
  }

  Future<void> deleteProduct(int id) async {
    await _api.delete('/api/products/$id');
  }
}
